using System.Buffers.Text;
using System.Security.Cryptography;
using System.Text;
using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.Extensions.Options;
using Npgsql;

namespace UniCircle.Api.Auth;

/// <summary>
/// Format and hashing helpers for opaque per-user MCP access tokens (ADR-004, ADR-005).
/// Plaintext tokens are <c>uc_pat_</c> + 32 random bytes base64url-encoded (256-bit entropy).
/// Only the SHA-256 lowercase hex digest is stored in <c>api_tokens.token_hash</c>.
/// </summary>
internal static class ApiTokens
{
    public const string Prefix = "uc_pat_";
    public const int DisplayPrefixLength = 12;
    private const int EntropyBytes = 32;
    private const int MinTokenLength = 20;
    private const int MaxTokenLength = 128;

    public static (string Plaintext, string DisplayPrefix, string Hash) Generate()
    {
        Span<byte> entropy = stackalloc byte[EntropyBytes];
        RandomNumberGenerator.Fill(entropy);
        var plaintext = Prefix + Base64Url.EncodeToString(entropy);
        return (plaintext, plaintext[..DisplayPrefixLength], Hash(plaintext));
    }

    public static bool HasValidFormat(string? token) =>
        token is { Length: >= MinTokenLength and <= MaxTokenLength }
        && token.StartsWith(Prefix, StringComparison.Ordinal);

    public static string Hash(string plaintext)
    {
        var hash = SHA256.HashData(Encoding.UTF8.GetBytes(plaintext));
        return Convert.ToHexStringLower(hash);
    }
}

/// <summary>
/// Authenticates <c>Authorization: Bearer uc_pat_...</c> requests against <c>api_tokens</c>
/// joined with <c>users</c> (ADR-004, ADR-005, Issue #70). Never logs plaintext tokens or hashes.
/// </summary>
internal sealed class ApiTokenAuthHandler(
    IOptionsMonitor<AuthenticationSchemeOptions> options,
    ILoggerFactory logger,
    UrlEncoder encoder,
    NpgsqlDataSource db,
    TimeProvider time)
    : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
{
    public const string SchemeName = "Bearer";
    private const string BearerPrefix = "Bearer ";

    protected override async Task<AuthenticateResult> HandleAuthenticateAsync()
    {
        var header = Request.Headers.Authorization.ToString();
        if (!header.StartsWith(BearerPrefix, StringComparison.OrdinalIgnoreCase))
            return AuthenticateResult.NoResult();

        var plaintext = header[BearerPrefix.Length..].Trim();
        if (!ApiTokens.HasValidFormat(plaintext))
            return AuthenticateResult.Fail("Invalid bearer token.");

        var tokenHash = ApiTokens.Hash(plaintext);
        var now = time.GetUtcNow();
        var ct = Context.RequestAborted;

        await using var conn = await db.OpenConnectionAsync(ct);

        Guid tokenId;
        Guid userId;
        string scope;
        DateTimeOffset expiresAt;
        DateTimeOffset? revokedAt;
        string email;
        string role;

        await using (var cmd = new NpgsqlCommand("""
            SELECT t.id, t.user_id, t.scope, t.expires_at, t.revoked_at, u.email, u.role
            FROM api_tokens t
            JOIN users u ON u.id = t.user_id
            WHERE t.token_hash = @hash
            """, conn))
        {
            cmd.Parameters.AddWithValue("hash", tokenHash);
            await using var reader = await cmd.ExecuteReaderAsync(ct);
            if (!await reader.ReadAsync(ct))
                return AuthenticateResult.Fail("Invalid bearer token.");

            tokenId = reader.GetGuid(0);
            userId = reader.GetGuid(1);
            scope = reader.GetString(2);
            expiresAt = reader.GetFieldValue<DateTimeOffset>(3);
            revokedAt = reader.IsDBNull(4) ? null : reader.GetFieldValue<DateTimeOffset>(4);
            email = reader.GetString(5);
            role = reader.GetString(6);
        }

        if (revokedAt is not null || expiresAt <= now)
            return AuthenticateResult.Fail("Bearer token is expired or revoked.");

        await using (var touch = new NpgsqlCommand(
            "UPDATE api_tokens SET last_used_at = @now WHERE id = @id", conn))
        {
            touch.Parameters.AddWithValue("now", now);
            touch.Parameters.AddWithValue("id", tokenId);
            await touch.ExecuteNonQueryAsync(ct);
        }

        var principal = AuthClaims.CreateBearerPrincipal(userId, email, role, tokenId, scope);
        return AuthenticateResult.Success(new AuthenticationTicket(principal, SchemeName));
    }
}
