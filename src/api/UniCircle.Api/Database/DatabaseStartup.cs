using Npgsql;

namespace UniCircle.Api.Database;

/// <summary>
/// Migrates (and optionally seeds) the database before the server starts listening.
/// The database may start after the API (or live on another EC2 host, where Compose
/// depends_on cannot help), so the connection is retried first. A failure here stops the host.
/// </summary>
internal sealed class DatabaseStartup(
    Migrator migrator, SampleData sampleData, IConfiguration config, ILogger<DatabaseStartup> log) : IHostedService
{
    public async Task StartAsync(CancellationToken cancellationToken)
    {
        var attempts = int.TryParse(config["DB_STARTUP_RETRIES"], out var n) ? n : 30;
        for (var attempt = 1; ; attempt++)
        {
            try
            {
                await migrator.MigrateAsync(cancellationToken);
                break;
            }
            catch (Exception e) when (IsTransient(e) && attempt < attempts)
            {
                log.LogWarning("Database not reachable (attempt {Attempt}/{Max}): {Message}",
                    attempt, attempts, e.Message);
                await Task.Delay(TimeSpan.FromSeconds(2), cancellationToken);
            }
        }

        if (string.Equals(config["SEED_SAMPLE_DATA"], "true", StringComparison.OrdinalIgnoreCase))
            await sampleData.SeedAsync(config["SEED_USER_PASSWORD"], cancellationToken);
    }

    public Task StopAsync(CancellationToken cancellationToken) => Task.CompletedTask;

    // Retry only "not reachable yet" errors. Wrong password, missing database or a bad
    // migration are configuration/code errors and should stop the container immediately.
    private static bool IsTransient(Exception e) => e switch
    {
        PostgresException pg => pg.SqlState is "57P03" /* starting up */ or "53300" /* too many connections */,
        // SocketException: the database host name does not resolve yet (container not started).
        NpgsqlException or TimeoutException or System.Net.Sockets.SocketException => true,
        _ => false,
    };
}
