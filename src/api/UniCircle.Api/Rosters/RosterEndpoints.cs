using System.Security.Claims;
using System.Text;
using Microsoft.AspNetCore.Authorization;
using UniCircle.Api.Activities;
using UniCircle.Api.Attachments;
using UniCircle.Api.Auth;
using UniCircle.Api.Http;
using UniCircle.Api.Storage;

namespace UniCircle.Api.Rosters;

/// <summary>
/// Attendee roster CSV export endpoint (Issue #51, FR-10, SRS §4.2/§5):
/// generates a CSV of registered attendees, uploads it to private S3, records it in
/// <c>attachments</c>, and returns a short-lived presigned download URL.
/// </summary>
internal static class RosterEndpoints
{
    private static readonly UTF8Encoding Utf8NoBom = new(encoderShouldEmitUTF8Identifier: false);

    public static void MapRosterEndpoints(this IEndpointRouteBuilder app)
    {
        app.MapGroup("/api")
            .MapPost("/activities/{activityId:guid}/roster-exports", ExportRoster)
            .RequireAuthorization(AuthPolicies.OrganizerOrAdmin);
    }

    private static async Task<IResult> ExportRoster(
        Guid activityId,
        ClaimsPrincipal user,
        IAuthorizationService authz,
        IRosterStore store,
        IObjectStorage storage,
        TimeProvider time,
        ILoggerFactory loggers,
        CancellationToken ct)
    {
        if (user.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        var activity = await store.FindActivityAsync(activityId, ct);
        if (activity is null || !ActivityVisibility.For(user).CanView(activity.Status, activity.OrganizerId))
            return ApiErrors.NotFound("Activity");

        if (!(await authz.AuthorizeAsync(user, new FamilyResource(activity.StudentFamilyId, activity.OrganizerId),
                AuthPolicies.ManageFamily)).Succeeded)
        {
            return ApiErrors.Forbidden("NOT_FAMILY_ORGANIZER",
                "Only the family's lead organizer or an admin can export rosters for this activity.");
        }

        var attendees = await store.ListRegisteredAttendeesAsync(activityId, ct);
        var csv = RosterCsvBuilder.Build(attendees);
        var bytes = Utf8NoBom.GetBytes(csv);
        var key = RosterCsvBuilder.ObjectKey(activityId);

        await using (var stream = new MemoryStream(bytes, writable: false))
        {
            await storage.PutAsync(key, RosterCsvBuilder.ContentType, stream, ct);
        }

        var stored = await storage.HeadAsync(key, ct);
        var versionId = string.IsNullOrWhiteSpace(stored?.VersionId) ? null : stored.VersionId;

        var now = time.GetUtcNow();
        var exportId = await store.RecordExportAsync(new NewRosterExport(
            userId,
            activityId,
            key,
            versionId,
            RosterCsvBuilder.ContentType,
            bytes.LongLength,
            Path.GetFileName(key),
            now.UtcDateTime), ct);

        var downloadUrl = await storage.CreatePresignedDownloadAsync(
            key, versionId, AttachmentRules.DownloadUrlLifetime, ct);

        loggers.CreateLogger("Rosters").LogInformation(
            "Roster export {ExportId} created for activity {ActivityId} by user {UserId} with {RowCount} rows",
            exportId, activityId, userId, attendees.Count);

        return Results.Created(
            $"/api/activities/{activityId}/roster-exports/{exportId}",
            new RosterExportResponse(
                exportId,
                key,
                attendees.Count,
                downloadUrl,
                versionId,
                now.Add(AttachmentRules.DownloadUrlLifetime)));
    }
}
