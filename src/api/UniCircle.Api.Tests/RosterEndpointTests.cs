using System.Net;
using System.Text.Json;
using System.Text.RegularExpressions;
using UniCircle.Api.Activities;
using UniCircle.Api.Attachments;
using UniCircle.Api.Auth;
using UniCircle.Api.Rosters;
using Xunit;

namespace UniCircle.Api.Tests;

public class RosterEndpointTests : IDisposable
{
    private readonly ApiFactory _factory = new();
    private readonly Guid _organizerId = Guid.NewGuid();
    private readonly Guid _otherOrganizerId = Guid.NewGuid();
    private readonly Guid _studentId = Guid.NewGuid();
    private readonly Guid _adminId = Guid.NewGuid();
    private readonly Guid _familyId = Guid.NewGuid();
    private readonly Guid _activityId = Guid.NewGuid();

    public RosterEndpointTests()
    {
        _factory.RosterStore.AddActivity(_activityId, _familyId, _organizerId);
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

    [Fact]
    public async Task Unauthenticated_export_gets_401_envelope()
    {
        var response = await _factory.ClientAs(null)
            .PostAsync($"/api/activities/{_activityId}/roster-exports", null);

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
        Assert.Equal("UNAUTHENTICATED", await ErrorCodeAsync(response));
    }

    [Fact]
    public async Task Student_cannot_export_roster()
    {
        var client = await _factory.MutatingClientAsAsync(Roles.Student, _studentId);

        var response = await client.PostAsync($"/api/activities/{_activityId}/roster-exports", null);

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        Assert.Equal("FORBIDDEN", await ErrorCodeAsync(response));
        Assert.Empty(_factory.ObjectStorage.PutCalls);
    }

    [Fact]
    public async Task Export_without_csrf_header_is_rejected()
    {
        var client = _factory.ClientAs(Roles.Organizer, _organizerId);

        var response = await client.PostAsync($"/api/activities/{_activityId}/roster-exports", null);

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        Assert.Equal("CSRF_TOKEN_INVALID", await ErrorCodeAsync(response));
    }

    [Fact]
    public async Task Organizer_of_another_family_gets_403_for_published_activity()
    {
        var client = await _factory.MutatingClientAsAsync(Roles.Organizer, _otherOrganizerId);

        var response = await client.PostAsync($"/api/activities/{_activityId}/roster-exports", null);

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        Assert.Equal("NOT_FAMILY_ORGANIZER", await ErrorCodeAsync(response));
        Assert.Empty(_factory.ObjectStorage.PutCalls);
    }

    [Fact]
    public async Task Unknown_activity_returns_404()
    {
        var client = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);

        var response = await client.PostAsync($"/api/activities/{Guid.NewGuid()}/roster-exports", null);

        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(response));
    }

    [Theory]
    [InlineData(ActivityStatuses.Draft)]
    [InlineData(ActivityStatuses.Archived)]
    public async Task Non_owner_organizer_cannot_see_draft_or_archived_activity_and_gets_404(string status)
    {
        var hiddenActivityId = Guid.NewGuid();
        _factory.RosterStore.AddActivity(hiddenActivityId, _familyId, _organizerId, status);
        var other = await _factory.MutatingClientAsAsync(Roles.Organizer, _otherOrganizerId);

        var response = await other.PostAsync($"/api/activities/{hiddenActivityId}/roster-exports", null);

        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(response));
        Assert.Empty(_factory.ObjectStorage.PutCalls);
    }

    [Fact]
    public async Task Owner_organizer_exports_csv_excluding_cancelled_and_escaping_formulas()
    {
        var reg1 = Guid.Parse("10000000-0000-4000-8000-000000000001");
        var reg2 = Guid.Parse("10000000-0000-4000-8000-000000000002");
        var reg3 = Guid.Parse("10000000-0000-4000-8000-000000000003");
        var cancelledReg = Guid.Parse("10000000-0000-4000-8000-000000000004");

        var t1 = new DateTime(2026, 12, 16, 10, 0, 0, DateTimeKind.Utc);
        var t2 = new DateTime(2026, 12, 16, 10, 5, 0, DateTimeKind.Utc);
        var t3 = new DateTime(2026, 12, 16, 10, 10, 0, DateTimeKind.Utc);

        _factory.RosterStore.AddRegistration(_activityId, reg1, "student1@example.test", t1, "registered");
        _factory.RosterStore.AddRegistration(_activityId, reg2, "=cmd,student2\"@example.test", t2, "registered");
        _factory.RosterStore.AddRegistration(_activityId, reg3, "@student3@example.test", t3, "registered");
        _factory.RosterStore.AddRegistration(_activityId, cancelledReg, "cancelled@example.test", t1, "cancelled");

        var client = await _factory.MutatingClientAsAsync(Roles.Organizer, _organizerId);
        var response = await client.PostAsync($"/api/activities/{_activityId}/roster-exports", null);

        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var root = await ReadJsonAsync(response);

        var exportId = Guid.Parse(root.GetProperty("export_id").GetString()!);
        var key = root.GetProperty("object_key").GetString()!;
        Assert.Matches(
            new Regex($"^activities/{_activityId:D}/rosters/[0-9a-f-]{{36}}\\.csv$"),
            key);
        Assert.Equal(3, root.GetProperty("row_count").GetInt32());
        Assert.Equal("v1", root.GetProperty("s3_version_id").GetString());
        Assert.Contains(key, root.GetProperty("download_url").GetString()!, StringComparison.Ordinal);

        // Uploaded to S3 with text/csv
        var putCall = Assert.Single(_factory.ObjectStorage.PutCalls);
        Assert.Equal(key, putCall.Key);
        Assert.Equal(RosterCsvBuilder.ContentType, putCall.ContentType);

        // Presigned download requested with version id and 15-minute expiry
        var downloadCall = Assert.Single(_factory.ObjectStorage.DownloadCalls);
        Assert.Equal(key, downloadCall.Key);
        Assert.Equal("v1", downloadCall.VersionId);
        Assert.Equal(AttachmentRules.DownloadUrlLifetime, downloadCall.ExpiresIn);

        // CSV body check: header + 3 registered rows, formula-neutralised & RFC 4180 escaped, no cancelled row
        var csv = _factory.ObjectStorage.GetText(key);
        var expectedCsv =
            "registration_id,student_email,registered_at,status\n" +
            $"{reg1:D},student1@example.test,2026-12-16T10:00:00.0000000Z,registered\n" +
            $"{reg2:D},\"'=cmd,student2\"\"@example.test\",2026-12-16T10:05:00.0000000Z,registered\n" +
            $"{reg3:D},'@student3@example.test,2026-12-16T10:10:00.0000000Z,registered\n";
        Assert.Equal(expectedCsv, csv);
        Assert.DoesNotContain("cancelled@example.test", csv!, StringComparison.Ordinal);

        // Recorded in attachments store
        var recorded = Assert.Single(_factory.RosterStore.Exports);
        Assert.Equal(exportId, recorded.Id);
        Assert.Equal(_organizerId, recorded.Export.UploadedBy);
        Assert.Equal(_activityId, recorded.Export.ActivityId);
        Assert.Equal(key, recorded.Export.S3Key);
        Assert.Equal("v1", recorded.Export.S3VersionId);
        Assert.Equal(putCall.Content.LongLength, recorded.Export.SizeBytes);
    }

    [Fact]
    public async Task Admin_can_export_any_activity_including_draft_and_handles_null_version_id()
    {
        var draftActivityId = Guid.NewGuid();
        _factory.RosterStore.AddActivity(draftActivityId, _familyId, _organizerId, ActivityStatuses.Draft);
        _factory.ObjectStorage.NextPutVersionId = null;

        var admin = await _factory.MutatingClientAsAsync(Roles.Admin, _adminId);
        var response = await admin.PostAsync($"/api/activities/{draftActivityId}/roster-exports", null);

        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var root = await ReadJsonAsync(response);
        Assert.Equal(0, root.GetProperty("row_count").GetInt32());
        Assert.False(root.TryGetProperty("s3_version_id", out _));

        var downloadCall = Assert.Single(_factory.ObjectStorage.DownloadCalls);
        Assert.Null(downloadCall.VersionId);
        Assert.Equal(AttachmentRules.DownloadUrlLifetime, downloadCall.ExpiresIn);

        var key = root.GetProperty("object_key").GetString()!;
        Assert.Equal("registration_id,student_email,registered_at,status\n", _factory.ObjectStorage.GetText(key));
    }
}
