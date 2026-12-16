using System.Security.Cryptography;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Options;

namespace UniCircle.Api.Auth;

/// <summary>
/// Password hashing with ASP.NET Core Identity's <see cref="PasswordHasher{TUser}"/>
/// (V3 format: salted PBKDF2-HMAC-SHA512), raised to OWASP's 210,000 iterations (ADR-004).
/// </summary>
internal sealed class PasswordService
{
    public const int IterationCount = 210_000;

    private readonly PasswordHasher<PasswordService> _hasher;
    private readonly Lazy<string> _dummyHash;

    public PasswordService()
    {
        _hasher = new PasswordHasher<PasswordService>(Options.Create(new PasswordHasherOptions
        {
            CompatibilityMode = PasswordHasherCompatibilityMode.IdentityV3,
            IterationCount = IterationCount,
        }));
        _dummyHash = new Lazy<string>(() => Hash(Convert.ToBase64String(RandomNumberGenerator.GetBytes(32))));
    }

    public string Hash(string password) => _hasher.HashPassword(this, password);

    public PasswordVerificationResult Verify(string? hash, string password)
    {
        if (string.IsNullOrEmpty(hash))
        {
            // Same work as a real check, so response time does not reveal unknown accounts.
            _hasher.VerifyHashedPassword(this, _dummyHash.Value, password);
            return PasswordVerificationResult.Failed;
        }
        try
        {
            return _hasher.VerifyHashedPassword(this, hash, password);
        }
        catch (FormatException)
        {
            return PasswordVerificationResult.Failed; // corrupt stored hash: treat as a wrong password
        }
    }
}
