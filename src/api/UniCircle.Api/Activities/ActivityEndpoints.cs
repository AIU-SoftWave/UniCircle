using System.Security.Claims;
using System.Text;
using Microsoft.AspNetCore.Authorization;
using Npgsql;
using UniCircle.Api.Auth;
using UniCircle.Api.Http;

namespace UniCircle.Api.Activities;

/// <summary>
/// Vertical-slice endpoints (Issue #23): student families + create/list/get activities.
/// Every endpoint needs a signed-in user (fallback policy, Issue #47). Creating an activity
/// needs the Organizer or Admin role and ownership of the family (SRS §5.2); the activity
/// is owned by the family's lead organizer, also when an admin creates it.
/// </summary>
internal static class ActivityEndpoints
{
    private const string ActivityColumns = """
        a.id, a.student_family_id, a.title, a.starts_at, a.ends_at, a.venue, a.seat_capacity, a.status,
        (SELECT count(*) FROM registrations r
          WHERE r.activity_id = a.id AND r.status = 'registered')::int AS registered_count
        """;

    public static void MapActivityEndpoints(this IEndpointRouteBuilder app)
    {
        var api = app.MapGroup("/api");
        api.MapGet("/student-families", ListFamilies);
        api.MapPost("/activities", CreateActivity).RequireAuthorization(AuthPolicies.OrganizerOrAdmin);
        api.MapGet("/activities", ListActivities);
        api.MapGet("/activities/{activityId:guid}", GetActivity);
    }

    private static async Task<IResult> ListFamilies(
        NpgsqlDataSource db, int? limit, int? offset, CancellationToken ct)
    {
        var errors = ActivityValidation.ValidateList(null, null, limit, offset);
        if (errors.Count > 0) return ApiErrors.Validation(errors);
        int take = limit ?? ActivityValidation.DefaultLimit, skip = offset ?? 0;

        await using var conn = await db.OpenConnectionAsync(ct);
        var total = await Scalar<long>(conn, "SELECT count(*) FROM student_families", [], ct);

        var items = new List<StudentFamilyResponse>();
        await using var cmd = new NpgsqlCommand(
            "SELECT id, name, category FROM student_families ORDER BY name, id LIMIT @limit OFFSET @offset", conn);
        cmd.Parameters.AddWithValue("limit", take);
        cmd.Parameters.AddWithValue("offset", skip);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct))
            items.Add(new StudentFamilyResponse(reader.GetGuid(0), reader.GetString(1), reader.GetString(2)));

        return Results.Ok(new Page<StudentFamilyResponse>(items, take, skip, total));
    }

    private static async Task<IResult> CreateActivity(
        CreateActivityRequest? req, ClaimsPrincipal user, IAuthorizationService authz,
        NpgsqlDataSource db, ILoggerFactory loggers, CancellationToken ct)
    {
        var errors = ActivityValidation.ValidateCreate(req);
        if (errors.Count > 0) return ApiErrors.Validation(errors);

        await using var conn = await db.OpenConnectionAsync(ct);
        var familyId = req!.StudentFamilyId!.Value;
        await using (var owner = new NpgsqlCommand("SELECT organizer_id FROM student_families WHERE id = @id", conn))
        {
            owner.Parameters.AddWithValue("id", familyId);
            if (await owner.ExecuteScalarAsync(ct) is not Guid organizerId)
                return ApiErrors.Validation([new FieldError("student_family_id", "No student family has this id.")]);
            if (!(await authz.AuthorizeAsync(user, new FamilyResource(familyId, organizerId),
                    AuthPolicies.ManageFamily)).Succeeded)
                return ApiErrors.Forbidden("NOT_FAMILY_ORGANIZER",
                    "Only the family's lead organizer or an admin can create activities for it.");
        }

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
        cmd.Parameters.AddWithValue("title", req.Title!.Trim());
        cmd.Parameters.AddWithValue("starts", req.StartsAt!.Value.UtcDateTime);
        cmd.Parameters.AddWithValue("ends", req.EndsAt!.Value.UtcDateTime);
        cmd.Parameters.AddWithValue("venue", req.Venue!.Trim());
        cmd.Parameters.AddWithValue("capacity", req.SeatCapacity!.Value);

        await using var reader = await cmd.ExecuteReaderAsync(ct);
        if (!await reader.ReadAsync(ct))
            return ApiErrors.Validation([new FieldError("student_family_id", "No student family has this id.")]);

        var created = ReadActivity(reader);
        loggers.CreateLogger("Activities").LogInformation(
            "Activity {ActivityId} created in family {FamilyId} by user {UserId}",
            created.Id, created.StudentFamilyId, user.UserId());
        return Results.Created($"/api/activities/{created.Id}", created);
    }

    private static async Task<IResult> ListActivities(
        NpgsqlDataSource db, Guid? family_id, DateTimeOffset? from, DateTimeOffset? to,
        int? limit, int? offset, CancellationToken ct)
    {
        var errors = ActivityValidation.ValidateList(from, to, limit, offset);
        if (errors.Count > 0) return ApiErrors.Validation(errors);
        int take = limit ?? ActivityValidation.DefaultLimit, skip = offset ?? 0;

        // Only published activities are discoverable (SRS §4.1).
        var where = new StringBuilder("a.status = 'published'");
        var parameters = new List<NpgsqlParameter>();
        if (family_id is not null)
        {
            where.Append(" AND a.student_family_id = @family");
            parameters.Add(new NpgsqlParameter("family", family_id.Value));
        }
        if (from is not null)
        {
            where.Append(" AND a.starts_at >= @from");
            parameters.Add(new NpgsqlParameter("from", from.Value.UtcDateTime));
        }
        if (to is not null)
        {
            where.Append(" AND a.starts_at <= @to");
            parameters.Add(new NpgsqlParameter("to", to.Value.UtcDateTime));
        }

        await using var conn = await db.OpenConnectionAsync(ct);
        var total = await Scalar<long>(conn, $"SELECT count(*) FROM activities a WHERE {where}", parameters, ct);

        await using var cmd = new NpgsqlCommand($"""
            SELECT {ActivityColumns} FROM activities a
            WHERE {where}
            ORDER BY a.starts_at, a.id
            LIMIT @limit OFFSET @offset
            """, conn);
        foreach (var p in parameters) cmd.Parameters.Add(p.Clone());
        cmd.Parameters.AddWithValue("limit", take);
        cmd.Parameters.AddWithValue("offset", skip);

        var items = new List<ActivityResponse>();
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct)) items.Add(ReadActivity(reader));
        return Results.Ok(new Page<ActivityResponse>(items, take, skip, total));
    }

    private static async Task<IResult> GetActivity(Guid activityId, NpgsqlDataSource db, CancellationToken ct)
    {
        await using var conn = await db.OpenConnectionAsync(ct);
        await using var cmd = new NpgsqlCommand(
            $"SELECT {ActivityColumns} FROM activities a WHERE a.id = @id AND a.status = 'published'", conn);
        cmd.Parameters.AddWithValue("id", activityId);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        return await reader.ReadAsync(ct)
            ? Results.Ok(ReadActivity(reader))
            : ApiErrors.NotFound("Activity");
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
