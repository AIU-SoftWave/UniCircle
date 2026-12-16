namespace UniCircle.Api.Rosters;

/// <summary>Response for <c>POST /api/activities/{activityId}/roster-exports</c> (Issue #51, SRS §5).</summary>
internal sealed record RosterExportResponse(
    Guid ExportId,
    string ObjectKey,
    int RowCount,
    string DownloadUrl,
    string? S3VersionId,
    DateTimeOffset ExpiresAt);
