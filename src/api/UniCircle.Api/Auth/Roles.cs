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

/// <summary>Authorization policy names (ADR-004 §6).</summary>
internal static class AuthPolicies
{
    public const string Student = "Student";
    public const string OrganizerOrAdmin = "OrganizerOrAdmin";
    public const string ManageFamily = "ManageFamily";
    public const string LoginRateLimit = "login";
}

/// <summary>Claims stored in the session cookie.</summary>
internal static class AuthClaims
{
    public const string SecurityStamp = "unicircle:security_stamp";

    /// <summary>
    /// Builds the signed-in principal. The identity's authentication type is the cookie
    /// scheme, which the CSRF check uses to tell cookie sessions from bearer tokens.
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

    public static Guid? UserId(this ClaimsPrincipal user) =>
        Guid.TryParse(user.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : null;
}
