using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using UniCircle.Api.Auth;
using Xunit;

namespace UniCircle.Api.Tests;

public class AuthEndpointTests(ApiFactory factory) : IClassFixture<ApiFactory>
{
    private static readonly object ValidActivity = new
    {
        student_family_id = "00000000-0000-4000-8000-0000000000f3",
        title = "Synthetic Hackathon Event",
        starts_at = "2026-12-20T09:00:00Z",
        ends_at = "2026-12-20T17:00:00Z",
        venue = "Campus Hall A",
        seat_capacity = 100,
    };

    private static async Task<string> ErrorCode(HttpResponseMessage response)
    {
        using var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        return json.RootElement.GetProperty("error").GetProperty("code").GetString()!;
    }

    [Theory]
    [InlineData("GET", "/api/users/me")]
    [InlineData("GET", "/api/auth/csrf")]
    [InlineData("POST", "/api/auth/logout")]
    [InlineData("GET", "/api/student-families")]
    [InlineData("GET", "/api/activities")]
    [InlineData("GET", "/api/activities/00000000-0000-4000-8000-000000000099")]
    [InlineData("POST", "/api/activities")]
    [InlineData("PATCH", "/api/activities/00000000-0000-4000-8000-000000000099")]
    public async Task Unauthenticated_requests_get_401_envelope(string method, string path)
    {
        var response = await factory.ClientAs(null).SendAsync(new HttpRequestMessage(new HttpMethod(method), path));

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
        Assert.Equal("UNAUTHENTICATED", await ErrorCode(response));
        Assert.DoesNotContain(response.Headers, h => h.Key == "Location"); // no login redirect
    }

    [Fact]
    public async Task Health_is_anonymous()
    {
        var response = await factory.ClientAs(null).GetAsync("/health");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }

    [Fact]
    public async Task Login_is_anonymous_and_validates_input()
    {
        var response = await factory.ClientAs(null).PostAsJsonAsync("/api/auth/login", new { email = "", password = "" });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("VALIDATION_ERROR", await ErrorCode(response));
    }

    [Fact]
    public async Task Student_cannot_create_activity()
    {
        var response = await factory.ClientAs(Roles.Student).PostAsJsonAsync("/api/activities", ValidActivity);

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        Assert.Equal("FORBIDDEN", await ErrorCode(response));
    }

    [Fact]
    public async Task Student_cannot_update_activity()
    {
        var response = await factory.ClientAs(Roles.Student)
            .PatchAsJsonAsync("/api/activities/00000000-0000-4000-8000-000000000099", new { title = "Blocked" });

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        Assert.Equal("FORBIDDEN", await ErrorCode(response));
    }

    [Theory]
    [InlineData(Roles.Organizer)]
    [InlineData(Roles.Admin)]
    public async Task Cookie_session_mutation_without_csrf_token_is_rejected(string role)
    {
        // Organizer/Admin pass the role policy, then the CSRF check stops the request
        // before it reaches the handler (no database needed).
        var response = await factory.ClientAs(role).PostAsJsonAsync("/api/activities", ValidActivity);

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        Assert.Equal("CSRF_TOKEN_INVALID", await ErrorCode(response));

        var patchResponse = await factory.ClientAs(role)
            .PatchAsJsonAsync("/api/activities/00000000-0000-4000-8000-000000000099", new { title = "No CSRF" });

        Assert.Equal(HttpStatusCode.Forbidden, patchResponse.StatusCode);
        Assert.Equal("CSRF_TOKEN_INVALID", await ErrorCode(patchResponse));
    }

    [Fact]
    public async Task Logout_requires_csrf_token()
    {
        var response = await factory.ClientAs(Roles.Student).PostAsync("/api/auth/logout", null);

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        Assert.Equal("CSRF_TOKEN_INVALID", await ErrorCode(response));
    }

    [Fact]
    public async Task Csrf_endpoint_returns_token_for_signed_in_user()
    {
        var response = await factory.ClientAs(Roles.Student).GetAsync("/api/auth/csrf");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        using var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        Assert.False(string.IsNullOrEmpty(json.RootElement.GetProperty("csrf_token").GetString()));
    }
}

/// <summary>Separate factory so the per-IP login rate limit does not leak into other tests.</summary>
public class LoginRateLimitTests : IDisposable
{
    private readonly ApiFactory _factory = new();

    [Fact]
    public async Task Login_is_rate_limited_per_client()
    {
        var client = _factory.ClientAs(null);
        for (var i = 0; i < LoginRules.RateLimitPermits; i++)
        {
            var ok = await client.PostAsJsonAsync("/api/auth/login", new { });
            Assert.Equal(HttpStatusCode.BadRequest, ok.StatusCode);
        }

        var limited = await client.PostAsJsonAsync("/api/auth/login", new { });

        Assert.Equal(HttpStatusCode.TooManyRequests, limited.StatusCode);
        using var json = JsonDocument.Parse(await limited.Content.ReadAsStringAsync());
        Assert.Equal("RATE_LIMITED", json.RootElement.GetProperty("error").GetProperty("code").GetString());
    }

    public void Dispose()
    {
        _factory.Dispose();
        GC.SuppressFinalize(this);
    }
}
