using Npgsql;

namespace UniCircle.Api.Database;

/// <summary>
/// Builds the PostgreSQL connection string from the variables in .env.example
/// (DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD). No defaults for secrets.
/// </summary>
internal static class DatabaseSettings
{
    public static string BuildConnectionString(IConfiguration config)
    {
        var builder = new NpgsqlConnectionStringBuilder
        {
            Host = Required(config, "DB_HOST"),
            Port = int.TryParse(config["DB_PORT"], out var port) ? port : 5432,
            Database = Required(config, "DB_NAME"),
            Username = Required(config, "DB_USER"),
            Password = Required(config, "DB_PASSWORD"),
            // Fail fast so /health/ready and startup retries stay responsive.
            Timeout = 5,
            CommandTimeout = 15,
        };
        return builder.ConnectionString;
    }

    private static string Required(IConfiguration config, string key) =>
        string.IsNullOrWhiteSpace(config[key])
            ? throw new InvalidOperationException($"Environment variable {key} is required.")
            : config[key]!;
}
