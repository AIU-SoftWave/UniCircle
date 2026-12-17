using Npgsql;
using UniCircle.Api.Http;

namespace UniCircle.Api.Auth;

internal sealed record CreateTokenRequest(string? Name, string? Scope, int? ExpiresInDays);

internal sealed record TokenInfoResponse(
    Guid Id,
    string Name,
    string TokenPrefix,
    string Scope,
    DateTime CreatedAt,
    DateTime ExpiresAt,
    DateTime? LastUsedAt,
    DateTime? RevokedAt);

internal sealed record CreateTokenResponse(string Token, TokenInfoResponse TokenInfo);

internal sealed record TokenListResponse(IReadOnlyList<TokenInfoResponse> Items);

/// <summary>
/// Personal MCP access token management (ADR-004 §6, ADR-005, Issue #70).
/// All routes require <see cref="AuthPolicies.CookieOnly"/> so a bearer token can never
/// mint, list, rotate, or revoke tokens.
/// </summary>
internal static class TokenEndpoints
{
    public const int MaxNameLength = 80;
    public const int MinExpiryDays = 1;
    public const int MaxExpiryDays = 30;
    public const int DefaultExpiryDays = 30;

    public static void MapTokenEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/auth/tokens")
            .RequireAuthorization(AuthPolicies.CookieOnly);

        group.MapPost("", CreateToken);
        group.MapGet("", ListTokens);
        group.MapPost("/{tokenId:guid}/rotate", RotateToken);
        group.MapDelete("/{tokenId:guid}", RevokeToken);
    }

    private static async Task<IResult> CreateToken(
        CreateTokenRequest? req, HttpContext http, NpgsqlDataSource db, TimeProvider time,
        ILoggerFactory loggers, CancellationToken ct)
    {
        if (http.User.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        var errors = ValidateCreate(req, out var name, out var scope, out var expiresInDays);
        if (errors.Count > 0) return ApiErrors.Validation(errors);

        var now = time.GetUtcNow();
        var expiresAt = now.AddDays(expiresInDays);
        var (plaintext, displayPrefix, hash) = ApiTokens.Generate();

        await using var cmd = db.CreateCommand("""
            INSERT INTO api_tokens (user_id, name, token_prefix, token_hash, scope, created_at, expires_at)
            VALUES (@user_id, @name, @prefix, @hash, @scope, @created_at, @expires_at)
            RETURNING id, name, token_prefix, scope, created_at, expires_at, last_used_at, revoked_at
            """);
        cmd.Parameters.AddWithValue("user_id", userId);
        cmd.Parameters.AddWithValue("name", name);
        cmd.Parameters.AddWithValue("prefix", displayPrefix);
        cmd.Parameters.AddWithValue("hash", hash);
        cmd.Parameters.AddWithValue("scope", scope);
        cmd.Parameters.AddWithValue("created_at", now);
        cmd.Parameters.AddWithValue("expires_at", expiresAt);

        await using var reader = await cmd.ExecuteReaderAsync(ct);
        await reader.ReadAsync(ct);
        var info = ReadTokenInfo(reader);

        loggers.CreateLogger("Auth").LogInformation(
            "User {UserId} created access token {TokenId} with scope {Scope}", userId, info.Id, info.Scope);

        return Results.Json(new CreateTokenResponse(plaintext, info), statusCode: StatusCodes.Status201Created);
    }

    private static async Task<IResult> ListTokens(
        HttpContext http, NpgsqlDataSource db, CancellationToken ct)
    {
        if (http.User.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        var items = new List<TokenInfoResponse>();
        await using var cmd = db.CreateCommand("""
            SELECT id, name, token_prefix, scope, created_at, expires_at, last_used_at, revoked_at
            FROM api_tokens
            WHERE user_id = @user_id
            ORDER BY created_at DESC, id
            """);
        cmd.Parameters.AddWithValue("user_id", userId);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct))
            items.Add(ReadTokenInfo(reader));

        return Results.Ok(new TokenListResponse(items));
    }

    private static async Task<IResult> RotateToken(
        Guid tokenId, HttpContext http, NpgsqlDataSource db, TimeProvider time,
        ILoggerFactory loggers, CancellationToken ct)
    {
        if (http.User.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        var now = time.GetUtcNow();
        var expiresAt = now.AddDays(DefaultExpiryDays);

        await using var conn = await db.OpenConnectionAsync(ct);
        await using var tx = await conn.BeginTransactionAsync(ct);

        string name;
        string scope;
        await using (var lookup = new NpgsqlCommand("""
            SELECT name, scope, revoked_at
            FROM api_tokens
            WHERE id = @id AND user_id = @user_id
            FOR UPDATE
            """, conn, tx))
        {
            lookup.Parameters.AddWithValue("id", tokenId);
            lookup.Parameters.AddWithValue("user_id", userId);
            await using var reader = await lookup.ExecuteReaderAsync(ct);
            if (!await reader.ReadAsync(ct) || !reader.IsDBNull(2))
                return ApiErrors.NotFound("Access token");

            name = reader.GetString(0);
            scope = reader.GetString(1);
        }

        await using (var revoke = new NpgsqlCommand(
            "UPDATE api_tokens SET revoked_at = @now WHERE id = @id", conn, tx))
        {
            revoke.Parameters.AddWithValue("now", now);
            revoke.Parameters.AddWithValue("id", tokenId);
            await revoke.ExecuteNonQueryAsync(ct);
        }

        var (plaintext, displayPrefix, hash) = ApiTokens.Generate();
        TokenInfoResponse info;
        await using (var insert = new NpgsqlCommand("""
            INSERT INTO api_tokens (user_id, name, token_prefix, token_hash, scope, created_at, expires_at)
            VALUES (@user_id, @name, @prefix, @hash, @scope, @created_at, @expires_at)
            RETURNING id, name, token_prefix, scope, created_at, expires_at, last_used_at, revoked_at
            """, conn, tx))
        {
            insert.Parameters.AddWithValue("user_id", userId);
            insert.Parameters.AddWithValue("name", name);
            insert.Parameters.AddWithValue("prefix", displayPrefix);
            insert.Parameters.AddWithValue("hash", hash);
            insert.Parameters.AddWithValue("scope", scope);
            insert.Parameters.AddWithValue("created_at", now);
            insert.Parameters.AddWithValue("expires_at", expiresAt);
            await using var reader = await insert.ExecuteReaderAsync(ct);
            await reader.ReadAsync(ct);
            info = ReadTokenInfo(reader);
        }

        await tx.CommitAsync(ct);

        loggers.CreateLogger("Auth").LogInformation(
            "User {UserId} rotated access token {OldTokenId} to {NewTokenId}", userId, tokenId, info.Id);

        return Results.Ok(new CreateTokenResponse(plaintext, info));
    }

    private static async Task<IResult> RevokeToken(
        Guid tokenId, HttpContext http, NpgsqlDataSource db, TimeProvider time,
        ILoggerFactory loggers, CancellationToken ct)
    {
        if (http.User.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        await using var cmd = db.CreateCommand("""
            UPDATE api_tokens
            SET revoked_at = COALESCE(revoked_at, @now)
            WHERE id = @id AND user_id = @user_id
            """);
        cmd.Parameters.AddWithValue("now", time.GetUtcNow());
        cmd.Parameters.AddWithValue("id", tokenId);
        cmd.Parameters.AddWithValue("user_id", userId);

        var affected = await cmd.ExecuteNonQueryAsync(ct);
        if (affected == 0)
            return ApiErrors.NotFound("Access token");

        loggers.CreateLogger("Auth").LogInformation(
            "User {UserId} revoked access token {TokenId}", userId, tokenId);

        return Results.NoContent();
    }

    private static List<FieldError> ValidateCreate(
        CreateTokenRequest? req, out string name, out string scope, out int expiresInDays)
    {
        var errors = new List<FieldError>();
        name = req?.Name?.Trim() ?? string.Empty;
        if (name.Length == 0 || name.Length > MaxNameLength)
            errors.Add(new FieldError("name", $"Name must be between 1 and {MaxNameLength} characters."));

        scope = string.IsNullOrWhiteSpace(req?.Scope) ? TokenScopes.ReadOnly : req.Scope.Trim();
        if (!TokenScopes.IsValid(scope))
            errors.Add(new FieldError("scope", "Scope must be 'read_only' or 'read_write'."));

        expiresInDays = req?.ExpiresInDays ?? DefaultExpiryDays;
        if (expiresInDays < MinExpiryDays || expiresInDays > MaxExpiryDays)
            errors.Add(new FieldError("expires_in_days",
                $"Expiry must be between {MinExpiryDays} and {MaxExpiryDays} days."));

        return errors;
    }

    private static TokenInfoResponse ReadTokenInfo(NpgsqlDataReader reader) =>
        new(
            reader.GetGuid(0),
            reader.GetString(1),
            reader.GetString(2),
            reader.GetString(3),
            AsUtc(reader.GetDateTime(4)),
            AsUtc(reader.GetDateTime(5)),
            reader.IsDBNull(6) ? null : AsUtc(reader.GetDateTime(6)),
            reader.IsDBNull(7) ? null : AsUtc(reader.GetDateTime(7)));

    private static DateTime AsUtc(DateTime value) => DateTime.SpecifyKind(value, DateTimeKind.Utc);
}
