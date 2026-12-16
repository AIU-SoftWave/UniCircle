namespace UniCircle.Api.Attachments;

/// <summary>POST /api/activities/{activityId}/attachments/upload-url body.</summary>
internal sealed record ActivityUploadUrlRequest(
    string? Kind,
    string? ContentType,
    long? SizeBytes,
    string? FileName);

/// <summary>POST /api/users/me/cv/upload-url body.</summary>
internal sealed record CvUploadUrlRequest(
    string? ContentType,
    long? SizeBytes,
    Guid? RegistrationId,
    string? FileName);

internal sealed record UploadUrlResponse(
    Guid AttachmentId,
    string ObjectKey,
    string UploadUrl,
    IReadOnlyDictionary<string, string> Fields,
    DateTimeOffset ExpiresAt);

internal sealed record ConfirmAttachmentResponse(
    Guid AttachmentId,
    string Kind,
    string Status,
    string S3VersionId,
    string ContentType,
    long SizeBytes,
    DateTime ConfirmedAt);

internal sealed record AttachmentSummaryResponse(
    Guid AttachmentId,
    string Kind,
    string ObjectKey,
    string ContentType,
    long SizeBytes,
    string S3VersionId,
    DateTime ConfirmedAt,
    string? FileName);

internal sealed record AttachmentListResponse(IReadOnlyList<AttachmentSummaryResponse> Items);

internal sealed record DownloadUrlResponse(
    Guid AttachmentId,
    string ObjectKey,
    string DownloadUrl,
    string S3VersionId,
    DateTimeOffset ExpiresAt);
