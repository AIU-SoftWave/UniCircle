using System.Security.Claims;
using System.Text;
using Npgsql;
using UniCircle.Api.Auth;

namespace UniCircle.Api.Activities;

/// <summary>Visibility scope for reading activities based on caller role (SRS §4.1, §5.2).</summary>
internal readonly record struct ActivityVisibility(bool CanSeeAll, Guid? OwnedByOrganizerId)
{
    public static ActivityVisibility For(ClaimsPrincipal user) =>
        user.IsInRole(Roles.Admin)
            ? new ActivityVisibility(CanSeeAll: true, OwnedByOrganizerId: null)
            : user.IsInRole(Roles.Organizer)
                ? new ActivityVisibility(CanSeeAll: false, OwnedByOrganizerId: user.UserId())
                : new ActivityVisibility(CanSeeAll: false, OwnedByOrganizerId: null);

    public bool CanView(string status, Guid familyOrganizerId) =>
        CanSeeAll
        || status == ActivityStatuses.Published
        || (OwnedByOrganizerId is Guid callerId && familyOrganizerId == callerId);
}

/// <summary>Current persisted state of an activity, locked for update.</summary>
internal sealed record ActivityForUpdate(
    Guid Id,
    Guid StudentFamilyId,
    Guid FamilyOrganizerId,
    string Title,
    DateTime StartsAt,
    DateTime EndsAt,
    string Venue,
    int SeatCapacity,
    int RegisteredCount,
    string Status);

internal sealed record ActivityUpdateValues(
    string Title,
    DateTime StartsAt,
    DateTime EndsAt,
    string Venue,
    int SeatCapacity,
    string Status);

internal sealed record UpdateDecision(ActivityUpdateValues? Values, IResult? ErrorResult)
{
    public static UpdateDecision Apply(ActivityUpdateValues values) => new(values, null);
    public static UpdateDecision Reject(IResult error) => new(null, error);
}

internal sealed record UpdateActivityOutcome(bool Found, ActivityResponse? Activity, IResult? ErrorResult)
{
    public static readonly UpdateActivityOutcome NotFound = new(false, null, null);
    public static UpdateActivityOutcome Updated(ActivityResponse activity) => new(true, activity, null);
    public static UpdateActivityOutcome Rejected(IResult error) => new(true, null, error);
}

internal interface IActivityStore
{
    Task<Page<StudentFamilyResponse>> ListFamiliesAsync(int limit, int offset, CancellationToken ct);
    Task<Guid?> GetFamilyOrganizerAsync(Guid familyId, CancellationToken ct);
    Task<ActivityResponse?> CreateActivityAsync(
        Guid familyId, string title, DateTime startsAtUtc, DateTime endsAtUtc, string venue, int seatCapacity,
        CancellationToken ct);
    Task<Page<ActivityResponse>> ListActivitiesAsync(
        ActivityVisibility visibility, Guid? familyId, DateTime? fromUtc, DateTime? toUtc, int limit, int offset,
        CancellationToken ct);
    Task<ActivityResponse?> GetActivityAsync(Guid activityId, ActivityVisibility visibility, CancellationToken ct);
    Task<UpdateActivityOutcome> UpdateActivityAsync(
        Guid activityId, Func<ActivityForUpdate, Task<UpdateDecision>> decide, CancellationToken ct);
}

internal sealed class PostgresActivityStore(NpgsqlDataSource db) : IActivityStore
{
    private const string ActivityColumns = """
        a.id, a.student_family_id, a.title, a.starts_at, a.ends_at, a.venue, a.seat_capacity, a.status,
        (SELECT count(*) FROM registrations r
          WHERE r.activity_id = a.id AND r.status = 'registered')::int AS registered_count
        """;

    public async Task<Page<StudentFamilyResponse>> ListFamiliesAsync(int limit, int offset, CancellationToken ct)
    {
        await using var conn = await db.OpenConnectionAsync(ct);
        var total = await Scalar<long>(conn, "SELECT count(*) FROM student_families", [], ct);

        var items = new List<StudentFamilyResponse>();
        await using var cmd = new NpgsqlCommand(
            "SELECT id, organizer_id, name, category FROM student_families ORDER BY name, id LIMIT @limit OFFSET @offset",
            conn);
        cmd.Parameters.AddWithValue("limit", limit);
        cmd.Parameters.AddWithValue("offset", offset);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct))
        {
            items.Add(new StudentFamilyResponse(
                reader.GetGuid(0), reader.GetGuid(1), reader.GetString(2), reader.GetString(3)));
        }

        return new Page<StudentFamilyResponse>(items, limit, offset, total);
    }

    public async Task<Guid?> GetFamilyOrganizerAsync(Guid familyId, CancellationToken ct)
    {
        await using var conn = await db.OpenConnectionAsync(ct);
        await using var cmd = new NpgsqlCommand("SELECT organizer_id FROM student_families WHERE id = @id", conn);
        cmd.Parameters.AddWithValue("id", familyId);
        return await cmd.ExecuteScalarAsync(ct) is Guid organizerId ? organizerId : null;
    }

    public async Task<ActivityResponse?> CreateActivityAsync(
        Guid familyId, string title, DateTime startsAtUtc, DateTime endsAtUtc, string venue, int seatCapacity,
        CancellationToken ct)
    {
        await using var conn = await db.OpenConnectionAsync(ct);
        // The family lookup and insert are one statement, so a missing family inserts nothing.
        await using var cmd = new NpgsqlCommand($"""
            WITH a AS (
                INSERT INTO activities
                    (student_family_id, organizer_id, title, starts_at, ends_at, venue, seat_capacity, status)
                SELECT f.id, f.organizer_id, @title, @starts, @ends, @venue, @capacity, 'published'
                FROM student_families f WHERE f.id = @family
                RETURNING *
            )
            SELECT {ActivityColumns} FROM a
            """, conn);
        cmd.Parameters.AddWithValue("family", familyId);
        cmd.Parameters.AddWithValue("title", title);
        cmd.Parameters.AddWithValue("starts", startsAtUtc);
        cmd.Parameters.AddWithValue("ends", endsAtUtc);
        cmd.Parameters.AddWithValue("venue", venue);
        cmd.Parameters.AddWithValue("capacity", seatCapacity);

        await using var reader = await cmd.ExecuteReaderAsync(ct);
        return await reader.ReadAsync(ct) ? ReadActivity(reader) : null;
    }

    public async Task<Page<ActivityResponse>> ListActivitiesAsync(
        ActivityVisibility visibility, Guid? familyId, DateTime? fromUtc, DateTime? toUtc, int limit, int offset,
        CancellationToken ct)
    {
        var where = new StringBuilder();
        var parameters = new List<NpgsqlParameter>();
        AppendVisibility(where, parameters, visibility);

        if (familyId is not null)
        {
            where.Append(" AND a.student_family_id = @family");
            parameters.Add(new NpgsqlParameter("family", familyId.Value));
        }
        if (fromUtc is not null)
        {
            where.Append(" AND a.starts_at >= @from");
            parameters.Add(new NpgsqlParameter("from", fromUtc.Value));
        }
        if (toUtc is not null)
        {
            where.Append(" AND a.starts_at <= @to");
            parameters.Add(new NpgsqlParameter("to", toUtc.Value));
        }

        await using var conn = await db.OpenConnectionAsync(ct);
        var total = await Scalar<long>(
            conn,
            $"SELECT count(*) FROM activities a JOIN student_families f ON f.id = a.student_family_id WHERE {where}",
            parameters,
            ct);

        await using var cmd = new NpgsqlCommand($"""
            SELECT {ActivityColumns}
            FROM activities a
            JOIN student_families f ON f.id = a.student_family_id
            WHERE {where}
            ORDER BY a.starts_at, a.id
            LIMIT @limit OFFSET @offset
            """, conn);
        foreach (var p in parameters) cmd.Parameters.Add(p.Clone());
        cmd.Parameters.AddWithValue("limit", limit);
        cmd.Parameters.AddWithValue("offset", offset);

        var items = new List<ActivityResponse>();
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct)) items.Add(ReadActivity(reader));
        return new Page<ActivityResponse>(items, limit, offset, total);
    }

    public async Task<ActivityResponse?> GetActivityAsync(
        Guid activityId, ActivityVisibility visibility, CancellationToken ct)
    {
        var where = new StringBuilder();
        var parameters = new List<NpgsqlParameter>();
        AppendVisibility(where, parameters, visibility);
        where.Append(" AND a.id = @id");
        parameters.Add(new NpgsqlParameter("id", activityId));

        await using var conn = await db.OpenConnectionAsync(ct);
        await using var cmd = new NpgsqlCommand($"""
            SELECT {ActivityColumns}
            FROM activities a
            JOIN student_families f ON f.id = a.student_family_id
            WHERE {where}
            """, conn);
        foreach (var p in parameters) cmd.Parameters.Add(p.Clone());

        await using var reader = await cmd.ExecuteReaderAsync(ct);
        return await reader.ReadAsync(ct) ? ReadActivity(reader) : null;
    }

    public async Task<UpdateActivityOutcome> UpdateActivityAsync(
        Guid activityId, Func<ActivityForUpdate, Task<UpdateDecision>> decide, CancellationToken ct)
    {
        await using var conn = await db.OpenConnectionAsync(ct);
        await using var tx = await conn.BeginTransactionAsync(ct);

        ActivityForUpdate existing;
        await using (var select = new NpgsqlCommand("""
            SELECT a.id, a.student_family_id, f.organizer_id, a.title, a.starts_at, a.ends_at,
                   a.venue, a.seat_capacity, a.status,
                   (SELECT count(*) FROM registrations r
                     WHERE r.activity_id = a.id AND r.status = 'registered')::int AS registered_count
            FROM activities a
            JOIN student_families f ON f.id = a.student_family_id
            WHERE a.id = @id
            FOR UPDATE OF a
            """, conn, tx))
        {
            select.Parameters.AddWithValue("id", activityId);
            await using var reader = await select.ExecuteReaderAsync(ct);
            if (!await reader.ReadAsync(ct))
                return UpdateActivityOutcome.NotFound;

            existing = new ActivityForUpdate(
                reader.GetGuid(0),
                reader.GetGuid(1),
                reader.GetGuid(2),
                reader.GetString(3),
                DateTime.SpecifyKind(reader.GetDateTime(4), DateTimeKind.Utc),
                DateTime.SpecifyKind(reader.GetDateTime(5), DateTimeKind.Utc),
                reader.GetString(6),
                reader.GetInt32(7),
                reader.GetInt32(9),
                reader.GetString(8));
        }

        var decision = await decide(existing);
        if (decision.ErrorResult is not null)
            return UpdateActivityOutcome.Rejected(decision.ErrorResult);

        var values = decision.Values!;
        await using (var update = new NpgsqlCommand("""
            UPDATE activities
            SET title = @title,
                starts_at = @starts,
                ends_at = @ends,
                venue = @venue,
                seat_capacity = @capacity,
                status = @status,
                updated_at = now()
            WHERE id = @id
            """, conn, tx))
        {
            update.Parameters.AddWithValue("id", activityId);
            update.Parameters.AddWithValue("title", values.Title);
            update.Parameters.AddWithValue("starts", values.StartsAt);
            update.Parameters.AddWithValue("ends", values.EndsAt);
            update.Parameters.AddWithValue("venue", values.Venue);
            update.Parameters.AddWithValue("capacity", values.SeatCapacity);
            update.Parameters.AddWithValue("status", values.Status);
            await update.ExecuteNonQueryAsync(ct);
        }

        await tx.CommitAsync(ct);
        return UpdateActivityOutcome.Updated(new ActivityResponse(
            existing.Id,
            existing.StudentFamilyId,
            values.Title,
            values.StartsAt,
            values.EndsAt,
            values.Venue,
            values.SeatCapacity,
            existing.RegisteredCount,
            values.Status));
    }

    private static void AppendVisibility(
        StringBuilder where, List<NpgsqlParameter> parameters, ActivityVisibility visibility)
    {
        if (visibility.CanSeeAll)
        {
            where.Append("TRUE");
        }
        else if (visibility.OwnedByOrganizerId is Guid callerId)
        {
            where.Append("(a.status = 'published' OR f.organizer_id = @caller)");
            parameters.Add(new NpgsqlParameter("caller", callerId));
        }
        else
        {
            // Only published activities are discoverable for students (SRS §4.1).
            where.Append("a.status = 'published'");
        }
    }

    private static ActivityResponse ReadActivity(NpgsqlDataReader r) => new(
        r.GetGuid(0), r.GetGuid(1), r.GetString(2),
        DateTime.SpecifyKind(r.GetDateTime(3), DateTimeKind.Utc),
        DateTime.SpecifyKind(r.GetDateTime(4), DateTimeKind.Utc),
        r.GetString(5), r.GetInt32(6), r.GetInt32(8), r.GetString(7));

    private static async Task<T> Scalar<T>(
        NpgsqlConnection conn, string sql, IEnumerable<NpgsqlParameter> parameters, CancellationToken ct)
    {
        await using var cmd = new NpgsqlCommand(sql, conn);
        foreach (var p in parameters) cmd.Parameters.Add(p.Clone());
        return (T)(await cmd.ExecuteScalarAsync(ct))!;
    }
}
