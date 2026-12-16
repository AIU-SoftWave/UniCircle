using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using UniCircle.Api.Auth;
using UniCircle.Api.Http;

namespace UniCircle.Api.Activities;

/// <summary>
/// Student family and activity endpoints (Issues #23, #47, #48):
/// - GET /api/student-families (paginated, any authenticated user)
/// - POST /api/activities (Organizer of family or Admin)
/// - GET /api/activities (filtered/paginated; published-only for Students)
/// - GET /api/activities/{activityId} (activity details + seat capacity / registered / remaining)
/// - PATCH /api/activities/{activityId} (partial update/archive; Organizer of family or Admin)
/// </summary>
internal static class ActivityEndpoints
{
    public static void MapActivityEndpoints(this IEndpointRouteBuilder app)
    {
        var api = app.MapGroup("/api");
        api.MapGet("/student-families", ListFamilies);
        api.MapPost("/activities", CreateActivity).RequireAuthorization(AuthPolicies.OrganizerOrAdmin);
        api.MapGet("/activities", ListActivities);
        api.MapGet("/activities/{activityId:guid}", GetActivity);
        api.MapPatch("/activities/{activityId:guid}", UpdateActivity).RequireAuthorization(AuthPolicies.OrganizerOrAdmin);
    }

    private static async Task<IResult> ListFamilies(
        IActivityStore store, int? limit, int? offset, CancellationToken ct)
    {
        var errors = ActivityValidation.ValidateList(null, null, limit, offset);
        if (errors.Count > 0) return ApiErrors.Validation(errors);
        int take = limit ?? ActivityValidation.DefaultLimit, skip = offset ?? 0;

        return Results.Ok(await store.ListFamiliesAsync(take, skip, ct));
    }

    private static async Task<IResult> CreateActivity(
        CreateActivityRequest? req, ClaimsPrincipal user, IAuthorizationService authz,
        IActivityStore store, ILoggerFactory loggers, CancellationToken ct)
    {
        var errors = ActivityValidation.ValidateCreate(req);
        if (errors.Count > 0) return ApiErrors.Validation(errors);

        var familyId = req!.StudentFamilyId!.Value;
        var organizerId = await store.GetFamilyOrganizerAsync(familyId, ct);
        if (organizerId is null)
            return ApiErrors.Validation([new FieldError("student_family_id", "No student family has this id.")]);

        if (!(await authz.AuthorizeAsync(user, new FamilyResource(familyId, organizerId.Value),
                AuthPolicies.ManageFamily)).Succeeded)
        {
            return ApiErrors.Forbidden("NOT_FAMILY_ORGANIZER",
                "Only the family's lead organizer or an admin can create activities for it.");
        }

        var created = await store.CreateActivityAsync(
            familyId,
            req.Title!.Trim(),
            req.StartsAt!.Value.UtcDateTime,
            req.EndsAt!.Value.UtcDateTime,
            req.Venue!.Trim(),
            req.SeatCapacity!.Value,
            ct);
        if (created is null)
            return ApiErrors.Validation([new FieldError("student_family_id", "No student family has this id.")]);

        loggers.CreateLogger("Activities").LogInformation(
            "Activity {ActivityId} created in family {FamilyId} by user {UserId}",
            created.Id, created.StudentFamilyId, user.UserId());
        return Results.Created($"/api/activities/{created.Id}", created);
    }

    private static async Task<IResult> ListActivities(
        ClaimsPrincipal user, IActivityStore store, Guid? family_id, DateTimeOffset? from, DateTimeOffset? to,
        int? limit, int? offset, CancellationToken ct)
    {
        var errors = ActivityValidation.ValidateList(from, to, limit, offset);
        if (errors.Count > 0) return ApiErrors.Validation(errors);
        int take = limit ?? ActivityValidation.DefaultLimit, skip = offset ?? 0;

        var page = await store.ListActivitiesAsync(
            VisibilityFor(user), family_id, from?.UtcDateTime, to?.UtcDateTime, take, skip, ct);
        return Results.Ok(page);
    }

    private static async Task<IResult> GetActivity(
        Guid activityId, ClaimsPrincipal user, IActivityStore store, CancellationToken ct)
    {
        var activity = await store.GetActivityAsync(activityId, VisibilityFor(user), ct);
        return activity is not null ? Results.Ok(activity) : ApiErrors.NotFound("Activity");
    }

    private static async Task<IResult> UpdateActivity(
        Guid activityId, UpdateActivityRequest? req, ClaimsPrincipal user, IAuthorizationService authz,
        IActivityStore store, ILoggerFactory loggers, CancellationToken ct)
    {
        var errors = ActivityValidation.ValidateUpdate(req);
        if (errors.Count > 0) return ApiErrors.Validation(errors);

        var outcome = await store.UpdateActivityAsync(activityId, async existing =>
        {
            if (!(await authz.AuthorizeAsync(
                    user,
                    new FamilyResource(existing.StudentFamilyId, existing.FamilyOrganizerId),
                    AuthPolicies.ManageFamily)).Succeeded)
            {
                return UpdateDecision.Reject(ApiErrors.Forbidden("NOT_FAMILY_ORGANIZER",
                    "Only the family's lead organizer or an admin can update activities for this family."));
            }

            if (existing.Status == ActivityStatuses.Archived && req!.Status == ActivityStatuses.Published)
            {
                return UpdateDecision.Reject(ApiErrors.Conflict("ACTIVITY_ARCHIVED",
                    "Archived activities cannot be re-published."));
            }

            var startsAt = req!.StartsAt?.UtcDateTime ?? existing.StartsAt;
            var endsAt = req.EndsAt?.UtcDateTime ?? existing.EndsAt;
            if (endsAt <= startsAt)
            {
                return UpdateDecision.Reject(ApiErrors.Validation(
                    [new FieldError("ends_at", "Must be after starts_at.")]));
            }

            var seatCapacity = req.SeatCapacity ?? existing.SeatCapacity;
            if (seatCapacity < existing.RegisteredCount)
            {
                return UpdateDecision.Reject(ApiErrors.Conflict("CAPACITY_BELOW_REGISTRATIONS",
                    $"seat_capacity ({seatCapacity}) cannot be less than the current registered count ({existing.RegisteredCount})."));
            }

            return UpdateDecision.Apply(new ActivityUpdateValues(
                req.Title?.Trim() ?? existing.Title,
                startsAt,
                endsAt,
                req.Venue?.Trim() ?? existing.Venue,
                seatCapacity,
                req.Status ?? existing.Status));
        }, ct);

        if (!outcome.Found) return ApiErrors.NotFound("Activity");
        if (outcome.ErrorResult is not null) return outcome.ErrorResult;

        var updated = outcome.Activity!;
        loggers.CreateLogger("Activities").LogInformation(
            "Activity {ActivityId} updated in family {FamilyId} by user {UserId} (status={Status}, capacity={SeatCapacity})",
            updated.Id, updated.StudentFamilyId, user.UserId(), updated.Status, updated.SeatCapacity);
        return Results.Ok(updated);
    }

    private static ActivityVisibility VisibilityFor(ClaimsPrincipal user) =>
        user.IsInRole(Roles.Admin)
            ? new ActivityVisibility(CanSeeAll: true, OwnedByOrganizerId: null)
            : user.IsInRole(Roles.Organizer)
                ? new ActivityVisibility(CanSeeAll: false, OwnedByOrganizerId: user.UserId())
                : new ActivityVisibility(CanSeeAll: false, OwnedByOrganizerId: null);
}
