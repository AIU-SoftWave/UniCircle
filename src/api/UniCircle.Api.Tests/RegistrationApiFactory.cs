using System.Globalization;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Npgsql;
using UniCircle.Api.Auth;

namespace UniCircle.Api.Tests;

/// <summary>
/// Runs the real API pipeline (including startup migrations) against PostgreSQL, for the
/// registration endpoints and the atomic-capacity concurrency test. The test database is
/// configured with TEST_DB_HOST / TEST_DB_PORT / TEST_DB_NAME / TEST_DB_USER /
/// TEST_DB_PASSWORD (defaults: 127.0.0.1:5432, unicircle_test / unicircle_test). Every test
/// inserts its own synthetic users and activities, so tests do not clean up or share rows.
/// Signed-in requests use the same <c>X-Test-User: role:guid</c> header as <see cref="ApiFactory"/>.
/// </summary>
public sealed class RegistrationApiFactory : WebApplicationFactory<Program>
{
    private readonly object _gate = new();
    private Task? _started;

    public static string ConnectionString { get; } = BuildConnectionString();

    public Task EnsureStartedAsync()
    {
        lock (_gate) _started ??= StartCoreAsync();
        return _started;
    }

    public HttpClient ClientAs(string? role, Guid? userId = null)
    {
        var client = CreateClient();
        if (role is not null)
            client.DefaultRequestHeaders.Add(ApiFactory.TestUserHeader, $"{role}:{userId ?? Guid.NewGuid()}");
        return client;
    }

    public async Task<Guid> CreateUserAsync(string role)
    {
        var id = Guid.NewGuid();
        await using var conn = new NpgsqlConnection(ConnectionString);
        await conn.OpenAsync();
        await using var cmd = new NpgsqlCommand(
            "INSERT INTO users (id, email, role) VALUES (@id, @email, @role)", conn);
        cmd.Parameters.AddWithValue("id", id);
        cmd.Parameters.AddWithValue("email", $"{role}-{id:N}@example.test");
        cmd.Parameters.AddWithValue("role", role);
        await cmd.ExecuteNonQueryAsync();
        return id;
    }

    public async Task<TestActivity> CreateActivityAsync(int seatCapacity, string status = "published")
    {
        var organizerId = await CreateUserAsync(Roles.Organizer);
        var familyId = Guid.NewGuid();
        var activityId = Guid.NewGuid();
        var title = $"Synthetic Activity {activityId:N}";
        var startsAt = DateTime.UtcNow.AddDays(2);
        var endsAt = startsAt.AddHours(4);

        await using var conn = new NpgsqlConnection(ConnectionString);
        await conn.OpenAsync();
        await using (var family = new NpgsqlCommand("""
            INSERT INTO student_families (id, organizer_id, name, category)
            VALUES (@id, @organizer, @name, 'hackathon')
            """, conn))
        {
            family.Parameters.AddWithValue("id", familyId);
            family.Parameters.AddWithValue("organizer", organizerId);
            family.Parameters.AddWithValue("name", $"Synthetic Family {familyId:N}");
            await family.ExecuteNonQueryAsync();
        }
        await using (var activity = new NpgsqlCommand("""
            INSERT INTO activities
                (id, student_family_id, organizer_id, title, starts_at, ends_at, venue, seat_capacity, status)
            VALUES (@id, @family, @organizer, @title, @starts, @ends, 'Campus Hall A', @capacity, @status)
            """, conn))
        {
            activity.Parameters.AddWithValue("id", activityId);
            activity.Parameters.AddWithValue("family", familyId);
            activity.Parameters.AddWithValue("organizer", organizerId);
            activity.Parameters.AddWithValue("title", title);
            activity.Parameters.AddWithValue("starts", startsAt);
            activity.Parameters.AddWithValue("ends", endsAt);
            activity.Parameters.AddWithValue("capacity", seatCapacity);
            activity.Parameters.AddWithValue("status", status);
            await activity.ExecuteNonQueryAsync();
        }

        return new TestActivity(activityId, title, organizerId, familyId);
    }

    public async Task<RegistrationRow?> FindRegistrationAsync(Guid registrationId)
    {
        await using var conn = new NpgsqlConnection(ConnectionString);
        await conn.OpenAsync();
        await using var cmd = new NpgsqlCommand("""
            SELECT id, activity_id, student_id, status, registered_at, cancelled_at
            FROM registrations WHERE id = @id
            """, conn);
        cmd.Parameters.AddWithValue("id", registrationId);
        await using var reader = await cmd.ExecuteReaderAsync();
        if (!await reader.ReadAsync()) return null;
        return new RegistrationRow(
            reader.GetGuid(0),
            reader.GetGuid(1),
            reader.GetGuid(2),
            reader.GetString(3),
            DateTime.SpecifyKind(reader.GetDateTime(4), DateTimeKind.Utc),
            reader.IsDBNull(5) ? null : DateTime.SpecifyKind(reader.GetDateTime(5), DateTimeKind.Utc));
    }

    public async Task<long> CountRegistrationsAsync(Guid activityId, string? status = null)
    {
        await using var conn = new NpgsqlConnection(ConnectionString);
        await conn.OpenAsync();
        var sql = status is null
            ? "SELECT count(*) FROM registrations WHERE activity_id = @activity"
            : "SELECT count(*) FROM registrations WHERE activity_id = @activity AND status = @status";
        await using var cmd = new NpgsqlCommand(sql, conn);
        cmd.Parameters.AddWithValue("activity", activityId);
        if (status is not null) cmd.Parameters.AddWithValue("status", status);
        return (long)(await cmd.ExecuteScalarAsync())!;
    }

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        var csb = new NpgsqlConnectionStringBuilder(ConnectionString);
        builder.UseSetting("DB_HOST", csb.Host);
        builder.UseSetting("DB_PORT", csb.Port.ToString(CultureInfo.InvariantCulture));
        builder.UseSetting("DB_NAME", csb.Database);
        builder.UseSetting("DB_USER", csb.Username);
        builder.UseSetting("DB_PASSWORD", csb.Password);
        builder.UseSetting("DB_STARTUP_RETRIES", "1");
        builder.UseSetting("SEED_SAMPLE_DATA", "false");
        builder.UseSetting("AUTH_COOKIE_SECURE", "false");

        builder.ConfigureTestServices(services =>
        {
            services.AddAuthentication().AddScheme<AuthenticationSchemeOptions, TestAuthHandler>(
                TestAuthHandler.SchemeName, _ => { });
            services.PostConfigure<PolicySchemeOptions>(AuthSetup.DefaultScheme, o =>
            {
                var real = o.ForwardDefaultSelector!;
                o.ForwardDefaultSelector = ctx =>
                    ctx.Request.Headers.ContainsKey(ApiFactory.TestUserHeader)
                        ? TestAuthHandler.SchemeName
                        : real(ctx);
            });
        });
    }

    private async Task StartCoreAsync()
    {
        // First CreateClient starts the host and runs DatabaseStartup (migrations).
        using var client = CreateClient();
        await Task.CompletedTask;
    }

    private static string BuildConnectionString()
    {
        var builder = new NpgsqlConnectionStringBuilder
        {
            Host = Environment.GetEnvironmentVariable("TEST_DB_HOST") ?? "127.0.0.1",
            Port = int.TryParse(Environment.GetEnvironmentVariable("TEST_DB_PORT"), out var port) ? port : 5432,
            Database = Environment.GetEnvironmentVariable("TEST_DB_NAME") ?? "unicircle_test",
            Username = Environment.GetEnvironmentVariable("TEST_DB_USER") ?? "unicircle_test",
            Password = Environment.GetEnvironmentVariable("TEST_DB_PASSWORD") ?? "unicircle_test",
            Timeout = 5,
            CommandTimeout = 15,
        };
        return builder.ConnectionString;
    }
}

public sealed record TestActivity(Guid Id, string Title, Guid OrganizerId, Guid FamilyId);

public sealed record RegistrationRow(
    Guid Id, Guid ActivityId, Guid StudentId, string Status, DateTime RegisteredAt, DateTime? CancelledAt);
