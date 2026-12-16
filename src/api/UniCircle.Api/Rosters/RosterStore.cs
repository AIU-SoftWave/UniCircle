using Npgsql;
using NpgsqlTypes;
using UniCircle.Api.Attachments;

namespace UniCircle.Api.Rosters;

internal sealed record NewRosterExport(
    Guid UploadedBy,
    Guid ActivityId,
    string S3Key,
    string? S3VersionId,
    string ContentType,
    long SizeBytes,
    string OriginalFilename,
    DateTime ConfirmedAtUtc);

/// <summary>
/// Persistence boundary for roster exports. Keeping SQL behind this interface lets
/// endpoint tests run in memory (no database) while production uses PostgreSQL.
/// </summary>
internal interface IRosterStore
{
    Task<ActivityInfo?> FindActivityAsync(Guid activityId, CancellationToken ct);
    Task<IReadOnlyList<RosterAttendee>> ListRegisteredAttendeesAsync(Guid activityId, CancellationToken ct);
    Task<Guid> RecordExportAsync(NewRosterExport export, CancellationToken ct);
}

internal sealed class PostgresRosterStore(NpgsqlDataSource dataSource) : IRosterStore
{
    public async Task<ActivityInfo?> FindActivityAsync(Guid activityId, CancellationToken ct)
    {
        await using var cmd = dataSource.CreateCommand("""
            SELECT a.id, a.student_family_id, f.organizer_id, a.status
            FROM activities a
            JOIN student_families f ON f.id = a.student_family_id
            WHERE a.id = @id
            """);
        cmd.Parameters.AddWithValue("id", activityId);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        if (!await reader.ReadAsync(ct)) return null;
        return new ActivityInfo(reader.GetGuid(0), reader.GetGuid(1), reader.GetGuid(2), reader.GetString(3));
    }

    public async Task<IReadOnlyList<RosterAttendee>> ListRegisteredAttendeesAsync(
        Guid activityId, CancellationToken ct)
    {
        await using var cmd = dataSource.CreateCommand("""
            SELECT r.id, u.email, r.registered_at, r.status
            FROM registrations r
            JOIN users u ON u.id = r.student_id
            WHERE r.activity_id = @activity_id AND r.status = 'registered'
            ORDER BY r.registered_at ASC, r.id ASC
            """);
        cmd.Parameters.AddWithValue("activity_id", activityId);

        var attendees = new List<RosterAttendee>();
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct))
        {
            attendees.Add(new RosterAttendee(
                reader.GetGuid(0),
                reader.GetString(1),
                DateTime.SpecifyKind(reader.GetDateTime(2), DateTimeKind.Utc),
                reader.GetString(3)));
        }
        return attendees;
    }

    public async Task<Guid> RecordExportAsync(NewRosterExport export, CancellationToken ct)
    {
        await using var cmd = dataSource.CreateCommand("""
            INSERT INTO attachments
                (uploaded_by, activity_id, registration_id, kind, s3_key, s3_version_id,
                 content_type, size_bytes, status, original_filename, confirmed_at)
            VALUES
                (@uploaded_by, @activity_id, NULL, @kind, @s3_key, @s3_version_id,
                 @content_type, @size_bytes, 'confirmed', @original_filename, @confirmed_at)
            RETURNING id
            """);
        cmd.Parameters.AddWithValue("uploaded_by", export.UploadedBy);
        cmd.Parameters.AddWithValue("activity_id", export.ActivityId);
        cmd.Parameters.AddWithValue("kind", RosterCsvBuilder.RosterKind);
        cmd.Parameters.AddWithValue("s3_key", export.S3Key);
        cmd.Parameters.Add(new NpgsqlParameter("s3_version_id", NpgsqlDbType.Text)
        {
            Value = (object?)export.S3VersionId ?? DBNull.Value,
        });
        cmd.Parameters.AddWithValue("content_type", export.ContentType);
        cmd.Parameters.AddWithValue("size_bytes", export.SizeBytes);
        cmd.Parameters.AddWithValue("original_filename", export.OriginalFilename);
        cmd.Parameters.AddWithValue("confirmed_at", export.ConfirmedAtUtc);
        return (Guid)(await cmd.ExecuteScalarAsync(ct))!;
    }
}
