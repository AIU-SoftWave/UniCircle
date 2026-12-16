using System.Text;
using UniCircle.Api.Activities;
using UniCircle.Api.Attachments;
using UniCircle.Api.Rosters;
using UniCircle.Api.Storage;

namespace UniCircle.Api.Tests;

/// <summary>In-memory S3 stand-in: CI and unit tests never call AWS.</summary>
internal sealed class FakeObjectStorage : IObjectStorage
{
    public sealed record UploadCall(string Key, string ContentType, long SizeBytes, TimeSpan ExpiresIn);

    public sealed record DownloadCall(string Key, string? VersionId, TimeSpan ExpiresIn);

    public sealed record PutCall(string Key, string ContentType, byte[] Content);

    private readonly Dictionary<string, StoredObject> _objects = new();
    private readonly Dictionary<string, byte[]> _bodies = new();

    public string? NextPutVersionId { get; set; } = "v1";

    public List<UploadCall> UploadCalls { get; } = [];

    public List<DownloadCall> DownloadCalls { get; } = [];

    public List<PutCall> PutCalls { get; } = [];

    public void SimulateUpload(string key, string contentType, long sizeBytes, string? versionId = "v1") =>
        _objects[key] = new StoredObject(sizeBytes, contentType, versionId);

    public void SimulateMissing(string key) => _objects.Remove(key);

    public Task<PresignedUpload> CreatePresignedUploadAsync(
        string key, string contentType, long sizeBytes, TimeSpan expiresIn, CancellationToken ct)
    {
        UploadCalls.Add(new UploadCall(key, contentType, sizeBytes, expiresIn));
        IReadOnlyDictionary<string, string> fields = new Dictionary<string, string>
        {
            ["key"] = key,
            ["Content-Type"] = contentType,
            ["policy"] = "fake-policy",
            ["x-amz-signature"] = "fake-signature",
        };
        return Task.FromResult(new PresignedUpload($"https://s3.fake.test/{key}", fields));
    }

    public Task<StoredObject?> HeadAsync(string key, CancellationToken ct) =>
        Task.FromResult(_objects.TryGetValue(key, out var value) ? value : null);

    public Task<string> CreatePresignedDownloadAsync(
        string key, string? versionId, TimeSpan expiresIn, CancellationToken ct)
    {
        DownloadCalls.Add(new DownloadCall(key, versionId, expiresIn));
        var url = $"https://s3.fake.test/{key}?versionId={versionId}&sig=fake";
        return Task.FromResult(url);
    }

    public async Task PutAsync(string key, string contentType, Stream content, CancellationToken ct)
    {
        using var buffer = new MemoryStream();
        await content.CopyToAsync(buffer, ct);
        var bytes = buffer.ToArray();
        _bodies[key] = bytes;
        _objects[key] = new StoredObject(bytes.LongLength, contentType, NextPutVersionId);
        PutCalls.Add(new PutCall(key, contentType, bytes));
    }

    public string? GetText(string key) =>
        _bodies.TryGetValue(key, out var bytes) ? Encoding.UTF8.GetString(bytes) : null;
}

/// <summary>In-memory roster store for endpoint tests without PostgreSQL.</summary>
internal sealed class InMemoryRosterStore : IRosterStore
{
    public sealed record RecordedExport(Guid Id, NewRosterExport Export);

    private readonly Dictionary<Guid, ActivityInfo> _activities = new();
    private readonly Dictionary<Guid, List<RosterAttendee>> _registrations = new();

    public List<RecordedExport> Exports { get; } = [];

    public void AddActivity(
        Guid activityId, Guid studentFamilyId, Guid organizerId, string status = ActivityStatuses.Published) =>
        _activities[activityId] = new ActivityInfo(activityId, studentFamilyId, organizerId, status);

    public void AddRegistration(
        Guid activityId, Guid registrationId, string studentEmail, DateTime registeredAtUtc, string status = "registered")
    {
        if (!_registrations.TryGetValue(activityId, out var list))
        {
            list = [];
            _registrations[activityId] = list;
        }
        list.Add(new RosterAttendee(registrationId, studentEmail, registeredAtUtc, status));
    }

    public Task<ActivityInfo?> FindActivityAsync(Guid activityId, CancellationToken ct) =>
        Task.FromResult(_activities.TryGetValue(activityId, out var value) ? value : null);

    public Task<IReadOnlyList<RosterAttendee>> ListRegisteredAttendeesAsync(Guid activityId, CancellationToken ct)
    {
        if (!_registrations.TryGetValue(activityId, out var list))
            return Task.FromResult<IReadOnlyList<RosterAttendee>>([]);

        IReadOnlyList<RosterAttendee> registered = list
            .Where(r => r.Status == "registered")
            .OrderBy(r => r.RegisteredAtUtc)
            .ThenBy(r => r.RegistrationId)
            .ToList();
        return Task.FromResult(registered);
    }

    public Task<Guid> RecordExportAsync(NewRosterExport export, CancellationToken ct)
    {
        var id = Guid.NewGuid();
        Exports.Add(new RecordedExport(id, export));
        return Task.FromResult(id);
    }
}

/// <summary>In-memory attachment metadata store for endpoint tests without PostgreSQL.</summary>
internal sealed class InMemoryAttachmentStore : IAttachmentStore
{
    private readonly Dictionary<Guid, ActivityInfo> _activities = new();
    private readonly Dictionary<Guid, Guid> _registrations = new();
    private readonly Dictionary<Guid, AttachmentRecord> _attachments = new();

    public void AddActivity(
        Guid activityId, Guid studentFamilyId, Guid organizerId, string status = ActivityStatuses.Published) =>
        _activities[activityId] = new ActivityInfo(activityId, studentFamilyId, organizerId, status);

    public void AddRegistration(Guid registrationId, Guid studentId) =>
        _registrations[registrationId] = studentId;

    public AttachmentRecord? Find(Guid attachmentId) =>
        _attachments.TryGetValue(attachmentId, out var value) ? value : null;

    public Task<ActivityInfo?> FindActivityAsync(Guid activityId, CancellationToken ct) =>
        Task.FromResult(_activities.TryGetValue(activityId, out var value) ? value : null);

    public Task<Guid?> FindRegistrationOwnerAsync(Guid registrationId, CancellationToken ct) =>
        Task.FromResult(_registrations.TryGetValue(registrationId, out var value) ? value : (Guid?)null);

    public Task<AttachmentRecord> InsertAsync(NewAttachment attachment, CancellationToken ct)
    {
        var record = new AttachmentRecord(
            Guid.NewGuid(), attachment.UploadedBy, attachment.ActivityId, attachment.RegistrationId,
            attachment.Kind, attachment.S3Key, null, attachment.ContentType, attachment.SizeBytes,
            "pending", attachment.OriginalFilename, DateTime.UtcNow, null);
        _attachments[record.Id] = record;
        return Task.FromResult(record);
    }

    public Task<AttachmentRecord?> FindByIdAsync(Guid attachmentId, CancellationToken ct) =>
        Task.FromResult(Find(attachmentId));

    public Task<bool> ConfirmAsync(
        Guid attachmentId, string s3VersionId, DateTime confirmedAtUtc, CancellationToken ct)
    {
        if (!_attachments.TryGetValue(attachmentId, out var current) || current.Status != "pending")
            return Task.FromResult(false);
        _attachments[attachmentId] = current with
        {
            Status = "confirmed",
            S3VersionId = s3VersionId,
            ConfirmedAtUtc = confirmedAtUtc,
        };
        return Task.FromResult(true);
    }

    public Task<IReadOnlyList<AttachmentRecord>> ListCurrentConfirmedForActivityAsync(
        Guid activityId, CancellationToken ct)
    {
        var current = _attachments.Values
            .Where(a => a.ActivityId == activityId && a.Status == "confirmed"
                        && a.Kind is "poster" or "rulebook")
            .GroupBy(a => a.Kind)
            .Select(g => g.OrderByDescending(a => a.ConfirmedAtUtc).ThenByDescending(a => a.Id).First())
            .OrderBy(a => a.Kind, StringComparer.Ordinal)
            .ToList();
        return Task.FromResult<IReadOnlyList<AttachmentRecord>>(current);
    }

    public Task<AttachmentRecord?> FindLatestConfirmedCvAsync(Guid userId, CancellationToken ct)
    {
        var latest = _attachments.Values
            .Where(a => a.UploadedBy == userId && a.Kind == "cv" && a.Status == "confirmed")
            .OrderByDescending(a => a.ConfirmedAtUtc)
            .ThenByDescending(a => a.Id)
            .FirstOrDefault();
        return Task.FromResult(latest);
    }
}
