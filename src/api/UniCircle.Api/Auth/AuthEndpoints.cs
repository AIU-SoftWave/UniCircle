using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Identity;
using Npgsql;
using UniCircle.Api.Http;

namespace UniCircle.Api.Auth;

internal sealed record UserResponse(Guid Id, string Email, string Role, DateTime CreatedAt);

internal sealed record LoginResponse(UserResponse User, string CsrfToken);

internal sealed record CsrfResponse(string CsrfToken);

/// <summary>
/// Sign-in, sign-out and current user (SRS §5, ADR-004 §6). Personal bearer tokens
/// (<c>/api/auth/tokens</c>) are added with Issue #70.
/// </summary>
internal static class AuthEndpoints
{
    public static void MapAuthEndpoints(this IEndpointRouteBuilder app)
    {
        app.MapPost("/api/auth/login", Login)
            .AllowAnonymous()
            .WithMetadata(new CsrfExemptAttribute())
            .RequireRateLimiting(AuthPolicies.LoginRateLimit);
        app.MapPost("/api/auth/logout", Logout)
            .WithMetadata(new AllowReadOnlyBearerAttribute());
        app.MapGet("/api/auth/csrf", GetCsrfToken);
        app.MapGet("/api/users/me", GetMe);
    }

    private static async Task<IResult> Login(
        LoginRequest? req, HttpContext http, NpgsqlDataSource db, PasswordService passwords,
        IAntiforgery antiforgery, TimeProvider time, ILoggerFactory loggers, CancellationToken ct)
    {
        var errors = LoginRules.Validate(req);
        if (errors.Count > 0) return ApiErrors.Validation(errors);

        var log = loggers.CreateLogger("Auth");
        var now = time.GetUtcNow();
        var email = LoginRules.NormalizeEmail(req!.Email!);
        var password = req.Password!;
        var invalid = ApiErrors.Unauthenticated("INVALID_CREDENTIALS", "The e-mail or password is incorrect.");

        await using var conn = await db.OpenConnectionAsync(ct);
        var account = await FindAccountAsync(conn, email, ct);
        if (account is null)
        {
            passwords.Verify(null, password); // constant-ish timing for unknown e-mails
            log.LogWarning("Failed sign-in for an unknown account");
            return invalid;
        }

        if (LoginRules.IsLockedOut(account.LockoutUntilUtc, now))
        {
            log.LogWarning("Sign-in refused for locked-out user {UserId}", account.Id);
            return ApiErrors.TooManyRequests("ACCOUNT_LOCKED",
                "Too many failed sign-in attempts. Try again later.");
        }

        var result = passwords.Verify(account.PasswordHash, password);
        if (result == PasswordVerificationResult.Failed)
        {
            var lockedNow = await RecordFailureAsync(conn, account.Id, ct);
            log.LogWarning("Failed sign-in for user {UserId}{Lock}", account.Id, lockedNow ? " (now locked out)" : "");
            return invalid;
        }

        var newHash = result == PasswordVerificationResult.SuccessRehashNeeded ? passwords.Hash(password) : null;
        await RecordSuccessAsync(conn, account.Id, newHash, ct);

        var principal = AuthClaims.CreatePrincipal(account.Id, account.Email, account.Role, account.SecurityStamp);
        var properties = new AuthenticationProperties { IsPersistent = true };
        SessionValidator.MarkValidated(properties, now);
        await http.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme, principal, properties);

        // The CSRF token is bound to the user, so issue it for the new principal.
        http.User = principal;
        var csrf = antiforgery.GetAndStoreTokens(http).RequestToken!;

        log.LogInformation("User {UserId} signed in with role {Role}", account.Id, account.Role);
        return Results.Ok(new LoginResponse(
            new UserResponse(account.Id, account.Email, account.Role, account.CreatedAt), csrf));
    }

    private static async Task<IResult> Logout(
        HttpContext http, NpgsqlDataSource db, TimeProvider time, ILoggerFactory loggers, CancellationToken ct)
    {
        var log = loggers.CreateLogger("Auth");
        if (http.User.Identity?.AuthenticationType == ApiTokenAuthHandler.SchemeName)
        {
            if (http.User.CurrentTokenId() is { } tokenId)
            {
                await using var cmd = db.CreateCommand(
                    "UPDATE api_tokens SET revoked_at = COALESCE(revoked_at, @now) WHERE id = @id");
                cmd.Parameters.AddWithValue("now", time.GetUtcNow());
                cmd.Parameters.AddWithValue("id", tokenId);
                await cmd.ExecuteNonQueryAsync(ct);
                log.LogInformation("User {UserId} revoked bearer token {TokenId} via logout",
                    http.User.UserId(), tokenId);
            }
            return Results.NoContent();
        }

        await http.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
        log.LogInformation("User {UserId} signed out", http.User.UserId());
        return Results.NoContent();
    }

    private static IResult GetCsrfToken(HttpContext http, IAntiforgery antiforgery) =>
        Results.Ok(new CsrfResponse(antiforgery.GetAndStoreTokens(http).RequestToken!));

    private static async Task<IResult> GetMe(HttpContext http, NpgsqlDataSource db, CancellationToken ct)
    {
        if (http.User.UserId() is not { } userId) return ApiErrors.Unauthenticated();

        await using var cmd = db.CreateCommand("SELECT id, email, role, created_at FROM users WHERE id = @id");
        cmd.Parameters.AddWithValue("id", userId);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        return await reader.ReadAsync(ct)
            ? Results.Ok(new UserResponse(reader.GetGuid(0), reader.GetString(1), reader.GetString(2),
                DateTime.SpecifyKind(reader.GetDateTime(3), DateTimeKind.Utc)))
            : ApiErrors.Unauthenticated(); // the account was deleted after sign-in
    }

    private sealed record Account(
        Guid Id, string Email, string Role, string? PasswordHash, DateTime? LockoutUntilUtc,
        string SecurityStamp, DateTime CreatedAt);

    private static async Task<Account?> FindAccountAsync(NpgsqlConnection conn, string email, CancellationToken ct)
    {
        await using var cmd = new NpgsqlCommand("""
            SELECT id, email, role, password_hash, lockout_until, security_stamp, created_at
            FROM users WHERE lower(email) = @email
            """, conn);
        cmd.Parameters.AddWithValue("email", email);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        if (!await reader.ReadAsync(ct)) return null;
        return new Account(
            reader.GetGuid(0), reader.GetString(1), reader.GetString(2),
            reader.IsDBNull(3) ? null : reader.GetString(3),
            reader.IsDBNull(4) ? null : reader.GetDateTime(4),
            reader.GetString(5),
            DateTime.SpecifyKind(reader.GetDateTime(6), DateTimeKind.Utc));
    }

    /// <summary>
    /// Counts a failed attempt in one statement (safe under concurrent requests). The fifth
    /// consecutive failure starts a 15-minute lockout and resets the counter.
    /// </summary>
    private static async Task<bool> RecordFailureAsync(NpgsqlConnection conn, Guid userId, CancellationToken ct)
    {
        await using var cmd = new NpgsqlCommand("""
            UPDATE users SET
                failed_login_count = CASE WHEN failed_login_count + 1 >= @max THEN 0 ELSE failed_login_count + 1 END,
                lockout_until = CASE WHEN failed_login_count + 1 >= @max THEN now() + @lockout ELSE lockout_until END,
                updated_at = now()
            WHERE id = @id
            RETURNING lockout_until IS NOT NULL AND lockout_until > now()
            """, conn);
        cmd.Parameters.AddWithValue("id", userId);
        cmd.Parameters.AddWithValue("max", LoginRules.MaxFailedAttempts);
        cmd.Parameters.AddWithValue("lockout", LoginRules.LockoutDuration);
        return await cmd.ExecuteScalarAsync(ct) is true;
    }

    private static async Task RecordSuccessAsync(NpgsqlConnection conn, Guid userId, string? newHash, CancellationToken ct)
    {
        await using var cmd = new NpgsqlCommand("""
            UPDATE users SET
                failed_login_count = 0,
                lockout_until = NULL,
                password_hash = COALESCE(@hash, password_hash),
                updated_at = now()
            WHERE id = @id
            """, conn);
        cmd.Parameters.AddWithValue("id", userId);
        cmd.Parameters.Add(new NpgsqlParameter("hash", NpgsqlTypes.NpgsqlDbType.Text) { Value = (object?)newHash ?? DBNull.Value });
        await cmd.ExecuteNonQueryAsync(ct);
    }
}
