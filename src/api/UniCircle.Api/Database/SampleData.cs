using Microsoft.AspNetCore.Identity;
using Npgsql;
using UniCircle.Api.Auth;

namespace UniCircle.Api.Database;

/// <summary>
/// Inserts synthetic users and student families (no real PII, @example.test only)
/// when SEED_SAMPLE_DATA=true. Fixed IDs make them easy to use from curl.
/// Every seeded user signs in with SEED_USER_PASSWORD (from .env, never in Git).
/// Safe to run on every start: existing rows are kept; only a missing or changed
/// seed password is (re)hashed.
/// </summary>
internal sealed class SampleData(NpgsqlDataSource dataSource, PasswordService passwords, ILogger<SampleData> logger)
{
    public const int MinPasswordLength = 12;

    public static readonly Guid OrganizerId = Guid.Parse("00000000-0000-4000-8000-000000000001");
    public static readonly Guid AdminId = Guid.Parse("00000000-0000-4000-8000-000000000002");
    public static readonly Guid StudentId = Guid.Parse("00000000-0000-4000-8000-000000000003");
    // A second organizer, so ownership checks (403 on another organizer's family) can be shown.
    public static readonly Guid Organizer2Id = Guid.Parse("00000000-0000-4000-8000-000000000004");

    private static readonly (Guid Id, string Email, string Role)[] Users =
    [
        (OrganizerId, "organizer1@example.test", Roles.Organizer),
        (AdminId, "admin1@example.test", Roles.Admin),
        (StudentId, "student1@example.test", Roles.Student),
        (Organizer2Id, "organizer2@example.test", Roles.Organizer),
    ];

    private static readonly (Guid Id, Guid OrganizerId, string Name, string Category)[] Families =
    [
        (Guid.Parse("00000000-0000-4000-8000-0000000000f1"), OrganizerId, "Synthetic Sports Family", "sports"),
        (Guid.Parse("00000000-0000-4000-8000-0000000000f2"), OrganizerId, "Synthetic Job Fair Family", "job_fair"),
        (Guid.Parse("00000000-0000-4000-8000-0000000000f3"), OrganizerId, "Synthetic Hackathon Family", "hackathon"),
        (Guid.Parse("00000000-0000-4000-8000-0000000000f4"), OrganizerId, "Synthetic Tech Club", "technical_club"),
        (Guid.Parse("00000000-0000-4000-8000-0000000000f5"), OrganizerId, "Synthetic Cultural Club", "cultural_club"),
        (Guid.Parse("00000000-0000-4000-8000-0000000000f6"), Organizer2Id, "Synthetic Robotics Club", "technical_club"),
    ];

    public static void ValidatePassword(string? password)
    {
        if (string.IsNullOrWhiteSpace(password) || password.Length < MinPasswordLength)
            throw new InvalidOperationException(
                $"SEED_USER_PASSWORD must be set (at least {MinPasswordLength} characters) when SEED_SAMPLE_DATA=true.");
    }

    public async Task SeedAsync(string? password, CancellationToken ct)
    {
        ValidatePassword(password);

        await using var conn = await dataSource.OpenConnectionAsync(ct);
        await using var tx = await conn.BeginTransactionAsync(ct);

        var updated = 0;
        foreach (var (id, email, role) in Users)
        {
            await using (var insert = new NpgsqlCommand("""
                INSERT INTO users (id, email, role) VALUES (@id, @email, @role)
                ON CONFLICT DO NOTHING
                """, conn, tx))
            {
                insert.Parameters.AddWithValue("id", id);
                insert.Parameters.AddWithValue("email", email);
                insert.Parameters.AddWithValue("role", role);
                await insert.ExecuteNonQueryAsync(ct);
            }

            string? currentHash;
            await using (var select = new NpgsqlCommand("SELECT password_hash FROM users WHERE id = @id", conn, tx))
            {
                select.Parameters.AddWithValue("id", id);
                currentHash = await select.ExecuteScalarAsync(ct) as string;
            }
            if (currentHash is not null && passwords.Verify(currentHash, password!) != PasswordVerificationResult.Failed)
                continue;

            // New or changed seed password: store the hash and end existing sessions.
            await using var update = new NpgsqlCommand("""
                UPDATE users SET password_hash = @hash, security_stamp = gen_random_uuid()::text,
                                 failed_login_count = 0, lockout_until = NULL, updated_at = now()
                WHERE id = @id
                """, conn, tx);
            update.Parameters.AddWithValue("id", id);
            update.Parameters.AddWithValue("hash", passwords.Hash(password!));
            await update.ExecuteNonQueryAsync(ct);
            updated++;
        }

        foreach (var (id, organizerId, name, category) in Families)
        {
            await using var cmd = new NpgsqlCommand("""
                INSERT INTO student_families (id, organizer_id, name, category)
                VALUES (@id, @organizer, @name, @category)
                ON CONFLICT DO NOTHING
                """, conn, tx);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("organizer", organizerId);
            cmd.Parameters.AddWithValue("name", name);
            cmd.Parameters.AddWithValue("category", category);
            await cmd.ExecuteNonQueryAsync(ct);
        }

        await tx.CommitAsync(ct);
        logger.LogInformation(
            "Synthetic sample data ensured ({Users} users, {Updated} password(s) set, {Families} student families)",
            Users.Length, updated, Families.Length);
    }
}
