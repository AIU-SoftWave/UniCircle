using System.Net;
using Amazon;
using Amazon.S3;
using Amazon.S3.Model;

namespace UniCircle.Api.Storage;

/// <summary>
/// Amazon S3 implementation of <see cref="IObjectStorage"/>. It uses the AWS SDK's
/// default credential chain only (on EC2 this resolves the attached
/// <c>LabInstanceProfile</c> through IMDSv2); no access keys are read or required.
/// Bucket and region come from <c>S3_BUCKET</c> and <c>AWS_REGION</c>.
/// </summary>
internal sealed class S3ObjectStorage : IObjectStorage, IDisposable
{
    private const string DefaultRegion = "us-east-1";
    private readonly AmazonS3Client _client;
    private readonly string _bucket;
    private readonly TimeProvider _time;

    public S3ObjectStorage(IConfiguration config, TimeProvider time)
    {
        var bucket = config["S3_BUCKET"];
        if (string.IsNullOrWhiteSpace(bucket))
            throw new InvalidOperationException("Environment variable S3_BUCKET is required.");

        var regionName = config["AWS_REGION"];
        if (string.IsNullOrWhiteSpace(regionName)) regionName = DefaultRegion;

        _bucket = bucket.Trim();
        _time = time;
        // No explicit credentials: the SDK default chain uses the EC2 instance role (IMDSv2).
        _client = new AmazonS3Client(RegionEndpoint.GetBySystemName(regionName.Trim()));
    }

    public async Task<PresignedUpload> CreatePresignedUploadAsync(
        string key, string contentType, long sizeBytes, TimeSpan expiresIn, CancellationToken ct)
    {
        var request = new CreatePresignedPostRequest
        {
            BucketName = _bucket,
            Key = key,
            Expires = _time.GetUtcNow().UtcDateTime.Add(expiresIn),
            Fields = new Dictionary<string, string> { ["Content-Type"] = contentType },
            Conditions =
            [
                new ExactMatchCondition("Content-Type", contentType),
                // The client declares the exact file size; S3 rejects a different or larger file.
                new ContentLengthRangeCondition(sizeBytes, sizeBytes),
            ],
        };

        var response = await _client.CreatePresignedPostAsync(request);
        return new PresignedUpload(response.Url, response.Fields);
    }

    public async Task<StoredObject?> HeadAsync(string key, CancellationToken ct)
    {
        try
        {
            var response = await _client.GetObjectMetadataAsync(new GetObjectMetadataRequest
            {
                BucketName = _bucket,
                Key = key,
            }, ct);
            return new StoredObject(
                response.ContentLength,
                string.IsNullOrWhiteSpace(response.ContentType) ? null : response.ContentType,
                string.IsNullOrWhiteSpace(response.VersionId) ? null : response.VersionId);
        }
        catch (AmazonS3Exception e) when (
            e.StatusCode == HttpStatusCode.NotFound || e.ErrorCode is "NoSuchKey" or "NotFound")
        {
            return null;
        }
    }

    public async Task<string> CreatePresignedDownloadAsync(
        string key, string? versionId, TimeSpan expiresIn, CancellationToken ct)
    {
        var request = new GetPreSignedUrlRequest
        {
            BucketName = _bucket,
            Key = key,
            Verb = HttpVerb.GET,
            Protocol = Protocol.HTTPS,
            Expires = _time.GetUtcNow().UtcDateTime.Add(expiresIn),
            VersionId = versionId,
        };
        return await _client.GetPreSignedURLAsync(request);
    }

    public async Task PutAsync(string key, string contentType, Stream content, CancellationToken ct)
    {
        await _client.PutObjectAsync(new PutObjectRequest
        {
            BucketName = _bucket,
            Key = key,
            ContentType = contentType,
            InputStream = content,
            AutoCloseStream = false,
        }, ct);
    }

    public void Dispose() => _client.Dispose();
}
