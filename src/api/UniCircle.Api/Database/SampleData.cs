using Npgsql;

namespace UniCircle.Api.Database;

/// <summary>
/// Inserts synthetic users and student families (no real PII, @example.test only)
/// when SEED_SAMPLE_DATA=true. Fixed IDs make the families easy to use from curl.
/// Safe to run on every start: existing rows are left untouched.
/// </summary>
internal sealed class SampleData(NpgsqlDataSource dataSource, ILogger<SampleData> logger)
{
    public static readonly Guid OrganizerId = Guid.Parse("00000000-0000-4000-8000-000000000001");
    public static readonly Guid AdminId = Guid.Parse("00000000-0000-4000-8000-000000000002");
    public static readonly Guid StudentId = Guid.Parse("00000000-0000-4000-8000-000000000003");

    private static readonly (Guid Id, string Name, string Category)[] Families =
    [
        (Guid.Parse("00000000-0000-4000-8000-0000000000f1"), "Synthetic Sports Family", "sports"),
        (Guid.Parse("00000000-0000-4000-8000-0000000000f2"), "Synthetic Job Fair Family", "job_fair"),
        (Guid.Parse("00000000-0000-4000-8000-0000000000f3"), "Synthetic Hackathon Family", "hackathon"),
        (Guid.Parse("00000000-0000-4000-8000-0000000000f4"), "Synthetic Tech Club", "technical_club"),
        (Guid.Parse("00000000-0000-4000-8000-0000000000f5"), "Synthetic Cultural Club", "cultural_club"),
    ];

    public async Task SeedAsync(CancellationToken ct)
    {
        await using var conn = await dataSource.OpenConnectionAsync(ct);
        await using var tx = await conn.BeginTransactionAsync(ct);

        foreach (var (id, email, role) in new[]
                 {
                     (OrganizerId, "organizer1@example.test", "organizer"),
                     (AdminId, "admin1@example.test", "admin"),
                     (StudentId, "student1@example.test", "student"),
                 })
        {
            await using var cmd = new NpgsqlCommand("""
                INSERT INTO users (id, email, role) VALUES (@id, @email, @role)
                ON CONFLICT DO NOTHING
                """, conn, tx);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("email", email);
            cmd.Parameters.AddWithValue("role", role);
            await cmd.ExecuteNonQueryAsync(ct);
        }

        foreach (var (id, name, category) in Families)
        {
            await using var cmd = new NpgsqlCommand("""
                INSERT INTO student_families (id, organizer_id, name, category)
                VALUES (@id, @organizer, @name, @category)
                ON CONFLICT DO NOTHING
                """, conn, tx);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("organizer", OrganizerId);
            cmd.Parameters.AddWithValue("name", name);
            cmd.Parameters.AddWithValue("category", category);
            await cmd.ExecuteNonQueryAsync(ct);
        }

        await tx.CommitAsync(ct);
        logger.LogInformation("Synthetic sample data ensured ({Count} student families)", Families.Length);
    }
}
