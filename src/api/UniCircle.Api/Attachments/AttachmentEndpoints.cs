using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using UniCircle.Api.Activities;
using UniCircle.Api.Auth;
using UniCircle.Api.Http;
using UniCircle.Api.Storage;

namespace UniCircle.Api.Attachments;

/// <summary>
/// S3 attachment endpoints (Issue #50, SRS §5):
/// organizer/admin presigned-POST upload + confirm for versioned activity posters/rulebooks,
/// authenticated listing/download, and student presigned-POST upload + confirm + download of
/// their own synthetic CV. Every upload is validated before S3 issues a presigned POST, and
/// confirmed with HeadObject before it becomes visible.
/// </summary>
internal static class AttachmentEndpoints
{
    public static void MapAttachmentEndpoints(this IEndpointRouteBuilder app)
    {
        var api = app.MapGroup("/api");
        api.MapPost("/activities/{activityId:guid}/attachments/upload-url", CreateActivityUploadUrl)
            .RequireAuthorization(AuthPolicies.OrganizerOrAdmin);
        api.MapPost("/activities/{activityId:guid}/attachments/{attachmentId:guid}/confirm", ConfirmActivityAttachment)
            .RequireAuthorization(AuthPolicies.OrganizerOrAdmin);
        api.MapGet("/activities/{activityId:guid}/attachments", ListActivityAttachments);
        api.MapGet("/activities/{activityId:guid}/attachments/{attachmentId:guid}/download-url", DownloadActivityAttachment);

        api.MapPost("/users/me/cv/upload-url", CreateCvUploadUrl)
            .RequireAuthorization(AuthPolicies.Student);
        api.MapPost("/users/me/cv/{attachmentId:guid}/confirm", ConfirmCvAttachment)
            .RequireAuthorization(AuthPolicies.Student);
        api.MapGet("/users/me/cv/download-url", DownloadCv)
            .RequireAuthorization(AuthPolicies.Student);
    }

    private static async Task<IResult> CreateActivityUploadUrl(
        Guid activityId,
        ActivityUploadUrlRequest? req,
        ClaimsPrincipal user,
        IAuthorizationService authz,
        IAttachmentStore store,
        IObjectStorage storage,
        TimeProvider time,
        CancellationToken ct)
    {
        var errors = AttachmentRules.ValidateActivityUpload(req);
        if (errors.Count > 0) return ApiErrors.Validation(errors);

        var kind = req!.Kind!.Trim().ToLowerInvariant();
        var contentType = AttachmentRules.NormalizeContentType(req.ContentType!);
        var sizeBytes = req.SizeBytes!.Value;

        if (!AttachmentRules.IsAllowedContentType(kind, contentType))
            return ApiErrors.UnsupportedMediaType(kind == AttachmentRules.PosterKind
                ? "Posters must be PNG or JPEG (image/png, image/jpeg)."
                : "Rulebooks must be PDF (application/pdf).");
        if (sizeBytes > AttachmentRules.MaxBytesFor(kind))
            return ApiErrors.PayloadTooLarge(kind == AttachmentRules.PosterKind
                ? "Posters must be at most 5 MB."
                : "Rulebooks must be at most 10 MB.");

        if (user.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        var activity = await store.FindActivityAsync(activityId, ct);
        if (activity is null) return ApiErrors.NotFound("Activity");
        if (!(await authz.AuthorizeAsync(user, new FamilyResource(activity.StudentFamilyId, activity.OrganizerId),
                AuthPolicies.ManageFamily)).Succeeded)
            return ApiErrors.Forbidden("NOT_FAMILY_ORGANIZER",
                "Only the family's lead organizer or an admin can manage attachments for this activity.");

        var key = kind == AttachmentRules.PosterKind
            ? AttachmentRules.PosterKey(activityId)
            : AttachmentRules.RulebookKey(activityId);

        return await CreateUploadAsync(
            new NewAttachment(userId, activityId, null, kind, key, contentType, sizeBytes, CleanFileName(req.FileName)),
            store, storage, time, ct);
    }

    private static async Task<IResult> CreateCvUploadUrl(
        CvUploadUrlRequest? req,
        ClaimsPrincipal user,
        IAttachmentStore store,
        IObjectStorage storage,
        TimeProvider time,
        CancellationToken ct)
    {
        var errors = AttachmentRules.ValidateCvUpload(req);
        if (errors.Count > 0) return ApiErrors.Validation(errors);

        var contentType = AttachmentRules.NormalizeContentType(req!.ContentType!);
        var sizeBytes = req.SizeBytes!.Value;

        if (!AttachmentRules.IsAllowedContentType(AttachmentRules.CvKind, contentType))
            return ApiErrors.UnsupportedMediaType("CVs must be PDF (application/pdf).");
        if (sizeBytes > AttachmentRules.MaxBytesFor(AttachmentRules.CvKind))
            return ApiErrors.PayloadTooLarge("CVs must be at most 10 MB.");

        if (user.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        if (req.RegistrationId is { } registrationId)
        {
            var owner = await store.FindRegistrationOwnerAsync(registrationId, ct);
            if (owner is null)
                return ApiErrors.Validation([new FieldError("registration_id", "No registration has this id.")]);
            if (owner != userId)
                return ApiErrors.Forbidden("REGISTRATION_NOT_OWNED",
                    "A CV can only be linked to your own registration.");
        }

        var key = AttachmentRules.CvKey(userId);
        return await CreateUploadAsync(
            new NewAttachment(userId, null, req.RegistrationId, AttachmentRules.CvKind, key,
                contentType, sizeBytes, CleanFileName(req.FileName)),
            store, storage, time, ct);
    }

    private static async Task<IResult> CreateUploadAsync(
        NewAttachment attachment,
        IAttachmentStore store,
        IObjectStorage storage,
        TimeProvider time,
        CancellationToken ct)
    {
        var presigned = await storage.CreatePresignedUploadAsync(
            attachment.S3Key, attachment.ContentType, attachment.SizeBytes,
            AttachmentRules.UploadUrlLifetime, ct);
        var record = await store.InsertAsync(attachment, ct);
        var expiresAt = time.GetUtcNow().Add(AttachmentRules.UploadUrlLifetime);

        var location = attachment.ActivityId is { } activityId
            ? $"/api/activities/{activityId}/attachments/{record.Id}"
            : $"/api/users/me/cv/{record.Id}";
        return Results.Created(location, new UploadUrlResponse(
            record.Id, record.S3Key, presigned.Url, presigned.Fields, expiresAt));
    }

    private static async Task<IResult> ConfirmActivityAttachment(
        Guid activityId,
        Guid attachmentId,
        ClaimsPrincipal user,
        IAuthorizationService authz,
        IAttachmentStore store,
        IObjectStorage storage,
        TimeProvider time,
        CancellationToken ct)
    {
        var activity = await store.FindActivityAsync(activityId, ct);
        if (activity is null) return ApiErrors.NotFound("Activity");

        var record = await store.FindByIdAsync(attachmentId, ct);
        if (record is null || record.ActivityId != activityId
            || !AttachmentRules.IsActivityKind(record.Kind))
            return ApiErrors.NotFound("Attachment");

        if (!(await authz.AuthorizeAsync(user, new FamilyResource(activity.StudentFamilyId, activity.OrganizerId),
                AuthPolicies.ManageFamily)).Succeeded)
            return ApiErrors.Forbidden("NOT_FAMILY_ORGANIZER",
                "Only the family's lead organizer or an admin can confirm attachments for this activity.");

        return await CompleteConfirmationAsync(
            record, AttachmentRules.MaxBytesFor(record.Kind), store, storage, time, ct);
    }

    private static async Task<IResult> ConfirmCvAttachment(
        Guid attachmentId,
        ClaimsPrincipal user,
        IAttachmentStore store,
        IObjectStorage storage,
        TimeProvider time,
        CancellationToken ct)
    {
        if (user.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        var record = await store.FindByIdAsync(attachmentId, ct);
        if (record is null || record.Kind != AttachmentRules.CvKind || record.UploadedBy != userId)
            return ApiErrors.NotFound("CV attachment"); // do not reveal another user's attachment

        return await CompleteConfirmationAsync(
            record, AttachmentRules.MaxBytesFor(AttachmentRules.CvKind), store, storage, time, ct);
    }

    private static async Task<IResult> CompleteConfirmationAsync(
        AttachmentRecord record,
        long maxBytes,
        IAttachmentStore store,
        IObjectStorage storage,
        TimeProvider time,
        CancellationToken ct)
    {
        if (record.Status == "confirmed")
            return ApiErrors.Conflict("ALREADY_CONFIRMED", "This attachment is already confirmed.");

        var stored = await storage.HeadAsync(record.S3Key, ct);
        if (stored is null)
            return ApiErrors.Conflict("UPLOAD_NOT_FOUND",
                "The object was not found in S3. Upload the file before confirming.");

        if (string.IsNullOrWhiteSpace(stored.ContentType)
            || AttachmentRules.NormalizeContentType(stored.ContentType) != record.ContentType)
            return ApiErrors.UnsupportedMediaType(
                "The stored object's Content-Type does not match the declared content_type.");

        if (stored.SizeBytes > maxBytes)
            return ApiErrors.PayloadTooLarge("The uploaded file exceeds the permitted size.");
        if (stored.SizeBytes != record.SizeBytes)
            return ApiErrors.Conflict("SIZE_MISMATCH",
                "The stored object size does not match the declared size_bytes.");
        if (string.IsNullOrWhiteSpace(stored.VersionId))
            return ApiErrors.Conflict("VERSION_ID_MISSING",
                "S3 did not return a VersionId. The bucket must have versioning enabled.");

        var confirmedAt = time.GetUtcNow().UtcDateTime;
        if (!await store.ConfirmAsync(record.Id, stored.VersionId, confirmedAt, ct))
            return ApiErrors.Conflict("ALREADY_CONFIRMED", "This attachment is already confirmed.");

        return Results.Ok(new ConfirmAttachmentResponse(
            record.Id, record.Kind, "confirmed", stored.VersionId,
            record.ContentType, stored.SizeBytes, confirmedAt));
    }

    private static async Task<IResult> ListActivityAttachments(
        Guid activityId, ClaimsPrincipal user, IAttachmentStore store, CancellationToken ct)
    {
        var activity = await store.FindActivityAsync(activityId, ct);
        if (activity is null || !ActivityVisibility.For(user).CanView(activity.Status, activity.OrganizerId))
            return ApiErrors.NotFound("Activity");

        var records = await store.ListCurrentConfirmedForActivityAsync(activityId, ct);
        var items = records.Select(r => new AttachmentSummaryResponse(
            r.Id, r.Kind, r.S3Key, r.ContentType, r.SizeBytes,
            r.S3VersionId ?? string.Empty, r.ConfirmedAtUtc!.Value, r.OriginalFilename)).ToList();
        return Results.Ok(new AttachmentListResponse(items));
    }

    private static async Task<IResult> DownloadActivityAttachment(
        Guid activityId,
        Guid attachmentId,
        ClaimsPrincipal user,
        IAttachmentStore store,
        IObjectStorage storage,
        TimeProvider time,
        CancellationToken ct)
    {
        var activity = await store.FindActivityAsync(activityId, ct);
        if (activity is null || !ActivityVisibility.For(user).CanView(activity.Status, activity.OrganizerId))
            return ApiErrors.NotFound("Activity");

        var record = await store.FindByIdAsync(attachmentId, ct);
        if (record is null || record.ActivityId != activityId
            || !AttachmentRules.IsActivityKind(record.Kind)
            || record.Status != "confirmed"
            || string.IsNullOrWhiteSpace(record.S3VersionId))
            return ApiErrors.NotFound("Attachment");

        var url = await storage.CreatePresignedDownloadAsync(
            record.S3Key, record.S3VersionId, AttachmentRules.DownloadUrlLifetime, ct);
        return Results.Ok(new DownloadUrlResponse(
            record.Id, record.S3Key, url, record.S3VersionId,
            time.GetUtcNow().Add(AttachmentRules.DownloadUrlLifetime)));
    }

    private static async Task<IResult> DownloadCv(
        ClaimsPrincipal user,
        IAttachmentStore store,
        IObjectStorage storage,
        TimeProvider time,
        CancellationToken ct)
    {
        if (user.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        var record = await store.FindLatestConfirmedCvAsync(userId, ct);
        if (record is null
            || record.Kind != AttachmentRules.CvKind
            || record.Status != "confirmed"
            || string.IsNullOrWhiteSpace(record.S3VersionId))
            return ApiErrors.NotFound("CV");

        var url = await storage.CreatePresignedDownloadAsync(
            record.S3Key, record.S3VersionId, AttachmentRules.DownloadUrlLifetime, ct);
        return Results.Ok(new DownloadUrlResponse(
            record.Id, record.S3Key, url, record.S3VersionId,
            time.GetUtcNow().Add(AttachmentRules.DownloadUrlLifetime)));
    }

    private static string? CleanFileName(string? fileName) =>
        string.IsNullOrWhiteSpace(fileName) ? null : fileName.Trim();
}
