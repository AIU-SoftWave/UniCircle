using System.Text.Json;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Http.Json;
using Npgsql;
using UniCircle.Api.Activities;
using UniCircle.Api.Attachments;
using UniCircle.Api.Auth;
using UniCircle.Api.Database;
using UniCircle.Api.Http;
using UniCircle.Api.Registrations;
using UniCircle.Api.Rosters;
using UniCircle.Api.Storage;

var builder = WebApplication.CreateBuilder(args);

// All settings come from environment variables (see .env.example). No secrets in code.
// HTTP_PORTS is the .NET (8+) container convention (all interfaces, non-root friendly port).
builder.WebHost.UseSetting(WebHostDefaults.HttpPortsKey, builder.Configuration["APP_PORT"] ?? "8080");

builder.Services.AddSingleton(_ =>
    NpgsqlDataSource.Create(DatabaseSettings.BuildConnectionString(builder.Configuration)));
builder.Services.AddSingleton<Migrator>();
builder.Services.AddSingleton<SampleData>();
builder.Services.AddSingleton<IActivityStore, PostgresActivityStore>();
builder.Services.AddHostedService<DatabaseStartup>();
builder.AddUniCircleAuth();
builder.Services.AddSingleton<IObjectStorage, S3ObjectStorage>();
builder.Services.AddSingleton<IAttachmentStore, PostgresAttachmentStore>();
builder.Services.AddSingleton<IRosterStore, PostgresRosterStore>();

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
        StatusCodes.Status401Unauthorized => new ApiError("UNAUTHENTICATED", "Sign in to use this endpoint."),
        StatusCodes.Status403Forbidden => new ApiError("FORBIDDEN", "You are not allowed to perform this action."),
        StatusCodes.Status404NotFound => new ApiError("NOT_FOUND", "The requested resource was not found."),
        StatusCodes.Status405MethodNotAllowed => new ApiError("METHOD_NOT_ALLOWED", "This method is not allowed here."),
        StatusCodes.Status429TooManyRequests => new ApiError("RATE_LIMITED", "Too many requests. Try again later."),
        _ => new ApiError("HTTP_ERROR", "The request failed."),
    };
    await response.WriteAsJsonAsync(new ErrorEnvelope(body),
        context.HttpContext.RequestServices
            .GetRequiredService<Microsoft.Extensions.Options.IOptions<JsonOptions>>().Value.SerializerOptions);
});

app.UseUniCircleAuth();

// Liveness: no database call, so a database restart never restarts the API container (SRS §5).
app.MapGet("/health", () => Results.Ok(new { status = "ok" })).AllowAnonymous();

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
}).AllowAnonymous();

app.MapAuthEndpoints();
app.MapTokenEndpoints();
app.MapActivityEndpoints();
app.MapRegistrationEndpoints();
app.MapAttachmentEndpoints();
app.MapRosterEndpoints();

// Migration and seeding run in DatabaseStartup (a hosted service) before the server listens.
app.Run();

// Lets the test project start the API in memory (WebApplicationFactory<Program>).
public partial class Program;
