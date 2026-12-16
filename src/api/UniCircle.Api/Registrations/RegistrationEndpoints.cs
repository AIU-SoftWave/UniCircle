using Microsoft.AspNetCore.Authorization;
using Npgsql;
using UniCircle.Api.Activities;
using UniCircle.Api.Auth;
using UniCircle.Api.Http;

namespace UniCircle.Api.Registrations;

/// <summary>
/// Workflow 2 vertical slice (Issue #49): student registration, cancellation and the
/// caller's registration list (SRS §5, FR-04/FR-06/FR-07). All endpoints are Student-only
/// (SRS §5.2); cancellation additionally checks that the registration belongs to the caller.
/// </summary>
internal static class RegistrationEndpoints
{
    public static void MapRegistrationEndpoints(this IEndpointRouteBuilder app)
    {
        var api = app.MapGroup("/api");
        api.MapPost("/activities/{activityId:guid}/registrations", Register)
            .RequireAuthorization(AuthPolicies.Student);
        api.MapGet("/users/me/registrations", ListMyRegistrations)
            .RequireAuthorization(AuthPolicies.Student);
        api.MapDelete("/registrations/{registrationId:guid}", CancelRegistration)
            .RequireAuthorization(AuthPolicies.Student);
    }

    /// <summary>
    /// Registers the signed-in student. The activity row is locked (<c>SELECT ... FOR UPDATE</c>)
    /// inside one transaction, so the count of <c>registered</c> rows can never exceed
    /// <c>seat_capacity</c> even when many requests arrive at once. A cancelled row for the
    /// same student is reactivated (<c>200</c>) instead of inserting a duplicate.
    /// </summary>
    private static async Task<IResult> Register(
        Guid activityId, HttpContext http, NpgsqlDataSource db, ILoggerFactory loggers, CancellationToken ct)
    {
        if (http.User.UserId() is not { } studentId) return ApiErrors.Unauthenticated();

        await using var conn = await db.OpenConnectionAsync(ct);
        await using var tx = await conn.BeginTransactionAsync(ct);

        string activityStatus;
        int seatCapacity;
        await using (var lockActivity = new NpgsqlCommand(
            "SELECT status, seat_capacity FROM activities WHERE id = @id FOR UPDATE", conn, tx))
        {
            lockActivity.Parameters.AddWithValue("id", activityId);
            await using var reader = await lockActivity.ExecuteReaderAsync(ct);
            if (!await reader.ReadAsync(ct)) return ApiErrors.NotFound("Activity");
            activityStatus = reader.GetString(0);
            seatCapacity = reader.GetInt32(1);
        }

        // Only published activities can be joined; draft/archived behave as not discoverable.
        if (activityStatus != "published") return ApiErrors.NotFound("Activity");

        Guid? existingId = null;
        string? existingStatus = null;
        await using (var existing = new NpgsqlCommand("""
            SELECT id, status FROM registrations
            WHERE activity_id = @activity AND student_id = @student
            FOR UPDATE
            """, conn, tx))
        {
            existing.Parameters.AddWithValue("activity", activityId);
            existing.Parameters.AddWithValue("student", studentId);
            await using var reader = await existing.ExecuteReaderAsync(ct);
            if (await reader.ReadAsync(ct))
            {
                existingId = reader.GetGuid(0);
                existingStatus = reader.GetString(1);
            }
        }

        if (existingStatus == "registered")
            return Conflict("DUPLICATE_REGISTRATION", "You are already registered for this activity.");

        int registeredCount;
        await using (var count = new NpgsqlCommand("""
            SELECT count(*) FROM registrations
            WHERE activity_id = @activity AND status = 'registered'
            """, conn, tx))
        {
            count.Parameters.AddWithValue("activity", activityId);
            registeredCount = Convert.ToInt32(await count.ExecuteScalarAsync(ct));
        }

        if (registeredCount >= seatCapacity)
            return Conflict("ACTIVITY_FULL", "This activity has no seats left.");

        Guid registrationId;
        if (existingId is { } id)
        {
            // Re-registration after cancellation reactivates the same row (SRS §4.1).
            await using var reactivate = new NpgsqlCommand("""
                UPDATE registrations
                SET status = 'registered', registered_at = now(), cancelled_at = NULL
                WHERE id = @id
                """, conn, tx);
            reactivate.Parameters.AddWithValue("id", id);
            await reactivate.ExecuteNonQueryAsync(ct);
            registrationId = id;
        }
        else
        {
            await using var insert = new NpgsqlCommand("""
                INSERT INTO registrations (activity_id, student_id, status)
                VALUES (@activity, @student, 'registered')
                RETURNING id
                """, conn, tx);
            insert.Parameters.AddWithValue("activity", activityId);
            insert.Parameters.AddWithValue("student", studentId);
            registrationId = (Guid)(await insert.ExecuteScalarAsync(ct))!;
        }

        await tx.CommitAsync(ct);

        var response = new RegistrationCreatedResponse(registrationId, activityId, "registered");
        loggers.CreateLogger("Registrations").LogInformation(
            "Student {StudentId} {Action} activity {ActivityId} (registration {RegistrationId})",
            studentId, existingId is null ? "registered for" : "reactivated", activityId, registrationId);

        return existingId is null
            ? Results.Json(response, statusCode: StatusCodes.Status201Created)
            : Results.Ok(response);
    }

    private static async Task<IResult> ListMyRegistrations(
        HttpContext http, NpgsqlDataSource db, int? limit, int? offset, CancellationToken ct)
    {
        if (http.User.UserId() is not { } studentId) return ApiErrors.Unauthenticated();
        var errors = RegistrationValidation.ValidateList(limit, offset);
        if (errors.Count > 0) return ApiErrors.Validation(errors);
        int take = limit ?? RegistrationValidation.DefaultLimit, skip = offset ?? 0;

        await using var conn = await db.OpenConnectionAsync(ct);
        long total;
        await using (var count = new NpgsqlCommand(
            "SELECT count(*) FROM registrations WHERE student_id = @student", conn))
        {
            count.Parameters.AddWithValue("student", studentId);
            total = (long)(await count.ExecuteScalarAsync(ct))!;
        }

        var items = new List<RegistrationItemResponse>();
        await using var cmd = new NpgsqlCommand("""
            SELECT r.id, r.status, r.registered_at, r.cancelled_at,
                   a.id, a.student_family_id, a.title, a.starts_at, a.ends_at, a.venue,
                   a.seat_capacity, a.status
            FROM registrations r
            JOIN activities a ON a.id = r.activity_id
            WHERE r.student_id = @student
            ORDER BY r.registered_at DESC, r.id
            LIMIT @limit OFFSET @offset
            """, conn);
        cmd.Parameters.AddWithValue("student", studentId);
        cmd.Parameters.AddWithValue("limit", take);
        cmd.Parameters.AddWithValue("offset", skip);
        await using (var reader = await cmd.ExecuteReaderAsync(ct))
        {
            while (await reader.ReadAsync(ct))
            {
                items.Add(new RegistrationItemResponse(
                    reader.GetGuid(0),
                    reader.GetString(1),
                    AsUtc(reader.GetDateTime(2)),
                    reader.IsDBNull(3) ? null : AsUtc(reader.GetDateTime(3)),
                    new RegistrationActivityResponse(
                        reader.GetGuid(4),
                        reader.GetGuid(5),
                        reader.GetString(6),
                        AsUtc(reader.GetDateTime(7)),
                        AsUtc(reader.GetDateTime(8)),
                        reader.GetString(9),
                        reader.GetInt32(10),
                        reader.GetString(11))));
            }
        }

        return Results.Ok(new Page<RegistrationItemResponse>(items, take, skip, total));
    }

    /// <summary>
    /// Cancels one of the caller's registrations. Unknown ids are <c>404</c>; another
    /// student's registration is <c>403</c>. Cancelling an already cancelled row is a no-op
    /// and still returns <c>204</c>.
    /// </summary>
    private static async Task<IResult> CancelRegistration(
        Guid registrationId, HttpContext http, NpgsqlDataSource db, ILoggerFactory loggers, CancellationToken ct)
    {
        if (http.User.UserId() is not { } studentId) return ApiErrors.Unauthenticated();

        await using var conn = await db.OpenConnectionAsync(ct);
        await using var tx = await conn.BeginTransactionAsync(ct);

        Guid ownerId;
        string status;
        await using (var lookup = new NpgsqlCommand(
            "SELECT student_id, status FROM registrations WHERE id = @id FOR UPDATE", conn, tx))
        {
            lookup.Parameters.AddWithValue("id", registrationId);
            await using var reader = await lookup.ExecuteReaderAsync(ct);
            if (!await reader.ReadAsync(ct)) return ApiErrors.NotFound("Registration");
            ownerId = reader.GetGuid(0);
            status = reader.GetString(1);
        }

        if (ownerId != studentId)
            return ApiErrors.Forbidden(message: "You can only cancel your own registrations.");

        if (status == "registered")
        {
            await using var update = new NpgsqlCommand("""
                UPDATE registrations SET status = 'cancelled', cancelled_at = now()
                WHERE id = @id
                """, conn, tx);
            update.Parameters.AddWithValue("id", registrationId);
            await update.ExecuteNonQueryAsync(ct);
            await tx.CommitAsync(ct);
            loggers.CreateLogger("Registrations").LogInformation(
                "Student {StudentId} cancelled registration {RegistrationId}", studentId, registrationId);
        }

        return Results.NoContent();
    }

    private static IResult Conflict(string code, string message) =>
        Results.Json(new ErrorEnvelope(new ApiError(code, message)), statusCode: StatusCodes.Status409Conflict);

    private static DateTime AsUtc(DateTime value) => DateTime.SpecifyKind(value, DateTimeKind.Utc);
}
