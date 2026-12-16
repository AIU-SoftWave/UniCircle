using UniCircle.Api.Http;

namespace UniCircle.Api.Auth;

/// <summary>POST /api/auth/login body.</summary>
internal sealed record LoginRequest(string? Email, string? Password);

/// <summary>Input limits and lockout settings for sign-in (ADR-004 §6, SRS §5.2).</summary>
internal static class LoginRules
{
    public const int MaxEmailLength = 254;
    // Hashing cost grows with input length; a cap stops very large passwords being used for DoS.
    public const int MaxPasswordLength = 256;
    public const int MaxFailedAttempts = 5;
    public static readonly TimeSpan LockoutDuration = TimeSpan.FromMinutes(15);

    // Per client IP, on top of the per-account lockout.
    public const int RateLimitPermits = 10;
    public static readonly TimeSpan RateLimitWindow = TimeSpan.FromMinutes(1);

    public static List<FieldError> Validate(LoginRequest? req)
    {
        var errors = new List<FieldError>();
        if (req is null)
        {
            errors.Add(new FieldError("body", "A JSON request body is required."));
            return errors;
        }

        var email = req.Email?.Trim();
        if (string.IsNullOrEmpty(email))
            errors.Add(new FieldError("email", "Required."));
        else if (email.Length > MaxEmailLength || !email.Contains('@'))
            errors.Add(new FieldError("email", "Must be a valid e-mail address."));

        if (string.IsNullOrEmpty(req.Password))
            errors.Add(new FieldError("password", "Required."));
        else if (req.Password.Length > MaxPasswordLength)
            errors.Add(new FieldError("password", $"Must be at most {MaxPasswordLength} characters."));

        return errors;
    }

    public static string NormalizeEmail(string email) => email.Trim().ToLowerInvariant();

    public static bool IsLockedOut(DateTime? lockoutUntilUtc, DateTimeOffset now) =>
        lockoutUntilUtc is not null && lockoutUntilUtc.Value > now.UtcDateTime;
}
