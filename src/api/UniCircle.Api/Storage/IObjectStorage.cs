namespace UniCircle.Api.Storage;

/// <summary>Presigned S3 form POST (URL + policy/signature fields) for a direct browser upload.</summary>
internal sealed record PresignedUpload(string Url, IReadOnlyDictionary<string, string> Fields);

/// <summary>Metadata returned by S3 HeadObject for a stored object.</summary>
internal sealed record StoredObject(long SizeBytes, string? ContentType, string? VersionId);

/// <summary>
/// Small wrapper around the private S3 bucket (ADR-002) so endpoints can be tested
/// without contacting AWS. Production uses <see cref="S3ObjectStorage"/> with the
/// default AWS credential chain (EC2 <c>LabInstanceProfile</c> via IMDSv2).
/// </summary>
internal interface IObjectStorage
{
    Task<PresignedUpload> CreatePresignedUploadAsync(
        string key, string contentType, long sizeBytes, TimeSpan expiresIn, CancellationToken ct);

    Task<StoredObject?> HeadAsync(string key, CancellationToken ct);

    Task<string> CreatePresignedDownloadAsync(
        string key, string? versionId, TimeSpan expiresIn, CancellationToken ct);

    /// <summary>Server-side upload, e.g. for generated roster CSV exports (Issue #51).</summary>
    Task PutAsync(string key, string contentType, Stream content, CancellationToken ct);
}
