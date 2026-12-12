using System.Text.Json;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Http.Json;
using Npgsql;
using UniCircle.Api.Activities;
using UniCircle.Api.Database;
using UniCircle.Api.Http;

var builder = WebApplication.CreateBuilder(args);

// All settings come from environment variables (see .env.example). No secrets in code.
// HTTP_PORTS is the .NET (8+) container convention (all interfaces, non-root friendly port).
builder.WebHost.UseSetting(WebHostDefaults.HttpPortsKey, builder.Configuration["APP_PORT"] ?? "8080");

builder.Services.AddSingleton(_ =>
    NpgsqlDataSource.Create(DatabaseSettings.BuildConnectionString(builder.Configuration)));
builder.Services.AddSingleton<Migrator>();
builder.Services.AddSingleton<SampleData>();

builder.Services.Configure<JsonOptions>(o =>
{
    o.SerializerOptions.PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower;
    o.SerializerOptions.DefaultIgnoreCondition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingNull;
});
// Turn malformed JSON / bad query values into exceptions so they get the standard error envelope.
builder.Services.Configure<RouteHandlerOptions>(o => o.ThrowOnBadRequest = true);

var app = builder.Build();

app.UseExceptionHandler(errorApp => errorApp.Run(async context =>
{
    var error = context.Features.Get<IExceptionHandlerFeature>()?.Error;
    var (status, body) = error switch
    {
        BadHttpRequestException bad => (bad.StatusCode, new ApiError("VALIDATION_ERROR",
            "The request could not be read. Check the JSON body and query values.")),
        NpgsqlException or TimeoutException or System.Net.Sockets.SocketException => (StatusCodes.Status503ServiceUnavailable,
            new ApiError("DATABASE_UNAVAILABLE", "The database is not reachable.")),
        _ => (StatusCodes.Status500InternalServerError,
            new ApiError("INTERNAL_ERROR", "An unexpected error occurred.")),
    };
    context.Response.StatusCode = status;
    await context.Response.WriteAsJsonAsync(new ErrorEnvelope(body),
        context.RequestServices.GetRequiredService<Microsoft.Extensions.Options.IOptions<JsonOptions>>()
            .Value.SerializerOptions);
}));

// Unknown routes or a bad id in the path (e.g. /api/activities/not-a-guid) also get the envelope.
app.UseStatusCodePages(async context =>
{
    var response = context.HttpContext.Response;
    var body = response.StatusCode switch
    {
        StatusCodes.Status404NotFound => new ApiError("NOT_FOUND", "The requested resource was not found."),
        StatusCodes.Status405MethodNotAllowed => new ApiError("METHOD_NOT_ALLOWED", "This method is not allowed here."),
        _ => new ApiError("HTTP_ERROR", "The request failed."),
    };
    await response.WriteAsJsonAsync(new ErrorEnvelope(body),
        context.HttpContext.RequestServices
            .GetRequiredService<Microsoft.Extensions.Options.IOptions<JsonOptions>>().Value.SerializerOptions);
});

// Liveness: no database call, so a database restart never restarts the API container (SRS §5).
app.MapGet("/health", () => Results.Ok(new { status = "ok" }));

// Readiness: checks the database. Internal only; the reverse proxy must not expose it.
app.MapGet("/health/ready", async (NpgsqlDataSource db, CancellationToken ct) =>
{
    try
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(ct);
        timeout.CancelAfter(TimeSpan.FromSeconds(3));
        await using var cmd = db.CreateCommand("SELECT 1");
        await cmd.ExecuteScalarAsync(timeout.Token);
        return Results.Ok(new { status = "ready", database = "ok" });
    }
    catch (Exception e) when (e is NpgsqlException or OperationCanceledException or TimeoutException
                                   or System.Net.Sockets.SocketException)
    {
        return ApiErrors.DatabaseUnavailable();
    }
});

app.MapActivityEndpoints();

await PrepareDatabaseAsync(app);
app.Run();

// The database may start after the API (or live on another EC2 host, where Compose
// depends_on cannot help), so retry the connection before migrating.
static async Task PrepareDatabaseAsync(WebApplication app)
{
    var log = app.Logger;
    var attempts = int.TryParse(app.Configuration["DB_STARTUP_RETRIES"], out var n) ? n : 30;
    for (var attempt = 1; ; attempt++)
    {
        try
        {
            await app.Services.GetRequiredService<Migrator>().MigrateAsync(CancellationToken.None);
            break;
        }
        catch (Exception e) when (IsTransient(e) && attempt < attempts)
        {
            log.LogWarning("Database not reachable (attempt {Attempt}/{Max}): {Message}",
                attempt, attempts, e.Message);
            await Task.Delay(TimeSpan.FromSeconds(2));
        }
    }

    if (string.Equals(app.Configuration["SEED_SAMPLE_DATA"], "true", StringComparison.OrdinalIgnoreCase))
        await app.Services.GetRequiredService<SampleData>().SeedAsync(CancellationToken.None);
}

// Retry only "not reachable yet" errors. Wrong password, missing database or a bad
// migration are configuration/code errors and should stop the container immediately.
static bool IsTransient(Exception e) => e switch
{
    PostgresException pg => pg.SqlState is "57P03" /* starting up */ or "53300" /* too many connections */,
    // SocketException: the database host name does not resolve yet (container not started).
    NpgsqlException or TimeoutException or System.Net.Sockets.SocketException => true,
    _ => false,
};
