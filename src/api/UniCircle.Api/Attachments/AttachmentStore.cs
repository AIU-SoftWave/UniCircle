using Npgsql;

namespace UniCircle.Api.Attachments;

internal sealed record ActivityInfo(Guid Id, Guid StudentFamilyId, Guid OrganizerId, string Status);

internal sealed record AttachmentRecord(
    Guid Id,
    Guid UploadedBy,
    Guid? ActivityId,
    Guid? RegistrationId,
    string Kind,
    string S3Key,
    string? S3VersionId,
    string ContentType,
    long SizeBytes,
    string Status,
    string? OriginalFilename,
    DateTime CreatedAtUtc,
    DateTime? ConfirmedAtUtc);

internal sealed record NewAttachment(
    Guid UploadedBy,
    Guid? ActivityId,
    Guid? RegistrationId,
    string Kind,
    string S3Key,
    string ContentType,
    long SizeBytes,
    string? OriginalFilename);

/// <summary>
/// Persistence boundary for attachment metadata. Keeping SQL behind this interface lets
/// endpoint tests run in memory (no database) while production uses PostgreSQL.
/// </summary>
internal interface IAttachmentStore
{
    Task<ActivityInfo?> FindActivityAsync(Guid activityId, CancellationToken ct);
    Task<Guid?> FindRegistrationOwnerAsync(Guid registrationId, CancellationToken ct);
    Task<AttachmentRecord> InsertAsync(NewAttachment attachment, CancellationToken ct);
    Task<AttachmentRecord?> FindByIdAsync(Guid attachmentId, CancellationToken ct);
    Task<bool> ConfirmAsync(Guid attachmentId, string s3VersionId, DateTime confirmedAtUtc, CancellationToken ct);
    Task<IReadOnlyList<AttachmentRecord>> ListCurrentConfirmedForActivityAsync(Guid activityId, CancellationToken ct);
    Task<AttachmentRecord?> FindLatestConfirmedCvAsync(Guid userId, CancellationToken ct);
}

internal sealed class PostgresAttachmentStore(NpgsqlDataSource dataSource) : IAttachmentStore
{
    private const string Columns = """
        id, uploaded_by, activity_id, registration_id, kind, s3_key, s3_version_id,
        content_type, size_bytes, status, original_filename, created_at, confirmed_at
        """;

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

    public async Task<Guid?> FindRegistrationOwnerAsync(Guid registrationId, CancellationToken ct)
    {
        await using var cmd = dataSource.CreateCommand(
            "SELECT student_id FROM registrations WHERE id = @id");
        cmd.Parameters.AddWithValue("id", registrationId);
        return await cmd.ExecuteScalarAsync(ct) is Guid studentId ? studentId : null;
    }

    public async Task<AttachmentRecord> InsertAsync(NewAttachment attachment, CancellationToken ct)
    {
        await using var cmd = dataSource.CreateCommand($"""
            INSERT INTO attachments
                (uploaded_by, activity_id, registration_id, kind, s3_key, content_type,
                 size_bytes, status, original_filename)
            VALUES
                (@uploaded_by, @activity_id, @registration_id, @kind, @s3_key, @content_type,
                 @size_bytes, 'pending', @original_filename)
            RETURNING {Columns}
            """);
        cmd.Parameters.AddWithValue("uploaded_by", attachment.UploadedBy);
        cmd.Parameters.Add(new NpgsqlParameter("activity_id", NpgsqlTypes.NpgsqlDbType.Uuid)
        {
            Value = (object?)attachment.ActivityId ?? DBNull.Value,
        });
        cmd.Parameters.Add(new NpgsqlParameter("registration_id", NpgsqlTypes.NpgsqlDbType.Uuid)
        {
            Value = (object?)attachment.RegistrationId ?? DBNull.Value,
        });
        cmd.Parameters.AddWithValue("kind", attachment.Kind);
        cmd.Parameters.AddWithValue("s3_key", attachment.S3Key);
        cmd.Parameters.AddWithValue("content_type", attachment.ContentType);
        cmd.Parameters.AddWithValue("size_bytes", attachment.SizeBytes);
        cmd.Parameters.Add(new NpgsqlParameter("original_filename", NpgsqlTypes.NpgsqlDbType.Text)
        {
            Value = (object?)attachment.OriginalFilename ?? DBNull.Value,
        });
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        await reader.ReadAsync(ct);
        return Read(reader);
    }

    public async Task<AttachmentRecord?> FindByIdAsync(Guid attachmentId, CancellationToken ct)
    {
        await using var cmd = dataSource.CreateCommand(
            $"SELECT {Columns} FROM attachments WHERE id = @id");
        cmd.Parameters.AddWithValue("id", attachmentId);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        return await reader.ReadAsync(ct) ? Read(reader) : null;
    }

    public async Task<bool> ConfirmAsync(
        Guid attachmentId, string s3VersionId, DateTime confirmedAtUtc, CancellationToken ct)
    {
        await using var cmd = dataSource.CreateCommand("""
            UPDATE attachments
            SET status = 'confirmed', s3_version_id = @version, confirmed_at = @confirmed
            WHERE id = @id AND status = 'pending'
            """);
        cmd.Parameters.AddWithValue("version", s3VersionId);
        cmd.Parameters.AddWithValue("confirmed", confirmedAtUtc);
        cmd.Parameters.AddWithValue("id", attachmentId);
        return await cmd.ExecuteNonQueryAsync(ct) == 1;
    }

    public async Task<IReadOnlyList<AttachmentRecord>> ListCurrentConfirmedForActivityAsync(
        Guid activityId, CancellationToken ct)
    {
        // One current poster and one current rulebook: latest confirmed row per stable key.
        await using var cmd = dataSource.CreateCommand($"""
            SELECT DISTINCT ON (kind) {Columns}
            FROM attachments
            WHERE activity_id = @id AND status = 'confirmed' AND kind IN ('poster', 'rulebook')
            ORDER BY kind, confirmed_at DESC, created_at DESC, id DESC
            """);
        cmd.Parameters.AddWithValue("id", activityId);
        var items = new List<AttachmentRecord>();
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct)) items.Add(Read(reader));
        return items;
    }

    public async Task<AttachmentRecord?> FindLatestConfirmedCvAsync(Guid userId, CancellationToken ct)
    {
        await using var cmd = dataSource.CreateCommand($"""
            SELECT {Columns}
            FROM attachments
            WHERE uploaded_by = @id AND kind = 'cv' AND status = 'confirmed'
            ORDER BY confirmed_at DESC, created_at DESC, id DESC
            LIMIT 1
            """);
        cmd.Parameters.AddWithValue("id", userId);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        return await reader.ReadAsync(ct) ? Read(reader) : null;
    }

    private static AttachmentRecord Read(NpgsqlDataReader r) => new(
        r.GetGuid(0),
        r.GetGuid(1),
        r.IsDBNull(2) ? null : r.GetGuid(2),
        r.IsDBNull(3) ? null : r.GetGuid(3),
        r.GetString(4),
        r.GetString(5),
        r.IsDBNull(6) ? null : r.GetString(6),
        r.GetString(7),
        r.GetInt64(8),
        r.GetString(9),
        r.IsDBNull(10) ? null : r.GetString(10),
        DateTime.SpecifyKind(r.GetDateTime(11), DateTimeKind.Utc),
        r.IsDBNull(12) ? null : DateTime.SpecifyKind(r.GetDateTime(12), DateTimeKind.Utc));
}
