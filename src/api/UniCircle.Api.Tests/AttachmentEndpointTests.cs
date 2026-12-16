using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.RegularExpressions;
using UniCircle.Api.Activities;
using UniCircle.Api.Auth;
using Xunit;

namespace UniCircle.Api.Tests;

public class AttachmentEndpointTests : IDisposable
{
    private const long FiveMb = 5L * 1024 * 1024;
    private const long TenMb = 10L * 1024 * 1024;

    private readonly ApiFactory _factory = new();
    private readonly Guid _organizerId = Guid.NewGuid();
    private readonly Guid _otherOrganizerId = Guid.NewGuid();
    private readonly Guid _studentId = Guid.NewGuid();
    private readonly Guid _otherStudentId = Guid.NewGuid();
    private readonly Guid _familyId = Guid.NewGuid();
    private readonly Guid _activityId = Guid.NewGuid();
    private readonly Guid _registrationId = Guid.NewGuid();
    private readonly Guid _otherRegistrationId = Guid.NewGuid();

    public AttachmentEndpointTests()
    {
        _factory.AttachmentStore.AddActivity(_activityId, _familyId, _organizerId);
        _factory.AttachmentStore.AddRegistration(_registrationId, _studentId);
        _factory.AttachmentStore.AddRegistration(_otherRegistrationId, _otherStudentId);
    }

    public void Dispose()
    {
        _factory.Dispose();
        GC.SuppressFinalize(this);
    }

    private static async Task<JsonElement> ReadJsonAsync(HttpResponseMessage response)
    {
        using var doc = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        return doc.RootElement.Clone();
    }

    private static async Task<string> ErrorCodeAsync(HttpResponseMessage response)
    {
        var root = await ReadJsonAsync(response);
        return root.GetProperty("error").GetProperty("code").GetString()!;
    }

    private static object PosterUpload(long size = 1024) => new
    {
        kind = "poster",
        content_type = "image/png",
        size_bytes = size,
    };

    private static object RulebookUpload(long size = 2048) => new
    {
        kind = "rulebook",
        content_type = "application/pdf",
        size_bytes = size,
    };

    private static object CvUpload(long size = 2048, Guid? registrationId = null) => new
    {
        content_type = "application/pdf",
        size_bytes = size,
        registration_id = registrationId,
    };

    private static async Task<(Guid Id, string Key)> UploadAsync(
        HttpClient client, string path, object body)
    {
        var response = await client.PostAsJsonAsync(path, body);
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var root = await ReadJsonAsync(response);
        return (
            Guid.Parse(root.GetProperty("attachment_id").GetString()!),
            root.GetProperty("object_key").GetString()!);
    }

    [Theory]
    [InlineData("POST", "/api/activities/00000000-0000-4000-8000-000000000099/attachments/upload-url")]
    [InlineData("POST", "/api/activities/00000000-0000-4000-8000-000000000099/attachments/00000000-0000-4000-8000-000000000098/confirm")]
    [InlineData("GET", "/api/activities/00000000-0000-4000-8000-000000000099/attachments")]
    [InlineData("GET", "/api/activities/00000000-0000-4000-8000-000000000099/attachments/00000000-0000-4000-8000-000000000098/download-url")]
    [InlineData("POST", "/api/users/me/cv/upload-url")]
    [InlineData("POST", "/api/users/me/cv/00000000-0000-4000-8000-000000000098/confirm")]
    [InlineData("GET", "/api/users/me/cv/download-url")]
    public async Task Unauthenticated_attachment_requests_get_401_envelope(string method, string path)
    {
        var response = await _factory.ClientAs(null)
            .SendAsync(new HttpRequestMessage(new HttpMethod(method), path));

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
        Assert.Equal("UNAUTHENTICATED", await ErrorCodeAsync(response));
    }

    [Fact]
    public async Task Student_cannot_upload_or_confirm_activity_attachments()
    {
        var client = await _factory.MutatingClientAsAsync(Roles.Student, _studentId);

        var upload = await client.PostAsJsonAsync(
            $"/api/activities/{_activityId}/attachments/upload-url", PosterUpload());
        Assert.Equal(HttpStatusCode.Forbidden, upload.StatusCode);
        Assert.Equal("FORBIDDEN", await ErrorCodeAsync(upload));

        var confirm = await client.PostAsync(
            $"/api/activities/{_activityId}/attachments/{Guid.NewGuid()}/confirm", null);
        Assert.Equal(HttpStatusCode.Forbidden, confirm.StatusCode);
    }

    [Fact]
    public async Task Organizer_cannot_upload_or_confirm_a_cv()
    {
        var client = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);

        var upload = await client.PostAsJsonAsync("/api/users/me/cv/upload-url", CvUpload());
        Assert.Equal(HttpStatusCode.Forbidden, upload.StatusCode);

        var confirm = await client.PostAsync($"/api/users/me/cv/{Guid.NewGuid()}/confirm", null);
        Assert.Equal(HttpStatusCode.Forbidden, confirm.StatusCode);
    }

    [Fact]
    public async Task Mutation_without_csrf_header_is_rejected()
    {
        var client = _factory.ClientAs(Roles.Organizer, _organizerId);

        var response = await client.PostAsJsonAsync(
            $"/api/activities/{_activityId}/attachments/upload-url", PosterUpload());

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        Assert.Equal("CSRF_TOKEN_INVALID", await ErrorCodeAsync(response));
    }

    [Fact]
    public async Task Non_owner_organizer_cannot_upload_or_confirm_activity_attachments()
    {
        var owner = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);
        var (attachmentId, key) = await UploadAsync(
            owner, $"/api/activities/{_activityId}/attachments/upload-url", PosterUpload());
        _factory.ObjectStorage.SimulateUpload(key, "image/png", 1024, "v1");

        var other = await _factory.MutatingClientAsAsync(Roles.Organizer, _otherOrganizerId);

        var upload = await other.PostAsJsonAsync(
            $"/api/activities/{_activityId}/attachments/upload-url", PosterUpload());
        Assert.Equal(HttpStatusCode.Forbidden, upload.StatusCode);
        Assert.Equal("NOT_FAMILY_ORGANIZER", await ErrorCodeAsync(upload));

        var confirm = await other.PostAsync(
            $"/api/activities/{_activityId}/attachments/{attachmentId}/confirm", null);
        Assert.Equal(HttpStatusCode.Forbidden, confirm.StatusCode);
        Assert.Equal("NOT_FAMILY_ORGANIZER", await ErrorCodeAsync(confirm));
    }

    [Fact]
    public async Task Admin_can_manage_activity_attachments()
    {
        var admin = await _factory.MutatingClientAsAsync(Roles.Admin, Guid.NewGuid());

        var (_, key) = await UploadAsync(
            admin, $"/api/activities/{_activityId}/attachments/upload-url", PosterUpload());
        Assert.Equal($"activities/{_activityId:D}/posters/poster", key);
        Assert.Single(_factory.ObjectStorage.UploadCalls);
    }

    [Fact]
    public async Task Unknown_activity_or_attachment_returns_404()
    {
        var organizer = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);
        var missingActivity = Guid.NewGuid();

        var upload = await organizer.PostAsJsonAsync(
            $"/api/activities/{missingActivity}/attachments/upload-url", PosterUpload());
        Assert.Equal(HttpStatusCode.NotFound, upload.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(upload));

        var list = await organizer.GetAsync($"/api/activities/{missingActivity}/attachments");
        Assert.Equal(HttpStatusCode.NotFound, list.StatusCode);

        var confirm = await organizer.PostAsync(
            $"/api/activities/{missingActivity}/attachments/{Guid.NewGuid()}/confirm", null);
        Assert.Equal(HttpStatusCode.NotFound, confirm.StatusCode);

        var download = await organizer.GetAsync(
            $"/api/activities/{_activityId}/attachments/{Guid.NewGuid()}/download-url");
        Assert.Equal(HttpStatusCode.NotFound, download.StatusCode);
    }

    [Theory]
    [InlineData("poster", "application/pdf")]
    [InlineData("poster", "image/gif")]
    [InlineData("rulebook", "image/png")]
    [InlineData("rulebook", "text/plain")]
    public async Task Disallowed_content_type_returns_415(string kind, string contentType)
    {
        var organizer = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);

        var response = await organizer.PostAsJsonAsync(
            $"/api/activities/{_activityId}/attachments/upload-url",
            new { kind, content_type = contentType, size_bytes = 1024 });

        Assert.Equal(HttpStatusCode.UnsupportedMediaType, response.StatusCode);
        Assert.Equal("UNSUPPORTED_MEDIA_TYPE", await ErrorCodeAsync(response));
        Assert.Empty(_factory.ObjectStorage.UploadCalls);
    }

    [Fact]
    public async Task Cv_disallowed_content_type_returns_415()
    {
        var student = await _factory.MutatingClientAsAsync(Roles.Student, _studentId);

        var response = await student.PostAsJsonAsync("/api/users/me/cv/upload-url",
            new { content_type = "image/jpeg", size_bytes = 1024 });

        Assert.Equal(HttpStatusCode.UnsupportedMediaType, response.StatusCode);
        Assert.Equal("UNSUPPORTED_MEDIA_TYPE", await ErrorCodeAsync(response));
    }

    [Fact]
    public async Task Oversized_uploads_return_413()
    {
        var organizer = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);

        var poster = await organizer.PostAsJsonAsync(
            $"/api/activities/{_activityId}/attachments/upload-url", PosterUpload(FiveMb + 1));
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, poster.StatusCode);
        Assert.Equal("FILE_TOO_LARGE", await ErrorCodeAsync(poster));

        var rulebook = await organizer.PostAsJsonAsync(
            $"/api/activities/{_activityId}/attachments/upload-url", RulebookUpload(TenMb + 1));
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, rulebook.StatusCode);

        var student = await _factory.MutatingClientAsAsync(Roles.Student, _studentId);
        var cv = await student.PostAsJsonAsync("/api/users/me/cv/upload-url", CvUpload(TenMb + 1));
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, cv.StatusCode);

        // Exactly at the limit is accepted.
        var okPoster = await organizer.PostAsJsonAsync(
            $"/api/activities/{_activityId}/attachments/upload-url", PosterUpload(FiveMb));
        Assert.Equal(HttpStatusCode.Created, okPoster.StatusCode);
    }

    [Theory]
    [InlineData("{}")]
    [InlineData("""{"kind":"banner","content_type":"image/png","size_bytes":10}""")]
    [InlineData("""{"kind":"poster","content_type":"image/png","size_bytes":0}""")]
    [InlineData("""{"kind":"poster","content_type":"","size_bytes":10}""")]
    public async Task Invalid_activity_upload_payload_returns_400(string body)
    {
        var organizer = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);
        using var content = new StringContent(body, System.Text.Encoding.UTF8, "application/json");

        var response = await organizer.PostAsync(
            $"/api/activities/{_activityId}/attachments/upload-url", content);

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("VALIDATION_ERROR", await ErrorCodeAsync(response));
    }

    [Fact]
    public async Task Activity_upload_confirm_list_and_download_flow_hides_pending_attachments()
    {
        var organizer = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);
        var basePath = $"/api/activities/{_activityId}/attachments";

        var upload = await organizer.PostAsJsonAsync($"{basePath}/upload-url", PosterUpload(1024));
        Assert.Equal(HttpStatusCode.Created, upload.StatusCode);
        var uploadRoot = await ReadJsonAsync(upload);
        var attachmentId = Guid.Parse(uploadRoot.GetProperty("attachment_id").GetString()!);
        var key = uploadRoot.GetProperty("object_key").GetString()!;
        Assert.Equal($"activities/{_activityId:D}/posters/poster", key);
        Assert.Equal($"https://s3.fake.test/{key}", uploadRoot.GetProperty("upload_url").GetString());
        Assert.Equal(key, uploadRoot.GetProperty("fields").GetProperty("key").GetString());
        Assert.Equal("image/png", uploadRoot.GetProperty("fields").GetProperty("Content-Type").GetString());
        var expiresAt = uploadRoot.GetProperty("expires_at").GetDateTimeOffset();
        Assert.InRange(expiresAt, DateTimeOffset.UtcNow.AddMinutes(4), DateTimeOffset.UtcNow.AddMinutes(6));
        Assert.Equal(TimeSpan.FromMinutes(5), _factory.ObjectStorage.UploadCalls[^1].ExpiresIn);

        // Pending upload is hidden from list and download.
        var listBefore = await organizer.GetAsync(basePath);
        Assert.Equal(HttpStatusCode.OK, listBefore.StatusCode);
        var beforeRoot = await ReadJsonAsync(listBefore);
        Assert.Empty(beforeRoot.GetProperty("items").EnumerateArray());

        var pendingDownload = await organizer.GetAsync($"{basePath}/{attachmentId}/download-url");
        Assert.Equal(HttpStatusCode.NotFound, pendingDownload.StatusCode);

        _factory.ObjectStorage.SimulateUpload(key, "image/png", 1024, "v1");
        var confirm = await organizer.PostAsync($"{basePath}/{attachmentId}/confirm", null);
        Assert.Equal(HttpStatusCode.OK, confirm.StatusCode);
        var confirmRoot = await ReadJsonAsync(confirm);
        Assert.Equal("confirmed", confirmRoot.GetProperty("status").GetString());
        Assert.Equal("poster", confirmRoot.GetProperty("kind").GetString());
        Assert.Equal("v1", confirmRoot.GetProperty("s3_version_id").GetString());
        Assert.Equal(1024, confirmRoot.GetProperty("size_bytes").GetInt64());

        var listAfter = await organizer.GetAsync(basePath);
        var afterRoot = await ReadJsonAsync(listAfter);
        var items = afterRoot.GetProperty("items").EnumerateArray().ToList();
        var poster = Assert.Single(items);
        Assert.Equal(attachmentId, Guid.Parse(poster.GetProperty("attachment_id").GetString()!));
        Assert.Equal("poster", poster.GetProperty("kind").GetString());
        Assert.Equal("v1", poster.GetProperty("s3_version_id").GetString());

        var download = await organizer.GetAsync($"{basePath}/{attachmentId}/download-url");
        Assert.Equal(HttpStatusCode.OK, download.StatusCode);
        var downloadRoot = await ReadJsonAsync(download);
        Assert.Equal("v1", downloadRoot.GetProperty("s3_version_id").GetString());
        Assert.Contains("versionId=v1", downloadRoot.GetProperty("download_url").GetString());
        var downloadExpiry = downloadRoot.GetProperty("expires_at").GetDateTimeOffset();
        Assert.InRange(downloadExpiry, DateTimeOffset.UtcNow.AddMinutes(14), DateTimeOffset.UtcNow.AddMinutes(16));
        var downloadCall = _factory.ObjectStorage.DownloadCalls[^1];
        Assert.Equal(key, downloadCall.Key);
        Assert.Equal("v1", downloadCall.VersionId);
        Assert.Equal(TimeSpan.FromMinutes(15), downloadCall.ExpiresIn);

        // Any signed-in user can download a confirmed activity attachment.
        var student = _factory.ClientAs(Roles.Student, _studentId);
        var studentDownload = await student.GetAsync($"{basePath}/{attachmentId}/download-url");
        Assert.Equal(HttpStatusCode.OK, studentDownload.StatusCode);

        var confirmAgain = await organizer.PostAsync($"{basePath}/{attachmentId}/confirm", null);
        Assert.Equal(HttpStatusCode.Conflict, confirmAgain.StatusCode);
        Assert.Equal("ALREADY_CONFIRMED", await ErrorCodeAsync(confirmAgain));
    }

    [Fact]
    public async Task Reuploading_rulebook_uses_stable_key_and_records_new_s3_version()
    {
        var organizer = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);
        var basePath = $"/api/activities/{_activityId}/attachments";

        var (firstId, firstKey) = await UploadAsync(organizer, $"{basePath}/upload-url", RulebookUpload(2048));
        _factory.ObjectStorage.SimulateUpload(firstKey, "application/pdf", 2048, "v1");
        var firstConfirm = await organizer.PostAsync($"{basePath}/{firstId}/confirm", null);
        Assert.Equal(HttpStatusCode.OK, firstConfirm.StatusCode);

        var (secondId, secondKey) = await UploadAsync(organizer, $"{basePath}/upload-url", RulebookUpload(4096));
        Assert.Equal($"activities/{_activityId:D}/rulebooks/rulebook.pdf", secondKey);
        Assert.Equal(firstKey, secondKey);
        _factory.ObjectStorage.SimulateUpload(secondKey, "application/pdf", 4096, "v2");
        var secondConfirm = await organizer.PostAsync($"{basePath}/{secondId}/confirm", null);
        Assert.Equal(HttpStatusCode.OK, secondConfirm.StatusCode);
        var confirmRoot = await ReadJsonAsync(secondConfirm);
        Assert.Equal("v2", confirmRoot.GetProperty("s3_version_id").GetString());
        Assert.Equal("v2", _factory.AttachmentStore.Find(secondId)!.S3VersionId);
        Assert.Equal("v1", _factory.AttachmentStore.Find(firstId)!.S3VersionId);

        var listRoot = await ReadJsonAsync(await organizer.GetAsync(basePath));
        var item = Assert.Single(listRoot.GetProperty("items").EnumerateArray());
        Assert.Equal(secondId, Guid.Parse(item.GetProperty("attachment_id").GetString()!));
        Assert.Equal("v2", item.GetProperty("s3_version_id").GetString());

        var download = await organizer.GetAsync($"{basePath}/{secondId}/download-url");
        Assert.Equal(HttpStatusCode.OK, download.StatusCode);
        Assert.Equal("v2", _factory.ObjectStorage.DownloadCalls[^1].VersionId);
    }

    [Fact]
    public async Task Activity_list_contains_current_poster_and_rulebook_only()
    {
        var organizer = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);
        var basePath = $"/api/activities/{_activityId}/attachments";

        var (posterId, posterKey) = await UploadAsync(organizer, $"{basePath}/upload-url", PosterUpload());
        _factory.ObjectStorage.SimulateUpload(posterKey, "image/png", 1024, "pv1");
        Assert.Equal(HttpStatusCode.OK, (await organizer.PostAsync($"{basePath}/{posterId}/confirm", null)).StatusCode);

        var (rulebookId, rulebookKey) = await UploadAsync(organizer, $"{basePath}/upload-url", RulebookUpload());
        _factory.ObjectStorage.SimulateUpload(rulebookKey, "application/pdf", 2048, "rv1");
        Assert.Equal(HttpStatusCode.OK, (await organizer.PostAsync($"{basePath}/{rulebookId}/confirm", null)).StatusCode);

        var student = _factory.ClientAs(Roles.Student, _studentId);
        var listRoot = await ReadJsonAsync(await student.GetAsync(basePath));
        var items = listRoot.GetProperty("items").EnumerateArray().Select(i => i.GetProperty("kind").GetString()).ToList();
        Assert.Equal(["poster", "rulebook"], items);
    }

    [Theory]
    [InlineData(ActivityStatuses.Draft)]
    [InlineData(ActivityStatuses.Archived)]
    public async Task Unpublished_activity_attachments_are_hidden_from_students_and_other_organizers(string status)
    {
        var hiddenActivityId = Guid.NewGuid();
        _factory.AttachmentStore.AddActivity(hiddenActivityId, _familyId, _organizerId, status);
        var basePath = $"/api/activities/{hiddenActivityId}/attachments";

        var owner = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);
        var (attachmentId, key) = await UploadAsync(owner, $"{basePath}/upload-url", PosterUpload());
        _factory.ObjectStorage.SimulateUpload(key, "image/png", 1024, "v1");
        Assert.Equal(HttpStatusCode.OK, (await owner.PostAsync($"{basePath}/{attachmentId}/confirm", null)).StatusCode);

        // Students cannot list or download attachments of draft/archived activities (404, never leaks existence).
        var student = _factory.ClientAs(Roles.Student, _studentId);
        var studentList = await student.GetAsync(basePath);
        Assert.Equal(HttpStatusCode.NotFound, studentList.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(studentList));

        var studentDownload = await student.GetAsync($"{basePath}/{attachmentId}/download-url");
        Assert.Equal(HttpStatusCode.NotFound, studentDownload.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(studentDownload));

        // Non-owning organizers also cannot read draft/archived activities in other families.
        var otherOrganizer = _factory.ClientAs(Roles.Organizer, _otherOrganizerId);
        var otherList = await otherOrganizer.GetAsync(basePath);
        Assert.Equal(HttpStatusCode.NotFound, otherList.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(otherList));

        var otherDownload = await otherOrganizer.GetAsync($"{basePath}/{attachmentId}/download-url");
        Assert.Equal(HttpStatusCode.NotFound, otherDownload.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(otherDownload));

        Assert.Empty(_factory.ObjectStorage.DownloadCalls);

        // Owning organizer can list and download attachments of their own draft/archived activity.
        var ownerList = await owner.GetAsync(basePath);
        Assert.Equal(HttpStatusCode.OK, ownerList.StatusCode);
        var ownerItems = (await ReadJsonAsync(ownerList)).GetProperty("items").EnumerateArray().ToList();
        Assert.Single(ownerItems);

        var ownerDownload = await owner.GetAsync($"{basePath}/{attachmentId}/download-url");
        Assert.Equal(HttpStatusCode.OK, ownerDownload.StatusCode);

        // Admin can list and download attachments of draft/archived activities.
        var admin = _factory.ClientAs(Roles.Admin, Guid.NewGuid());
        var adminList = await admin.GetAsync(basePath);
        Assert.Equal(HttpStatusCode.OK, adminList.StatusCode);
        var adminItems = (await ReadJsonAsync(adminList)).GetProperty("items").EnumerateArray().ToList();
        Assert.Single(adminItems);

        var adminDownload = await admin.GetAsync($"{basePath}/{attachmentId}/download-url");
        Assert.Equal(HttpStatusCode.OK, adminDownload.StatusCode);
    }

    [Fact]
    public async Task Confirm_rejects_mismatched_type_and_size()
    {
        var organizer = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);
        var basePath = $"/api/activities/{_activityId}/attachments";

        // Wrong Content-Type reported by HeadObject.
        var (typeId, typeKey) = await UploadAsync(organizer, $"{basePath}/upload-url", PosterUpload(1024));
        _factory.ObjectStorage.SimulateUpload(typeKey, "application/pdf", 1024, "v1");
        var typeResponse = await organizer.PostAsync($"{basePath}/{typeId}/confirm", null);
        Assert.Equal(HttpStatusCode.UnsupportedMediaType, typeResponse.StatusCode);
        Assert.Equal("UNSUPPORTED_MEDIA_TYPE", await ErrorCodeAsync(typeResponse));
        Assert.Equal("pending", _factory.AttachmentStore.Find(typeId)!.Status);

        // Size smaller than declared.
        var (smallId, smallKey) = await UploadAsync(organizer, $"{basePath}/upload-url", PosterUpload(1024));
        _factory.ObjectStorage.SimulateUpload(smallKey, "image/png", 999, "v1");
        var smallResponse = await organizer.PostAsync($"{basePath}/{smallId}/confirm", null);
        Assert.Equal(HttpStatusCode.Conflict, smallResponse.StatusCode);
        Assert.Equal("SIZE_MISMATCH", await ErrorCodeAsync(smallResponse));

        // Size larger than the kind's limit.
        var (bigId, bigKey) = await UploadAsync(organizer, $"{basePath}/upload-url", PosterUpload(1024));
        _factory.ObjectStorage.SimulateUpload(bigKey, "image/png", FiveMb + 1, "v1");
        var bigResponse = await organizer.PostAsync($"{basePath}/{bigId}/confirm", null);
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, bigResponse.StatusCode);
        Assert.Equal("FILE_TOO_LARGE", await ErrorCodeAsync(bigResponse));

        // Missing object.
        var (missingId, missingKey) = await UploadAsync(organizer, $"{basePath}/upload-url", PosterUpload(1024));
        _factory.ObjectStorage.SimulateMissing(missingKey);
        var missingResponse = await organizer.PostAsync($"{basePath}/{missingId}/confirm", null);
        Assert.Equal(HttpStatusCode.Conflict, missingResponse.StatusCode);
        Assert.Equal("UPLOAD_NOT_FOUND", await ErrorCodeAsync(missingResponse));

        // Missing VersionId (bucket versioning must return one).
        var (noVersionId, noVersionKey) = await UploadAsync(organizer, $"{basePath}/upload-url", PosterUpload(1024));
        _factory.ObjectStorage.SimulateUpload(noVersionKey, "image/png", 1024, null);
        var noVersionResponse = await organizer.PostAsync($"{basePath}/{noVersionId}/confirm", null);
        Assert.Equal(HttpStatusCode.Conflict, noVersionResponse.StatusCode);
        Assert.Equal("VERSION_ID_MISSING", await ErrorCodeAsync(noVersionResponse));
    }

    [Fact]
    public async Task Cv_upload_confirm_and_download_flow()
    {
        var student = await _factory.MutatingClientAsAsync(Roles.Student, _studentId);

        var upload = await student.PostAsJsonAsync(
            "/api/users/me/cv/upload-url", CvUpload(4096, _registrationId));
        Assert.Equal(HttpStatusCode.Created, upload.StatusCode);
        var uploadRoot = await ReadJsonAsync(upload);
        var attachmentId = Guid.Parse(uploadRoot.GetProperty("attachment_id").GetString()!);
        var key = uploadRoot.GetProperty("object_key").GetString()!;
        Assert.Matches(new Regex($"^users/{_studentId:D}/cvs/[0-9a-f-]{{36}}\\.pdf$"), key);
        Assert.Equal("application/pdf", uploadRoot.GetProperty("fields").GetProperty("Content-Type").GetString());
        Assert.Equal(_registrationId, _factory.AttachmentStore.Find(attachmentId)!.RegistrationId);

        // Pending CV is hidden until confirmed.
        var before = await student.GetAsync("/api/users/me/cv/download-url");
        Assert.Equal(HttpStatusCode.NotFound, before.StatusCode);

        _factory.ObjectStorage.SimulateUpload(key, "application/pdf", 4096, "cv-v1");
        var confirm = await student.PostAsync($"/api/users/me/cv/{attachmentId}/confirm", null);
        Assert.Equal(HttpStatusCode.OK, confirm.StatusCode);
        var confirmRoot = await ReadJsonAsync(confirm);
        Assert.Equal("cv", confirmRoot.GetProperty("kind").GetString());
        Assert.Equal("cv-v1", confirmRoot.GetProperty("s3_version_id").GetString());

        var download = await student.GetAsync("/api/users/me/cv/download-url");
        Assert.Equal(HttpStatusCode.OK, download.StatusCode);
        var downloadRoot = await ReadJsonAsync(download);
        Assert.Equal(attachmentId, Guid.Parse(downloadRoot.GetProperty("attachment_id").GetString()!));
        Assert.Equal("cv-v1", downloadRoot.GetProperty("s3_version_id").GetString());
        Assert.Contains("versionId=cv-v1", downloadRoot.GetProperty("download_url").GetString());
        var call = _factory.ObjectStorage.DownloadCalls[^1];
        Assert.Equal(key, call.Key);
        Assert.Equal("cv-v1", call.VersionId);
        Assert.Equal(TimeSpan.FromMinutes(15), call.ExpiresIn);
    }

    [Fact]
    public async Task Cv_upload_only_accepts_the_callers_own_registration()
    {
        var student = await _factory.MutatingClientAsAsync(Roles.Student, _studentId);

        var foreign = await student.PostAsJsonAsync(
            "/api/users/me/cv/upload-url", CvUpload(1024, _otherRegistrationId));
        Assert.Equal(HttpStatusCode.Forbidden, foreign.StatusCode);
        Assert.Equal("REGISTRATION_NOT_OWNED", await ErrorCodeAsync(foreign));

        var unknown = await student.PostAsJsonAsync(
            "/api/users/me/cv/upload-url", CvUpload(1024, Guid.NewGuid()));
        Assert.Equal(HttpStatusCode.BadRequest, unknown.StatusCode);
        Assert.Equal("VALIDATION_ERROR", await ErrorCodeAsync(unknown));
    }

    [Fact]
    public async Task Cv_cross_user_access_is_denied()
    {
        var owner = await _factory.MutatingClientAsAsync(Roles.Student, _studentId);
        var (attachmentId, key) = await UploadAsync(owner, "/api/users/me/cv/upload-url", CvUpload());
        _factory.ObjectStorage.SimulateUpload(key, "application/pdf", 2048, "cv-v1");
        Assert.Equal(HttpStatusCode.OK,
            (await owner.PostAsync($"/api/users/me/cv/{attachmentId}/confirm", null)).StatusCode);

        var other = await _factory.MutatingClientAsAsync(Roles.Student, _otherStudentId);
        var confirm = await other.PostAsync($"/api/users/me/cv/{attachmentId}/confirm", null);
        Assert.Equal(HttpStatusCode.NotFound, confirm.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(confirm));

        var download = await other.GetAsync("/api/users/me/cv/download-url");
        Assert.Equal(HttpStatusCode.NotFound, download.StatusCode);

        // The owner can still download their own CV.
        var ownerDownload = await owner.GetAsync("/api/users/me/cv/download-url");
        Assert.Equal(HttpStatusCode.OK, ownerDownload.StatusCode);
    }

    [Fact]
    public async Task Cv_confirm_rejects_mismatched_type_and_size_and_missing_upload()
    {
        var student = await _factory.MutatingClientAsAsync(Roles.Student, _studentId);

        var (typeId, typeKey) = await UploadAsync(student, "/api/users/me/cv/upload-url", CvUpload(2048));
        _factory.ObjectStorage.SimulateUpload(typeKey, "image/png", 2048, "v1");
        var typeResponse = await student.PostAsync($"/api/users/me/cv/{typeId}/confirm", null);
        Assert.Equal(HttpStatusCode.UnsupportedMediaType, typeResponse.StatusCode);

        var (sizeId, sizeKey) = await UploadAsync(student, "/api/users/me/cv/upload-url", CvUpload(2048));
        _factory.ObjectStorage.SimulateUpload(sizeKey, "application/pdf", 1000, "v1");
        var sizeResponse = await student.PostAsync($"/api/users/me/cv/{sizeId}/confirm", null);
        Assert.Equal(HttpStatusCode.Conflict, sizeResponse.StatusCode);
        Assert.Equal("SIZE_MISMATCH", await ErrorCodeAsync(sizeResponse));

        var (missingId, _) = await UploadAsync(student, "/api/users/me/cv/upload-url", CvUpload(2048));
        var missingResponse = await student.PostAsync($"/api/users/me/cv/{missingId}/confirm", null);
        Assert.Equal(HttpStatusCode.Conflict, missingResponse.StatusCode);
        Assert.Equal("UPLOAD_NOT_FOUND", await ErrorCodeAsync(missingResponse));

        var missingAttachment = await student.PostAsync(
            $"/api/users/me/cv/{Guid.NewGuid()}/confirm", null);
        Assert.Equal(HttpStatusCode.NotFound, missingAttachment.StatusCode);
    }
}
