using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using UniCircle.Api.Activities;
using UniCircle.Api.Auth;
using Xunit;

namespace UniCircle.Api.Tests;

/// <summary>
/// End-to-end HTTP tests for Issue #48 (student families, activity filters, ownership,
/// partial update/archive, and seat capacity rules) running the real ASP.NET Core pipeline
/// against an in-memory <see cref="IActivityStore"/>.
/// </summary>
public sealed class ActivityEndpointTests : IDisposable
{
    private static readonly Guid Organizer1Id = Guid.Parse("00000000-0000-4000-8000-000000000001");
    private static readonly Guid AdminId = Guid.Parse("00000000-0000-4000-8000-000000000002");
    private static readonly Guid StudentId = Guid.Parse("00000000-0000-4000-8000-000000000003");
    private static readonly Guid Organizer2Id = Guid.Parse("00000000-0000-4000-8000-000000000004");

    private static readonly Guid Family1Id = Guid.Parse("00000000-0000-4000-8000-0000000000f1");
    private static readonly Guid Family2Id = Guid.Parse("00000000-0000-4000-8000-0000000000f6");

    private static readonly Guid Activity1Id = Guid.Parse("00000000-0000-4000-8000-0000000000a1");
    private static readonly Guid Activity2Id = Guid.Parse("00000000-0000-4000-8000-0000000000a2");
    private static readonly Guid ArchivedActivityId = Guid.Parse("00000000-0000-4000-8000-0000000000a3");

    private readonly InMemoryActivityStore _store;
    private readonly ActivityApiFactory _factory;

    public ActivityEndpointTests()
    {
        _store = new InMemoryActivityStore(
            families:
            [
                new StudentFamilyResponse(Family1Id, Organizer1Id, "Synthetic Sports Family", "sports"),
                new StudentFamilyResponse(Family2Id, Organizer2Id, "Synthetic Robotics Club", "technical_club"),
            ],
            activities:
            [
                new StoredActivity(
                    Activity1Id, Family1Id, Organizer1Id, "December Kickoff",
                    new DateTime(2026, 12, 20, 9, 0, 0, DateTimeKind.Utc),
                    new DateTime(2026, 12, 20, 12, 0, 0, DateTimeKind.Utc),
                    "Hall A", SeatCapacity: 10, RegisteredCount: 4, ActivityStatuses.Published),
                new StoredActivity(
                    Activity2Id, Family2Id, Organizer2Id, "January Robotics Jam",
                    new DateTime(2027, 1, 15, 10, 0, 0, DateTimeKind.Utc),
                    new DateTime(2027, 1, 15, 16, 0, 0, DateTimeKind.Utc),
                    "Lab 2", SeatCapacity: 25, RegisteredCount: 0, ActivityStatuses.Published),
                new StoredActivity(
                    ArchivedActivityId, Family1Id, Organizer1Id, "Past Archived Meetup",
                    new DateTime(2026, 11, 10, 9, 0, 0, DateTimeKind.Utc),
                    new DateTime(2026, 11, 10, 11, 0, 0, DateTimeKind.Utc),
                    "Hall C", SeatCapacity: 20, RegisteredCount: 0, ActivityStatuses.Archived),
            ]);
        _factory = new ActivityApiFactory(_store);
    }

    public void Dispose() => _factory.Dispose();

    private async Task<HttpClient> ClientWithCsrfAsync(string role, Guid userId)
    {
        var client = _factory.ClientAs(role, userId);
        var csrfResponse = await client.GetAsync("/api/auth/csrf");
        csrfResponse.EnsureSuccessStatusCode();
        using var doc = JsonDocument.Parse(await csrfResponse.Content.ReadAsStringAsync());
        var token = doc.RootElement.GetProperty("csrf_token").GetString()!;
        client.DefaultRequestHeaders.Add(AuthSetup.CsrfHeaderName, token);
        return client;
    }

    private static async Task<JsonDocument> ReadJsonAsync(HttpResponseMessage response) =>
        JsonDocument.Parse(await response.Content.ReadAsStringAsync());

    private static async Task<string> ErrorCodeAsync(HttpResponseMessage response)
    {
        using var json = await ReadJsonAsync(response);
        return json.RootElement.GetProperty("error").GetProperty("code").GetString()!;
    }

    [Fact]
    public async Task List_families_returns_paginated_results_for_any_authenticated_user()
    {
        var client = _factory.ClientAs(Roles.Student, StudentId);
        var response = await client.GetAsync("/api/student-families?limit=1&offset=1");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        using var json = await ReadJsonAsync(response);
        Assert.Equal(1, json.RootElement.GetProperty("limit").GetInt32());
        Assert.Equal(1, json.RootElement.GetProperty("offset").GetInt32());
        Assert.Equal(2, json.RootElement.GetProperty("total").GetInt64());
        var item = Assert.Single(json.RootElement.GetProperty("items").EnumerateArray());
        Assert.Equal("Synthetic Sports Family", item.GetProperty("name").GetString());
        Assert.Equal(Organizer1Id, item.GetProperty("organizer_id").GetGuid());
    }

    [Fact]
    public async Task List_families_rejects_invalid_paging()
    {
        var client = _factory.ClientAs(Roles.Student, StudentId);
        var response = await client.GetAsync("/api/student-families?limit=101");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("VALIDATION_ERROR", await ErrorCodeAsync(response));
    }

    [Fact]
    public async Task List_activities_shows_only_published_to_students_and_supports_filters()
    {
        var student = _factory.ClientAs(Roles.Student, StudentId);

        // Without filters, student sees only the 2 published activities (not the archived one).
        var all = await student.GetAsync("/api/activities");
        Assert.Equal(HttpStatusCode.OK, all.StatusCode);
        using (var json = await ReadJsonAsync(all))
        {
            Assert.Equal(2, json.RootElement.GetProperty("total").GetInt64());
            var ids = json.RootElement.GetProperty("items").EnumerateArray()
                .Select(e => e.GetProperty("id").GetGuid()).ToList();
            Assert.Equal([Activity1Id, Activity2Id], ids);
        }

        // Filter by family_id
        var byFamily = await student.GetAsync($"/api/activities?family_id={Family1Id}");
        Assert.Equal(HttpStatusCode.OK, byFamily.StatusCode);
        using (var json = await ReadJsonAsync(byFamily))
        {
            Assert.Equal(1, json.RootElement.GetProperty("total").GetInt64());
            var item = Assert.Single(json.RootElement.GetProperty("items").EnumerateArray());
            Assert.Equal(Activity1Id, item.GetProperty("id").GetGuid());
        }

        // Filter by starts_at range (from / to)
        var byRange = await student.GetAsync(
            "/api/activities?from=2027-01-01T00:00:00Z&to=2027-01-31T23:59:59Z");
        Assert.Equal(HttpStatusCode.OK, byRange.StatusCode);
        using (var json = await ReadJsonAsync(byRange))
        {
            Assert.Equal(1, json.RootElement.GetProperty("total").GetInt64());
            var item = Assert.Single(json.RootElement.GetProperty("items").EnumerateArray());
            Assert.Equal(Activity2Id, item.GetProperty("id").GetGuid());
        }
    }

    [Fact]
    public async Task List_activities_shows_own_archived_to_organizer_and_all_to_admin()
    {
        var org1 = _factory.ClientAs(Roles.Organizer, Organizer1Id);
        var org1Resp = await org1.GetAsync("/api/activities");
        Assert.Equal(HttpStatusCode.OK, org1Resp.StatusCode);
        using (var json = await ReadJsonAsync(org1Resp))
            Assert.Equal(3, json.RootElement.GetProperty("total").GetInt64());

        // Organizer2 does not own Family1, so Organizer2 does not see Family1's archived activity.
        var org2 = _factory.ClientAs(Roles.Organizer, Organizer2Id);
        var org2Resp = await org2.GetAsync("/api/activities");
        Assert.Equal(HttpStatusCode.OK, org2Resp.StatusCode);
        using (var json = await ReadJsonAsync(org2Resp))
            Assert.Equal(2, json.RootElement.GetProperty("total").GetInt64());

        var admin = _factory.ClientAs(Roles.Admin, AdminId);
        var adminResp = await admin.GetAsync("/api/activities");
        Assert.Equal(HttpStatusCode.OK, adminResp.StatusCode);
        using (var json = await ReadJsonAsync(adminResp))
            Assert.Equal(3, json.RootElement.GetProperty("total").GetInt64());
    }

    [Theory]
    [InlineData("/api/activities?from=2027-02-01T00:00:00Z&to=2027-01-01T00:00:00Z")]
    [InlineData("/api/activities?limit=0")]
    [InlineData("/api/activities?limit=101")]
    [InlineData("/api/activities?offset=-1")]
    [InlineData("/api/activities?family_id=not-a-guid")]
    [InlineData("/api/activities?from=not-a-date")]
    public async Task List_activities_returns_400_on_bad_params(string path)
    {
        var client = _factory.ClientAs(Roles.Student, StudentId);
        var response = await client.GetAsync(path);

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("VALIDATION_ERROR", await ErrorCodeAsync(response));
    }

    [Fact]
    public async Task Get_activity_returns_capacity_and_hides_unknown_or_archived_from_students()
    {
        var student = _factory.ClientAs(Roles.Student, StudentId);

        var ok = await student.GetAsync($"/api/activities/{Activity1Id}");
        Assert.Equal(HttpStatusCode.OK, ok.StatusCode);
        using (var json = await ReadJsonAsync(ok))
        {
            Assert.Equal(10, json.RootElement.GetProperty("seat_capacity").GetInt32());
            Assert.Equal(4, json.RootElement.GetProperty("registered_count").GetInt32());
            Assert.Equal(6, json.RootElement.GetProperty("remaining_seats").GetInt32());
        }

        var missing = await student.GetAsync($"/api/activities/{Guid.NewGuid()}");
        Assert.Equal(HttpStatusCode.NotFound, missing.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(missing));

        var archivedForStudent = await student.GetAsync($"/api/activities/{ArchivedActivityId}");
        Assert.Equal(HttpStatusCode.NotFound, archivedForStudent.StatusCode);

        var archivedForOwner = await _factory.ClientAs(Roles.Organizer, Organizer1Id)
            .GetAsync($"/api/activities/{ArchivedActivityId}");
        Assert.Equal(HttpStatusCode.OK, archivedForOwner.StatusCode);
    }

    [Fact]
    public async Task Create_activity_enforces_family_ownership_and_allows_admin()
    {
        var payload = new
        {
            student_family_id = Family1Id,
            title = "New Synthetic Workshop",
            starts_at = "2026-12-22T09:00:00Z",
            ends_at = "2026-12-22T11:00:00Z",
            venue = "Room 101",
            seat_capacity = 30,
        };

        var org2 = await ClientWithCsrfAsync(Roles.Organizer, Organizer2Id);
        var forbidden = await org2.PostAsJsonAsync("/api/activities", payload);
        Assert.Equal(HttpStatusCode.Forbidden, forbidden.StatusCode);
        Assert.Equal("NOT_FAMILY_ORGANIZER", await ErrorCodeAsync(forbidden));

        var org1 = await ClientWithCsrfAsync(Roles.Organizer, Organizer1Id);
        var created = await org1.PostAsJsonAsync("/api/activities", payload);
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);

        var admin = await ClientWithCsrfAsync(Roles.Admin, AdminId);
        var adminCreated = await admin.PostAsJsonAsync("/api/activities", payload);
        Assert.Equal(HttpStatusCode.Created, adminCreated.StatusCode);
    }

    [Fact]
    public async Task Patch_activity_rejects_other_organizer_with_403_and_unknown_with_404()
    {
        var org2 = await ClientWithCsrfAsync(Roles.Organizer, Organizer2Id);

        var forbidden = await org2.PatchAsJsonAsync($"/api/activities/{Activity1Id}", new { title = "Hijack" });
        Assert.Equal(HttpStatusCode.Forbidden, forbidden.StatusCode);
        Assert.Equal("NOT_FAMILY_ORGANIZER", await ErrorCodeAsync(forbidden));

        var notFound = await org2.PatchAsJsonAsync($"/api/activities/{Guid.NewGuid()}", new { title = "Missing" });
        Assert.Equal(HttpStatusCode.NotFound, notFound.StatusCode);
        Assert.Equal("NOT_FOUND", await ErrorCodeAsync(notFound));
    }

    [Fact]
    public async Task Patch_activity_updates_fields_and_archives_for_owner_and_admin()
    {
        var org1 = await ClientWithCsrfAsync(Roles.Organizer, Organizer1Id);

        var updated = await org1.PatchAsJsonAsync($"/api/activities/{Activity1Id}", new
        {
            title = "Updated December Kickoff",
            venue = "Main Auditorium",
            seat_capacity = 4, // equal to registered_count (4) is allowed
        });
        Assert.Equal(HttpStatusCode.OK, updated.StatusCode);
        using (var json = await ReadJsonAsync(updated))
        {
            Assert.Equal("Updated December Kickoff", json.RootElement.GetProperty("title").GetString());
            Assert.Equal("Main Auditorium", json.RootElement.GetProperty("venue").GetString());
            Assert.Equal(4, json.RootElement.GetProperty("seat_capacity").GetInt32());
            Assert.Equal(4, json.RootElement.GetProperty("registered_count").GetInt32());
            Assert.Equal(0, json.RootElement.GetProperty("remaining_seats").GetInt32());
            Assert.Equal(ActivityStatuses.Published, json.RootElement.GetProperty("status").GetString());
        }

        // Admin can archive any family's activity.
        var admin = await ClientWithCsrfAsync(Roles.Admin, AdminId);
        var archived = await admin.PatchAsJsonAsync($"/api/activities/{Activity1Id}", new
        {
            status = ActivityStatuses.Archived,
        });
        Assert.Equal(HttpStatusCode.OK, archived.StatusCode);
        using (var json = await ReadJsonAsync(archived))
            Assert.Equal(ActivityStatuses.Archived, json.RootElement.GetProperty("status").GetString());

        // Re-publishing an archived activity is rejected (archived is terminal, SRS §4.1).
        var republish = await admin.PatchAsJsonAsync($"/api/activities/{Activity1Id}", new
        {
            status = ActivityStatuses.Published,
        });
        Assert.Equal(HttpStatusCode.Conflict, republish.StatusCode);
        Assert.Equal("ACTIVITY_ARCHIVED", await ErrorCodeAsync(republish));

        // Students can no longer see the archived activity.
        var studentGet = await _factory.ClientAs(Roles.Student, StudentId).GetAsync($"/api/activities/{Activity1Id}");
        Assert.Equal(HttpStatusCode.NotFound, studentGet.StatusCode);
    }

    [Fact]
    public async Task Patch_activity_rejects_capacity_below_registered_count()
    {
        var org1 = await ClientWithCsrfAsync(Roles.Organizer, Organizer1Id);

        // Activity1 has 4 registered students; dropping capacity to 3 must fail with 409.
        var conflict = await org1.PatchAsJsonAsync($"/api/activities/{Activity1Id}", new { seat_capacity = 3 });
        Assert.Equal(HttpStatusCode.Conflict, conflict.StatusCode);
        Assert.Equal("CAPACITY_BELOW_REGISTRATIONS", await ErrorCodeAsync(conflict));
    }

    [Fact]
    public async Task Patch_activity_rejects_partial_schedule_where_ends_at_not_after_starts_at()
    {
        var org1 = await ClientWithCsrfAsync(Roles.Organizer, Organizer1Id);

        // Existing ends_at is 2026-12-20T12:00:00Z; moving starts_at to 13:00 must fail.
        var badStart = await org1.PatchAsJsonAsync($"/api/activities/{Activity1Id}", new
        {
            starts_at = "2026-12-20T13:00:00Z",
        });
        Assert.Equal(HttpStatusCode.BadRequest, badStart.StatusCode);
        Assert.Equal("VALIDATION_ERROR", await ErrorCodeAsync(badStart));

        // Existing starts_at is 2026-12-20T09:00:00Z; moving ends_at to 09:00 must fail.
        var badEnd = await org1.PatchAsJsonAsync($"/api/activities/{Activity1Id}", new
        {
            ends_at = "2026-12-20T09:00:00Z",
        });
        Assert.Equal(HttpStatusCode.BadRequest, badEnd.StatusCode);
        Assert.Equal("VALIDATION_ERROR", await ErrorCodeAsync(badEnd));
    }

    private sealed class ActivityApiFactory(IActivityStore store) : ApiFactory
    {
        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            base.ConfigureWebHost(builder);
            builder.ConfigureTestServices(services =>
            {
                services.RemoveAll<IActivityStore>();
                services.AddSingleton(store);
            });
        }
    }

    private sealed record StoredActivity(
        Guid Id,
        Guid StudentFamilyId,
        Guid FamilyOrganizerId,
        string Title,
        DateTime StartsAt,
        DateTime EndsAt,
        string Venue,
        int SeatCapacity,
        int RegisteredCount,
        string Status)
    {
        public ActivityResponse ToResponse() => new(
            Id, StudentFamilyId, Title, StartsAt, EndsAt, Venue, SeatCapacity, RegisteredCount, Status);
    }

    private sealed class InMemoryActivityStore(
        IEnumerable<StudentFamilyResponse> families,
        IEnumerable<StoredActivity> activities) : IActivityStore
    {
        private readonly List<StudentFamilyResponse> _families = [.. families];
        private readonly Dictionary<Guid, StoredActivity> _activities = activities.ToDictionary(a => a.Id);

        public Task<Page<StudentFamilyResponse>> ListFamiliesAsync(int limit, int offset, CancellationToken ct)
        {
            var ordered = _families.OrderBy(f => f.Name, StringComparer.Ordinal).ThenBy(f => f.Id).ToList();
            var page = ordered.Skip(offset).Take(limit).ToList();
            return Task.FromResult(new Page<StudentFamilyResponse>(page, limit, offset, ordered.Count));
        }

        public Task<Guid?> GetFamilyOrganizerAsync(Guid familyId, CancellationToken ct)
        {
            var family = _families.FirstOrDefault(f => f.Id == familyId);
            return Task.FromResult<Guid?>(family?.OrganizerId);
        }

        public Task<ActivityResponse?> CreateActivityAsync(
            Guid familyId, string title, DateTime startsAtUtc, DateTime endsAtUtc, string venue, int seatCapacity,
            CancellationToken ct)
        {
            var family = _families.FirstOrDefault(f => f.Id == familyId);
            if (family is null) return Task.FromResult<ActivityResponse?>(null);

            var stored = new StoredActivity(
                Guid.NewGuid(), familyId, family.OrganizerId, title, startsAtUtc, endsAtUtc, venue,
                seatCapacity, RegisteredCount: 0, ActivityStatuses.Published);
            _activities[stored.Id] = stored;
            return Task.FromResult<ActivityResponse?>(stored.ToResponse());
        }

        public Task<Page<ActivityResponse>> ListActivitiesAsync(
            ActivityVisibility visibility, Guid? familyId, DateTime? fromUtc, DateTime? toUtc, int limit, int offset,
            CancellationToken ct)
        {
            var filtered = _activities.Values
                .Where(a => IsVisible(a, visibility))
                .Where(a => familyId is null || a.StudentFamilyId == familyId.Value)
                .Where(a => fromUtc is null || a.StartsAt >= fromUtc.Value)
                .Where(a => toUtc is null || a.StartsAt <= toUtc.Value)
                .OrderBy(a => a.StartsAt)
                .ThenBy(a => a.Id)
                .ToList();
            var page = filtered.Skip(offset).Take(limit).Select(a => a.ToResponse()).ToList();
            return Task.FromResult(new Page<ActivityResponse>(page, limit, offset, filtered.Count));
        }

        public Task<ActivityResponse?> GetActivityAsync(
            Guid activityId, ActivityVisibility visibility, CancellationToken ct)
        {
            var found = _activities.TryGetValue(activityId, out var a) && IsVisible(a, visibility)
                ? a.ToResponse()
                : null;
            return Task.FromResult(found);
        }

        public async Task<UpdateActivityOutcome> UpdateActivityAsync(
            Guid activityId, Func<ActivityForUpdate, Task<UpdateDecision>> decide, CancellationToken ct)
        {
            if (!_activities.TryGetValue(activityId, out var existing))
                return UpdateActivityOutcome.NotFound;

            var decision = await decide(new ActivityForUpdate(
                existing.Id, existing.StudentFamilyId, existing.FamilyOrganizerId,
                existing.Title, existing.StartsAt, existing.EndsAt,
                existing.Venue, existing.SeatCapacity, existing.RegisteredCount, existing.Status));
            if (decision.ErrorResult is not null)
                return UpdateActivityOutcome.Rejected(decision.ErrorResult);

            var v = decision.Values!;
            var updated = existing with
            {
                Title = v.Title,
                StartsAt = v.StartsAt,
                EndsAt = v.EndsAt,
                Venue = v.Venue,
                SeatCapacity = v.SeatCapacity,
                Status = v.Status,
            };
            _activities[activityId] = updated;
            return UpdateActivityOutcome.Updated(updated.ToResponse());
        }

        private static bool IsVisible(StoredActivity a, ActivityVisibility visibility) =>
            visibility.CanSeeAll
            || a.Status == ActivityStatuses.Published
            || (visibility.OwnedByOrganizerId is Guid callerId && a.FamilyOrganizerId == callerId);
    }
}
