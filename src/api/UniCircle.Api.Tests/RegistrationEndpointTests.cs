using System.Net;
using System.Text.Json;
using UniCircle.Api.Auth;
using Xunit;

namespace UniCircle.Api.Tests;

public class RegistrationEndpointTests(RegistrationApiFactory factory)
    : IClassFixture<RegistrationApiFactory>, IAsyncLifetime
{
    public Task InitializeAsync() => factory.EnsureStartedAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private async Task<HttpClient> SignedInClientAsync(string role, Guid userId)
    {
        var client = factory.ClientAs(role, userId);
        // TestAuthHandler builds a cookie-like identity, so mutating requests go through
        // the real CSRF middleware just like the SPA: fetch the token and echo it.
        using var csrfResponse = await client.GetAsync("/api/auth/csrf");
        csrfResponse.EnsureSuccessStatusCode();
        using var doc = JsonDocument.Parse(await csrfResponse.Content.ReadAsStringAsync());
        var token = doc.RootElement.GetProperty("csrf_token").GetString()!;
        client.DefaultRequestHeaders.Add(AuthSetup.CsrfHeaderName, token);
        return client;
    }

    private async Task<(HttpStatusCode Status, JsonElement? Body)> SendAsync(
        string? role, Guid? userId, HttpMethod method, string url)
    {
        using var client = role is null
            ? factory.ClientAs(null, userId)
            : await SignedInClientAsync(role, userId!.Value);
        using var request = new HttpRequestMessage(method, url);
        using var response = await client.SendAsync(request);
        var text = await response.Content.ReadAsStringAsync();
        var body = string.IsNullOrWhiteSpace(text)
            ? (JsonElement?)null
            : JsonDocument.Parse(text).RootElement.Clone();
        return (response.StatusCode, body);
    }

    private Task<(HttpStatusCode Status, JsonElement? Body)> RegisterAsync(Guid studentId, Guid activityId) =>
        SendAsync(Roles.Student, studentId, HttpMethod.Post, $"/api/activities/{activityId}/registrations");

    private Task<(HttpStatusCode Status, JsonElement? Body)> ListAsync(Guid studentId, string query = "") =>
        SendAsync(Roles.Student, studentId, HttpMethod.Get, $"/api/users/me/registrations{query}");

    private Task<(HttpStatusCode Status, JsonElement? Body)> CancelAsync(Guid studentId, Guid registrationId) =>
        SendAsync(Roles.Student, studentId, HttpMethod.Delete, $"/api/registrations/{registrationId}");

    private static string ErrorCode(JsonElement? body) =>
        body!.Value.GetProperty("error").GetProperty("code").GetString()!;

    [Theory]
    [InlineData("POST", "/api/activities/00000000-0000-4000-8000-000000000099/registrations")]
    [InlineData("GET", "/api/users/me/registrations")]
    [InlineData("DELETE", "/api/registrations/00000000-0000-4000-8000-000000000099")]
    public async Task Unauthenticated_requests_get_401_envelope(string method, string path)
    {
        var (status, body) = await SendAsync(null, null, new HttpMethod(method), path);

        Assert.Equal(HttpStatusCode.Unauthorized, status);
        Assert.Equal("UNAUTHENTICATED", ErrorCode(body));
    }

    [Fact]
    public async Task Organizer_cannot_register_or_list_my_registrations()
    {
        var activity = await factory.CreateActivityAsync(10);
        var organizerId = await factory.CreateUserAsync(Roles.Organizer);

        var (registerStatus, registerBody) =
            await SendAsync(Roles.Organizer, organizerId, HttpMethod.Post,
                $"/api/activities/{activity.Id}/registrations");
        var (listStatus, listBody) =
            await SendAsync(Roles.Organizer, organizerId, HttpMethod.Get, "/api/users/me/registrations");

        Assert.Equal(HttpStatusCode.Forbidden, registerStatus);
        Assert.Equal("FORBIDDEN", ErrorCode(registerBody));
        Assert.Equal(HttpStatusCode.Forbidden, listStatus);
        Assert.Equal("FORBIDDEN", ErrorCode(listBody));
        Assert.Equal(0, await factory.CountRegistrationsAsync(activity.Id));
    }

    [Fact]
    public async Task Register_then_cancel_and_list_own_registrations()
    {
        var activity = await factory.CreateActivityAsync(2);
        var studentId = await factory.CreateUserAsync(Roles.Student);

        var (registerStatus, registerBody) = await RegisterAsync(studentId, activity.Id);
        Assert.Equal(HttpStatusCode.Created, registerStatus);
        var registrationId = registerBody!.Value.GetProperty("registration_id").GetGuid();
        Assert.Equal(activity.Id, registerBody.Value.GetProperty("activity_id").GetGuid());
        Assert.Equal("registered", registerBody.Value.GetProperty("status").GetString());

        var row = await factory.FindRegistrationAsync(registrationId);
        Assert.NotNull(row);
        Assert.Equal("registered", row!.Status);
        Assert.Equal(studentId, row.StudentId);
        Assert.Null(row.CancelledAt);

        var (listStatus, listBody) = await ListAsync(studentId);
        Assert.Equal(HttpStatusCode.OK, listStatus);
        Assert.Equal(1, listBody!.Value.GetProperty("total").GetInt64());
        var item = Assert.Single(listBody.Value.GetProperty("items").EnumerateArray());
        Assert.Equal(registrationId, item.GetProperty("registration_id").GetGuid());
        Assert.Equal("registered", item.GetProperty("status").GetString());
        var summary = item.GetProperty("activity");
        Assert.Equal(activity.Id, summary.GetProperty("id").GetGuid());
        Assert.Equal(activity.Title, summary.GetProperty("title").GetString());
        Assert.Equal("published", summary.GetProperty("status").GetString());

        var (cancelStatus, cancelBody) = await CancelAsync(studentId, registrationId);
        Assert.Equal(HttpStatusCode.NoContent, cancelStatus);
        Assert.Null(cancelBody);

        row = await factory.FindRegistrationAsync(registrationId);
        Assert.Equal("cancelled", row!.Status);
        Assert.NotNull(row.CancelledAt);

        var (afterCancelStatus, afterCancelBody) = await ListAsync(studentId);
        Assert.Equal(HttpStatusCode.OK, afterCancelStatus);
        var cancelledItem = Assert.Single(afterCancelBody!.Value.GetProperty("items").EnumerateArray());
        Assert.Equal("cancelled", cancelledItem.GetProperty("status").GetString());
        Assert.NotEqual(JsonValueKind.Null, cancelledItem.GetProperty("cancelled_at").ValueKind);

        // Cancelling an already cancelled registration is idempotent.
        var (againStatus, _) = await CancelAsync(studentId, registrationId);
        Assert.Equal(HttpStatusCode.NoContent, againStatus);
    }

    [Fact]
    public async Task Unknown_or_unpublished_activity_returns_404()
    {
        var studentId = await factory.CreateUserAsync(Roles.Student);
        Guid unknown = Guid.NewGuid();
        var (unknownStatus, unknownBody) = await RegisterAsync(studentId, unknown);
        Assert.Equal(HttpStatusCode.NotFound, unknownStatus);
        Assert.Equal("NOT_FOUND", ErrorCode(unknownBody));

        var draft = await factory.CreateActivityAsync(5, status: "draft");
        var (draftStatus, draftBody) = await RegisterAsync(studentId, draft.Id);
        Assert.Equal(HttpStatusCode.NotFound, draftStatus);
        Assert.Equal("NOT_FOUND", ErrorCode(draftBody));
        Assert.Equal(0, await factory.CountRegistrationsAsync(draft.Id));
    }

    [Fact]
    public async Task Duplicate_registration_returns_409_DUPLICATE_REGISTRATION()
    {
        var activity = await factory.CreateActivityAsync(5);
        var studentId = await factory.CreateUserAsync(Roles.Student);

        var (firstStatus, _) = await RegisterAsync(studentId, activity.Id);
        var (secondStatus, secondBody) = await RegisterAsync(studentId, activity.Id);

        Assert.Equal(HttpStatusCode.Created, firstStatus);
        Assert.Equal(HttpStatusCode.Conflict, secondStatus);
        Assert.Equal("DUPLICATE_REGISTRATION", ErrorCode(secondBody));
        Assert.Equal(1, await factory.CountRegistrationsAsync(activity.Id, "registered"));
    }

    [Fact]
    public async Task Full_activity_returns_409_ACTIVITY_FULL()
    {
        var activity = await factory.CreateActivityAsync(1);
        var firstStudent = await factory.CreateUserAsync(Roles.Student);
        var secondStudent = await factory.CreateUserAsync(Roles.Student);

        var (firstStatus, _) = await RegisterAsync(firstStudent, activity.Id);
        var (secondStatus, secondBody) = await RegisterAsync(secondStudent, activity.Id);

        Assert.Equal(HttpStatusCode.Created, firstStatus);
        Assert.Equal(HttpStatusCode.Conflict, secondStatus);
        Assert.Equal("ACTIVITY_FULL", ErrorCode(secondBody));
        Assert.Equal(1, await factory.CountRegistrationsAsync(activity.Id, "registered"));
    }

    [Fact]
    public async Task Reactivation_after_cancel_returns_200_with_same_registration_id()
    {
        var activity = await factory.CreateActivityAsync(1);
        var studentId = await factory.CreateUserAsync(Roles.Student);

        var (_, firstBody) = await RegisterAsync(studentId, activity.Id);
        var registrationId = firstBody!.Value.GetProperty("registration_id").GetGuid();
        var firstRow = await factory.FindRegistrationAsync(registrationId);

        Assert.Equal(HttpStatusCode.NoContent, (await CancelAsync(studentId, registrationId)).Status);

        var (reactivateStatus, reactivateBody) = await RegisterAsync(studentId, activity.Id);
        Assert.Equal(HttpStatusCode.OK, reactivateStatus);
        Assert.Equal(registrationId, reactivateBody!.Value.GetProperty("registration_id").GetGuid());
        Assert.Equal(activity.Id, reactivateBody.Value.GetProperty("activity_id").GetGuid());
        Assert.Equal("registered", reactivateBody.Value.GetProperty("status").GetString());

        var reactivatedRow = await factory.FindRegistrationAsync(registrationId);
        Assert.Equal("registered", reactivatedRow!.Status);
        Assert.Null(reactivatedRow.CancelledAt);
        Assert.True(reactivatedRow.RegisteredAt >= firstRow!.RegisteredAt);
        Assert.Equal(1, await factory.CountRegistrationsAsync(activity.Id, "registered"));

        // Reactivation still respects capacity: another student takes the last seat.
        Assert.Equal(HttpStatusCode.NoContent, (await CancelAsync(studentId, registrationId)).Status);
        var otherStudent = await factory.CreateUserAsync(Roles.Student);
        Assert.Equal(HttpStatusCode.Created, (await RegisterAsync(otherStudent, activity.Id)).Status);
        var (fullStatus, fullBody) = await RegisterAsync(studentId, activity.Id);
        Assert.Equal(HttpStatusCode.Conflict, fullStatus);
        Assert.Equal("ACTIVITY_FULL", ErrorCode(fullBody));
        Assert.Equal("cancelled", (await factory.FindRegistrationAsync(registrationId))!.Status);
    }

    [Fact]
    public async Task Cross_user_cancel_is_forbidden_and_unknown_registration_is_404()
    {
        var activity = await factory.CreateActivityAsync(2);
        var ownerId = await factory.CreateUserAsync(Roles.Student);
        var otherId = await factory.CreateUserAsync(Roles.Student);

        var (_, body) = await RegisterAsync(ownerId, activity.Id);
        var registrationId = body!.Value.GetProperty("registration_id").GetGuid();

        var (crossStatus, crossBody) = await CancelAsync(otherId, registrationId);
        Assert.Equal(HttpStatusCode.Forbidden, crossStatus);
        Assert.Equal("FORBIDDEN", ErrorCode(crossBody));
        Assert.Equal("registered", (await factory.FindRegistrationAsync(registrationId))!.Status);

        var (otherListStatus, otherListBody) = await ListAsync(otherId);
        Assert.Equal(HttpStatusCode.OK, otherListStatus);
        Assert.Equal(0, otherListBody!.Value.GetProperty("total").GetInt64());

        var (missingStatus, missingBody) = await CancelAsync(otherId, Guid.NewGuid());
        Assert.Equal(HttpStatusCode.NotFound, missingStatus);
        Assert.Equal("NOT_FOUND", ErrorCode(missingBody));
    }

    [Fact]
    public async Task List_my_registrations_is_paginated_and_validates_paging()
    {
        var studentId = await factory.CreateUserAsync(Roles.Student);
        for (var i = 0; i < 3; i++)
        {
            var activity = await factory.CreateActivityAsync(1);
            Assert.Equal(HttpStatusCode.Created, (await RegisterAsync(studentId, activity.Id)).Status);
        }

        var (firstPageStatus, firstPage) = await ListAsync(studentId, "?limit=2&offset=0");
        Assert.Equal(HttpStatusCode.OK, firstPageStatus);
        Assert.Equal(2, firstPage!.Value.GetProperty("limit").GetInt32());
        Assert.Equal(0, firstPage.Value.GetProperty("offset").GetInt32());
        Assert.Equal(3, firstPage.Value.GetProperty("total").GetInt64());
        Assert.Equal(2, firstPage.Value.GetProperty("items").GetArrayLength());

        var (secondPageStatus, secondPage) = await ListAsync(studentId, "?limit=2&offset=2");
        Assert.Equal(HttpStatusCode.OK, secondPageStatus);
        Assert.Equal(1, secondPage!.Value.GetProperty("items").GetArrayLength());
        Assert.Equal(3, secondPage.Value.GetProperty("total").GetInt64());

        var (badLimitStatus, badLimitBody) = await ListAsync(studentId, "?limit=0");
        Assert.Equal(HttpStatusCode.BadRequest, badLimitStatus);
        Assert.Equal("VALIDATION_ERROR", ErrorCode(badLimitBody));

        var (badOffsetStatus, badOffsetBody) = await ListAsync(studentId, "?offset=-1");
        Assert.Equal(HttpStatusCode.BadRequest, badOffsetStatus);
        Assert.Equal("VALIDATION_ERROR", ErrorCode(badOffsetBody));
    }

    [Fact]
    public async Task Concurrent_registrations_never_exceed_seat_capacity()
    {
        const int capacity = 5;
        const int parallelRequests = 24;
        var activity = await factory.CreateActivityAsync(capacity);
        var students = new List<Guid>();
        for (var i = 0; i < parallelRequests; i++) students.Add(await factory.CreateUserAsync(Roles.Student));

        var start = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var clients = new List<HttpClient>();
        foreach (var studentId in students) clients.Add(await SignedInClientAsync(Roles.Student, studentId));
        var tasks = clients.Select(async client =>
        {
            await start.Task;
            using var response = await client.PostAsync(
                $"/api/activities/{activity.Id}/registrations", content: null);
            var text = await response.Content.ReadAsStringAsync();
            var body = string.IsNullOrWhiteSpace(text) ? (JsonElement?)null : JsonDocument.Parse(text).RootElement.Clone();
            return (response.StatusCode, Body: body);
        }).ToArray();

        start.SetResult();
        var results = await Task.WhenAll(tasks);
        foreach (var client in clients) client.Dispose();

        var created = results.Where(r => r.StatusCode == HttpStatusCode.Created).ToList();
        var conflicts = results.Where(r => r.StatusCode == HttpStatusCode.Conflict).ToList();
        Assert.Equal(capacity, created.Count);
        Assert.Equal(parallelRequests - capacity, conflicts.Count);
        Assert.All(conflicts, r => Assert.Equal("ACTIVITY_FULL", ErrorCode(r.Body)));
        Assert.Equal(parallelRequests, results.Length);

        Assert.Equal(capacity, await factory.CountRegistrationsAsync(activity.Id, "registered"));
        Assert.Equal(capacity, await factory.CountRegistrationsAsync(activity.Id));
        var registrationIds = created
            .Select(r => r.Body!.Value.GetProperty("registration_id").GetGuid())
            .ToHashSet();
        Assert.Equal(capacity, registrationIds.Count);
    }
}
