using System.Globalization;
using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Npgsql;

namespace UniCircle.Api.Auth;

/// <summary>The current database state of a signed-in user.</summary>
internal sealed record SessionUser(string Email, string Role, string SecurityStamp, DateTime? LockoutUntilUtc);

internal enum SessionDecision { Keep, Refresh, Reject }

/// <summary>
/// Re-checks a cookie session against the database every few minutes (ADR-004 §6), so a
/// deleted or locked-out user, a changed password (new security stamp) or a role change
/// takes effect without waiting for the 8-hour cookie to expire.
/// </summary>
internal static class SessionValidator
{
    public static readonly TimeSpan Interval = TimeSpan.FromMinutes(5);
    private const string ValidatedAtKey = ".unicircle.validated_at";

    public static bool IsDue(string? validatedAt, DateTimeOffset now) =>
        !DateTimeOffset.TryParse(validatedAt, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out var at)
        || now - at >= Interval
        || at > now; // a timestamp from the future is not trusted

    public static SessionDecision Decide(ClaimsPrincipal principal, SessionUser? current, DateTimeOffset now)
    {
        if (current is null
            || current.SecurityStamp != principal.FindFirstValue(AuthClaims.SecurityStamp)
            || LoginRules.IsLockedOut(current.LockoutUntilUtc, now))
        {
            return SessionDecision.Reject;
        }
        return principal.IsInRole(current.Role) && principal.FindFirstValue(ClaimTypes.Email) == current.Email
            ? SessionDecision.Keep
            : SessionDecision.Refresh;
    }

    public static void MarkValidated(AuthenticationProperties properties, DateTimeOffset now) =>
        properties.Items[ValidatedAtKey] = now.ToString("O", CultureInfo.InvariantCulture);

    public static async Task ValidateAsync(CookieValidatePrincipalContext context)
    {
        var now = context.HttpContext.RequestServices.GetRequiredService<TimeProvider>().GetUtcNow();
        context.Properties.Items.TryGetValue(ValidatedAtKey, out var validatedAt);
        if (context.Principal is not { } principal || !IsDue(validatedAt, now)) return;

        var userId = principal.UserId();
        var current = userId is null
            ? null
            : await LoadAsync(context.HttpContext.RequestServices.GetRequiredService<NpgsqlDataSource>(),
                userId.Value, context.HttpContext.RequestAborted);

        switch (Decide(principal, current, now))
        {
            case SessionDecision.Reject:
                context.RejectPrincipal();
                await context.HttpContext.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
                return;
            case SessionDecision.Refresh:
                context.ReplacePrincipal(AuthClaims.CreatePrincipal(
                    userId!.Value, current!.Email, current.Role, current.SecurityStamp));
                break;
        }

        MarkValidated(context.Properties, now);
        context.ShouldRenew = true;
    }

    private static async Task<SessionUser?> LoadAsync(NpgsqlDataSource db, Guid userId, CancellationToken ct)
    {
        await using var cmd = db.CreateCommand(
            "SELECT email, role, security_stamp, lockout_until FROM users WHERE id = @id");
        cmd.Parameters.AddWithValue("id", userId);
        await using var reader = await cmd.ExecuteReaderAsync(ct);
        if (!await reader.ReadAsync(ct)) return null;
        return new SessionUser(reader.GetString(0), reader.GetString(1), reader.GetString(2),
            reader.IsDBNull(3) ? null : reader.GetDateTime(3));
    }
}
