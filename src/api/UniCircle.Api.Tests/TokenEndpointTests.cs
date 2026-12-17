using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Npgsql;
using UniCircle.Api.Auth;
using Xunit;

namespace UniCircle.Api.Tests;

/// <summary>
/// End-to-end integration tests for per-user scoped MCP access tokens (ADR-004, ADR-005, Issue #70)
/// running against PostgreSQL with the real migration <c>005_api_tokens.sql</c>,
/// <see cref="ApiTokenAuthHandler"/>, scope enforcement middleware, and <see cref="TokenEndpoints"/>.
/// </summary>
public class TokenEndpointTests(RegistrationApiFactory factory)
    : IClassFixture<RegistrationApiFactory>, IAsyncLifetime
{
    public Task InitializeAsync() => factory.EnsureStartedAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private async Task<HttpClient> CookieClientAsync(string role, Guid userId)
    {
        var client = factory.ClientAs(role, userId);
        using var csrfResponse = await client.GetAsync("/api/auth/csrf");
        csrfResponse.EnsureSuccessStatusCode();
        using var doc = JsonDocument.Parse(await csrfResponse.Content.ReadAsStringAsync());
        var csrfToken = doc.RootElement.GetProperty("csrf_token").GetString()!;
        client.DefaultRequestHeaders.Add(AuthSetup.CsrfHeaderName, csrfToken);
        return client;
    }

    private HttpClient BearerClient(string bearerToken)
    {
        var client = factory.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", bearerToken);
        return client;
    }

    private async Task<(Guid Id, string Plaintext, JsonElement TokenInfo)> CreateTokenAsync(
        string role, Guid userId, string name = "Synthetic MCP Client",
        string? scope = TokenScopes.ReadOnly, int? expiresInDays = 14)
    {
        using var client = await CookieClientAsync(role, userId);
        using var res = await client.PostAsJsonAsync("/api/auth/tokens", new
        {
            name,
            scope,
            expires_in_days = expiresInDays,
        });
        Assert.Equal(HttpStatusCode.Created, res.StatusCode);
        using var doc = JsonDocument.Parse(await res.Content.ReadAsStringAsync());
        var root = doc.RootElement;
        var plaintext = root.GetProperty("token").GetString()!;
        var info = root.GetProperty("token_info").Clone();
        return (info.GetProperty("id").GetGuid(), plaintext, info);
    }

    private static async Task<string> ReadErrorCodeAsync(HttpResponseMessage response)
    {
        using var doc = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        return doc.RootElement.GetProperty("error").GetProperty("code").GetString()!;
    }

    [Fact]
    public async Task Create_list_rotate_and_revoke_happy_path_never_exposes_plaintext_or_hash_on_get()
    {
        var userId = await factory.CreateUserAsync(Roles.Student);
        using var cookieClient = await CookieClientAsync(Roles.Student, userId);

        // Create
        var (tokenId, plaintext, info) = await CreateTokenAsync(
            Roles.Student, userId, "Claude Code — laptop", TokenScopes.ReadWrite, 10);

        Assert.StartsWith(ApiTokens.Prefix, plaintext, StringComparison.Ordinal);
        Assert.Equal("Claude Code — laptop", info.GetProperty("name").GetString());
        Assert.Equal(plaintext[..ApiTokens.DisplayPrefixLength], info.GetProperty("token_prefix").GetString());
        Assert.Equal(TokenScopes.ReadWrite, info.GetProperty("scope").GetString());
        Assert.False(info.TryGetProperty("revoked_at", out _));

        // Use bearer once to verify last_used_at updates
        using (var bearer = BearerClient(plaintext))
        {
            using var me = await bearer.GetAsync("/api/users/me");
            Assert.Equal(HttpStatusCode.OK, me.StatusCode);
        }

        // List: plaintext and token_hash must NEVER appear in GET response
        using (var listRes = await cookieClient.GetAsync("/api/auth/tokens"))
        {
            Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);
            var rawBody = await listRes.Content.ReadAsStringAsync();
            Assert.DoesNotContain(plaintext, rawBody, StringComparison.Ordinal);
            Assert.DoesNotContain(ApiTokens.Hash(plaintext), rawBody, StringComparison.Ordinal);
            Assert.DoesNotContain("token_hash", rawBody, StringComparison.Ordinal);

            using var doc = JsonDocument.Parse(rawBody);
            var items = doc.RootElement.GetProperty("items");
            Assert.Equal(1, items.GetArrayLength());
            var listed = items[0];
            Assert.Equal(tokenId, listed.GetProperty("id").GetGuid());
            Assert.True(listed.TryGetProperty("last_used_at", out var lastUsed));
            Assert.False(string.IsNullOrWhiteSpace(lastUsed.GetString()));
        }

        // Rotate: atomically revokes old token and issues a replacement with same name and scope
        Guid rotatedId;
        string rotatedPlaintext;
        using (var rotateRes = await cookieClient.PostAsync($"/api/auth/tokens/{tokenId}/rotate", null))
        {
            Assert.Equal(HttpStatusCode.OK, rotateRes.StatusCode);
            using var doc = JsonDocument.Parse(await rotateRes.Content.ReadAsStringAsync());
            rotatedPlaintext = doc.RootElement.GetProperty("token").GetString()!;
            var rotatedInfo = doc.RootElement.GetProperty("token_info");
            rotatedId = rotatedInfo.GetProperty("id").GetGuid();
            Assert.NotEqual(tokenId, rotatedId);
            Assert.NotEqual(plaintext, rotatedPlaintext);
            Assert.Equal("Claude Code — laptop", rotatedInfo.GetProperty("name").GetString());
            Assert.Equal(TokenScopes.ReadWrite, rotatedInfo.GetProperty("scope").GetString());
        }

        // Old token is now revoked -> 401; new token works -> 200
        using (var oldBearer = BearerClient(plaintext))
        {
            using var oldRes = await oldBearer.GetAsync("/api/users/me");
            Assert.Equal(HttpStatusCode.Unauthorized, oldRes.StatusCode);
        }
        using (var newBearer = BearerClient(rotatedPlaintext))
        {
            using var newRes = await newBearer.GetAsync("/api/users/me");
            Assert.Equal(HttpStatusCode.OK, newRes.StatusCode);
        }

        // Rotating an already-revoked token returns 404
        using (var rotateAgain = await cookieClient.PostAsync($"/api/auth/tokens/{tokenId}/rotate", null))
        {
            Assert.Equal(HttpStatusCode.NotFound, rotateAgain.StatusCode);
        }

        // Revoke the rotated token -> 204, then bearer returns 401
        using (var revokeRes = await cookieClient.DeleteAsync($"/api/auth/tokens/{rotatedId}"))
        {
            Assert.Equal(HttpStatusCode.NoContent, revokeRes.StatusCode);
        }
        using (var revokedBearer = BearerClient(rotatedPlaintext))
        {
            using var afterRevoke = await revokedBearer.GetAsync("/api/users/me");
            Assert.Equal(HttpStatusCode.Unauthorized, afterRevoke.StatusCode);
        }
    }

    [Theory]
    [InlineData(TokenScopes.ReadOnly)]
    [InlineData(TokenScopes.ReadWrite)]
    public async Task Bearer_token_cannot_manage_tokens_cookie_only_guard_returns_403(string scope)
    {
        var userId = await factory.CreateUserAsync(Roles.Student);
        var (tokenId, plaintext, _) = await CreateTokenAsync(Roles.Student, userId, "Guard Test", scope, 7);

        using var bearer = BearerClient(plaintext);

        using var getRes = await bearer.GetAsync("/api/auth/tokens");
        Assert.Equal(HttpStatusCode.Forbidden, getRes.StatusCode);
        Assert.Equal("FORBIDDEN", await ReadErrorCodeAsync(getRes));

        using var postRes = await bearer.PostAsJsonAsync("/api/auth/tokens", new
        {
            name = "Mint Attempt",
            scope = TokenScopes.ReadWrite,
            expires_in_days = 7,
        });
        Assert.Equal(HttpStatusCode.Forbidden, postRes.StatusCode);
        Assert.Equal("FORBIDDEN", await ReadErrorCodeAsync(postRes));

        using var rotateRes = await bearer.PostAsync($"/api/auth/tokens/{tokenId}/rotate", null);
        Assert.Equal(HttpStatusCode.Forbidden, rotateRes.StatusCode);
        Assert.Equal("FORBIDDEN", await ReadErrorCodeAsync(rotateRes));

        using var deleteRes = await bearer.DeleteAsync($"/api/auth/tokens/{tokenId}");
        Assert.Equal(HttpStatusCode.Forbidden, deleteRes.StatusCode);
        Assert.Equal("FORBIDDEN", await ReadErrorCodeAsync(deleteRes));
    }

    [Fact]
    public async Task Missing_malformed_invalid_expired_and_revoked_bearer_tokens_return_401()
    {
        var userId = await factory.CreateUserAsync(Roles.Student);

        // Missing auth
        using (var anon = factory.CreateClient())
        {
            using var res = await anon.GetAsync("/api/activities");
            Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
            Assert.Equal("UNAUTHENTICATED", await ReadErrorCodeAsync(res));
        }

        // Malformed bearer header (wrong prefix / too short)
        using (var malformed = BearerClient("not-a-valid-token"))
        {
            using var res = await malformed.GetAsync("/api/activities");
            Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
            Assert.Equal("UNAUTHENTICATED", await ReadErrorCodeAsync(res));
        }

        // Valid format but unknown token
        var (unknownPlaintext, _, _) = ApiTokens.Generate();
        using (var unknown = BearerClient(unknownPlaintext))
        {
            using var res = await unknown.GetAsync("/api/activities");
            Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
            Assert.Equal("UNAUTHENTICATED", await ReadErrorCodeAsync(res));
        }

        // Expired token inserted directly in DB
        var (expiredPlaintext, expiredPrefix, expiredHash) = ApiTokens.Generate();
        await using (var conn = new NpgsqlConnection(RegistrationApiFactory.ConnectionString))
        {
            await conn.OpenAsync();
            await using var cmd = new NpgsqlCommand("""
                INSERT INTO api_tokens (user_id, name, token_prefix, token_hash, scope, created_at, expires_at)
                VALUES (@user_id, 'Expired Token', @prefix, @hash, 'read_only', now() - interval '2 days', now() - interval '1 minute')
                """, conn);
            cmd.Parameters.AddWithValue("user_id", userId);
            cmd.Parameters.AddWithValue("prefix", expiredPrefix);
            cmd.Parameters.AddWithValue("hash", expiredHash);
            await cmd.ExecuteNonQueryAsync();
        }
        using (var expired = BearerClient(expiredPlaintext))
        {
            using var res = await expired.GetAsync("/api/activities");
            Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
            Assert.Equal("UNAUTHENTICATED", await ReadErrorCodeAsync(res));
        }

        // Revoked token
        var (tokenId, revokedPlaintext, _) = await CreateTokenAsync(Roles.Student, userId, "Will Revoke");
        using (var cookie = await CookieClientAsync(Roles.Student, userId))
        {
            using var del = await cookie.DeleteAsync($"/api/auth/tokens/{tokenId}");
            Assert.Equal(HttpStatusCode.NoContent, del.StatusCode);
        }
        using (var revoked = BearerClient(revokedPlaintext))
        {
            using var res = await revoked.GetAsync("/api/activities");
            Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
            Assert.Equal("UNAUTHENTICATED", await ReadErrorCodeAsync(res));
        }
    }

    [Fact]
    public async Task Read_only_bearer_allows_reads_and_rejects_writes_with_403_INSUFFICIENT_TOKEN_SCOPE()
    {
        var studentId = await factory.CreateUserAsync(Roles.Student);
        var activity = await factory.CreateActivityAsync(seatCapacity: 10);
        var (_, readOnlyToken, _) = await CreateTokenAsync(
            Roles.Student, studentId, "RO Client", TokenScopes.ReadOnly, 7);

        using var bearer = BearerClient(readOnlyToken);

        // Safe GET endpoints succeed
        using (var listActivities = await bearer.GetAsync("/api/activities"))
        {
            Assert.Equal(HttpStatusCode.OK, listActivities.StatusCode);
        }
        using (var listRegs = await bearer.GetAsync("/api/users/me/registrations"))
        {
            Assert.Equal(HttpStatusCode.OK, listRegs.StatusCode);
        }

        // Mutating POST & DELETE are blocked by scope enforcement middleware
        using (var regRes = await bearer.PostAsync($"/api/activities/{activity.Id}/registrations", null))
        {
            Assert.Equal(HttpStatusCode.Forbidden, regRes.StatusCode);
            Assert.Equal("INSUFFICIENT_TOKEN_SCOPE", await ReadErrorCodeAsync(regRes));
        }
        using (var delRes = await bearer.DeleteAsync($"/api/registrations/{Guid.NewGuid()}"))
        {
            Assert.Equal(HttpStatusCode.Forbidden, delRes.StatusCode);
            Assert.Equal("INSUFFICIENT_TOKEN_SCOPE", await ReadErrorCodeAsync(delRes));
        }
    }

    [Fact]
    public async Task Read_write_bearer_can_register_and_cancel_without_csrf_header()
    {
        var studentId = await factory.CreateUserAsync(Roles.Student);
        var activity = await factory.CreateActivityAsync(seatCapacity: 10);
        var (_, readWriteToken, _) = await CreateTokenAsync(
            Roles.Student, studentId, "RW Client", TokenScopes.ReadWrite, 7);

        using var bearer = BearerClient(readWriteToken);

        Guid registrationId;
        using (var regRes = await bearer.PostAsync($"/api/activities/{activity.Id}/registrations", null))
        {
            Assert.Equal(HttpStatusCode.Created, regRes.StatusCode);
            using var doc = JsonDocument.Parse(await regRes.Content.ReadAsStringAsync());
            registrationId = doc.RootElement.GetProperty("registration_id").GetGuid();
        }

        using (var cancelRes = await bearer.DeleteAsync($"/api/registrations/{registrationId}"))
        {
            Assert.Equal(HttpStatusCode.NoContent, cancelRes.StatusCode);
        }
    }

    [Fact]
    public async Task Cross_user_isolation_prevents_managing_other_users_tokens_and_registrations()
    {
        var userA = await factory.CreateUserAsync(Roles.Student);
        var userB = await factory.CreateUserAsync(Roles.Student);
        var activity = await factory.CreateActivityAsync(seatCapacity: 10);

        var (tokenAId, tokenAPlaintext, _) = await CreateTokenAsync(
            Roles.Student, userA, "User A RW", TokenScopes.ReadWrite, 7);
        var (_, tokenBPlaintext, _) = await CreateTokenAsync(
            Roles.Student, userB, "User B RW", TokenScopes.ReadWrite, 7);

        // User B cookie cannot rotate or revoke User A's token -> 404
        using (var cookieB = await CookieClientAsync(Roles.Student, userB))
        {
            using var rotateRes = await cookieB.PostAsync($"/api/auth/tokens/{tokenAId}/rotate", null);
            Assert.Equal(HttpStatusCode.NotFound, rotateRes.StatusCode);

            using var revokeRes = await cookieB.DeleteAsync($"/api/auth/tokens/{tokenAId}");
            Assert.Equal(HttpStatusCode.NotFound, revokeRes.StatusCode);
        }

        // User A registers via Bearer; User B's Bearer cannot cancel User A's registration -> 403
        Guid regAId;
        using (var bearerA = BearerClient(tokenAPlaintext))
        {
            using var regRes = await bearerA.PostAsync($"/api/activities/{activity.Id}/registrations", null);
            Assert.Equal(HttpStatusCode.Created, regRes.StatusCode);
            using var doc = JsonDocument.Parse(await regRes.Content.ReadAsStringAsync());
            regAId = doc.RootElement.GetProperty("registration_id").GetGuid();
        }

        using (var bearerB = BearerClient(tokenBPlaintext))
        {
            using var cancelRes = await bearerB.DeleteAsync($"/api/registrations/{regAId}");
            Assert.Equal(HttpStatusCode.Forbidden, cancelRes.StatusCode);
            Assert.Equal("FORBIDDEN", await ReadErrorCodeAsync(cancelRes));
        }
    }

    [Theory]
    [InlineData(TokenScopes.ReadOnly)]
    [InlineData(TokenScopes.ReadWrite)]
    public async Task Logout_with_bearer_token_revokes_presenting_token(string scope)
    {
        var studentId = await factory.CreateUserAsync(Roles.Student);
        var (_, plaintext, _) = await CreateTokenAsync(Roles.Student, studentId, "Logout Test", scope, 7);

        using var bearer = BearerClient(plaintext);

        // Works before logout
        using (var before = await bearer.GetAsync("/api/users/me"))
        {
            Assert.Equal(HttpStatusCode.OK, before.StatusCode);
        }

        // POST /api/auth/logout succeeds even for read_only tokens and without CSRF
        using (var logoutRes = await bearer.PostAsync("/api/auth/logout", null))
        {
            Assert.Equal(HttpStatusCode.NoContent, logoutRes.StatusCode);
        }

        // Subsequent call with same token returns 401
        using (var after = await bearer.GetAsync("/api/users/me"))
        {
            Assert.Equal(HttpStatusCode.Unauthorized, after.StatusCode);
            Assert.Equal("UNAUTHENTICATED", await ReadErrorCodeAsync(after));
        }
    }

    [Fact]
    public async Task Create_token_validates_name_scope_and_expiry_days()
    {
        var userId = await factory.CreateUserAsync(Roles.Student);
        using var cookie = await CookieClientAsync(Roles.Student, userId);

        using var badRes = await cookie.PostAsJsonAsync("/api/auth/tokens", new
        {
            name = "   ",
            scope = "admin_all",
            expires_in_days = 90,
        });
        Assert.Equal(HttpStatusCode.BadRequest, badRes.StatusCode);
        Assert.Equal("VALIDATION_ERROR", await ReadErrorCodeAsync(badRes));
    }
}
