using System.Security.Claims;
using Microsoft.AspNetCore.Authentication.Cookies;

namespace UniCircle.Api.Auth;

/// <summary>Values of <c>users.role</c> (SRS §4.1).</summary>
internal static class Roles
{
    public const string Student = "student";
    public const string Organizer = "organizer";
    public const string Admin = "admin";
}

/// <summary>Authorization policy names (ADR-004 §6, ADR-005).</summary>
internal static class AuthPolicies
{
    public const string Student = "Student";
    public const string OrganizerOrAdmin = "OrganizerOrAdmin";
    public const string ManageFamily = "ManageFamily";
    public const string LoginRateLimit = "login";
    public const string CookieOnly = "CookieOnly";
}

/// <summary>Scopes for per-user MCP access tokens (ADR-005, Issue #70).</summary>
internal static class TokenScopes
{
    public const string ReadOnly = "read_only";
    public const string ReadWrite = "read_write";

    public static bool IsValid(string? scope) => scope is ReadOnly or ReadWrite;
}

/// <summary>Claims stored in the session cookie or bearer token principal.</summary>
internal static class AuthClaims
{
    public const string SecurityStamp = "unicircle:security_stamp";
    public const string TokenId = "token_id";
    public const string TokenScope = "token_scope";

    /// <summary>
    /// Builds the signed-in principal. The identity's authentication type is the cookie
    /// scheme, which the CSRF check and cookie-only guard use to tell cookie sessions from bearer tokens.
    /// </summary>
    public static ClaimsPrincipal CreatePrincipal(Guid userId, string email, string role, string securityStamp) =>
        new(new ClaimsIdentity(
            [
                new Claim(ClaimTypes.NameIdentifier, userId.ToString()),
                new Claim(ClaimTypes.Email, email),
                new Claim(ClaimTypes.Role, role),
                new Claim(SecurityStamp, securityStamp),
            ],
            CookieAuthenticationDefaults.AuthenticationScheme));

    /// <summary>
    /// Builds a principal authenticated by a per-user bearer access token (ADR-004, ADR-005).
    /// </summary>
    public static ClaimsPrincipal CreateBearerPrincipal(
        Guid userId, string email, string role, Guid tokenId, string scope) =>
        new(new ClaimsIdentity(
            [
                new Claim(ClaimTypes.NameIdentifier, userId.ToString()),
                new Claim(ClaimTypes.Email, email),
                new Claim(ClaimTypes.Role, role),
                new Claim(TokenId, tokenId.ToString()),
                new Claim(TokenScope, scope),
            ],
            ApiTokenAuthHandler.SchemeName));

    public static Guid? UserId(this ClaimsPrincipal user) =>
        Guid.TryParse(user.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : null;

    public static Guid? CurrentTokenId(this ClaimsPrincipal user) =>
        Guid.TryParse(user.FindFirstValue(TokenId), out var id) ? id : null;
}
