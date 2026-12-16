using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.DependencyInjection;
using UniCircle.Api.Auth;
using UniCircle.Api.Database;
using Xunit;

namespace UniCircle.Api.Tests;

public class FamilyOwnershipTests
{
    private static readonly Guid OwnerId = Guid.NewGuid();
    private static readonly FamilyResource Family = new(Guid.NewGuid(), OwnerId);

    private static async Task<bool> CanManage(string role, Guid userId)
    {
        var services = new ServiceCollection()
            .AddLogging()
            .AddSingleton<IAuthorizationHandler, FamilyOwnerHandler>();
        services.AddAuthorizationBuilder()
            .AddPolicy(AuthPolicies.ManageFamily, p => p.AddRequirements(new FamilyOwnerRequirement()));
        var authz = services.BuildServiceProvider().GetRequiredService<IAuthorizationService>();
        var user = AuthClaims.CreatePrincipal(userId, "user@example.test", role, "stamp");
        return (await authz.AuthorizeAsync(user, Family, AuthPolicies.ManageFamily)).Succeeded;
    }

    [Fact]
    public async Task Lead_organizer_can_manage_own_family() => Assert.True(await CanManage(Roles.Organizer, OwnerId));

    [Fact]
    public async Task Other_organizer_cannot_manage_family() =>
        Assert.False(await CanManage(Roles.Organizer, Guid.NewGuid()));

    [Fact]
    public async Task Admin_bypasses_ownership() => Assert.True(await CanManage(Roles.Admin, Guid.NewGuid()));

    [Fact]
    public async Task Student_cannot_manage_family_even_with_matching_id() =>
        Assert.False(await CanManage(Roles.Student, OwnerId));
}

public class LoginRulesTests
{
    private static IEnumerable<string> Fields(LoginRequest? req) => LoginRules.Validate(req).Select(e => e.Field);

    [Fact]
    public void Valid_request_has_no_errors() =>
        Assert.Empty(Fields(new LoginRequest("student1@example.test", "some-password")));

    [Fact]
    public void Missing_body_is_rejected() => Assert.Equal(["body"], Fields(null));

    [Fact]
    public void Missing_fields_are_reported() =>
        Assert.Equal(["email", "password"], Fields(new LoginRequest("  ", "")));

    [Fact]
    public void Too_long_or_malformed_input_is_rejected()
    {
        Assert.Equal(["email"], Fields(new LoginRequest("not-an-email", "x")));
        Assert.Equal(["password"], Fields(new LoginRequest("a@example.test", new string('x', LoginRules.MaxPasswordLength + 1))));
    }

    [Fact]
    public void Email_is_normalized() =>
        Assert.Equal("student1@example.test", LoginRules.NormalizeEmail("  Student1@Example.TEST "));

    [Fact]
    public void Lockout_applies_only_until_its_end()
    {
        var now = DateTimeOffset.UtcNow;
        Assert.False(LoginRules.IsLockedOut(null, now));
        Assert.True(LoginRules.IsLockedOut(now.UtcDateTime.AddMinutes(1), now));
        Assert.False(LoginRules.IsLockedOut(now.UtcDateTime.AddSeconds(-1), now));
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("short")]
    public void Weak_seed_password_is_refused(string? password) =>
        Assert.Throws<InvalidOperationException>(() => SampleData.ValidatePassword(password));
}

public class PasswordServiceTests
{
    private static readonly PasswordService Passwords = new();

    [Fact]
    public void Hash_verifies_and_uses_v3_with_210k_iterations()
    {
        var hash = Passwords.Hash("synthetic-password-1");
        var bytes = Convert.FromBase64String(hash);

        Assert.Equal(0x01, bytes[0]); // Identity V3 format marker
        var iterations = (bytes[5] << 24) | (bytes[6] << 16) | (bytes[7] << 8) | bytes[8];
        Assert.Equal(PasswordService.IterationCount, iterations);
        Assert.Equal(PasswordVerificationResult.Success, Passwords.Verify(hash, "synthetic-password-1"));
        Assert.Equal(PasswordVerificationResult.Failed, Passwords.Verify(hash, "wrong-password"));
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("not-base64!")]
    public void Missing_or_corrupt_hash_fails(string? hash) =>
        Assert.Equal(PasswordVerificationResult.Failed, Passwords.Verify(hash, "anything"));
}

public class SessionValidatorTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 16, 12, 0, 0, TimeSpan.Zero);
    private static readonly Guid UserId = Guid.NewGuid();
    private static readonly ClaimsPrincipal Principal =
        AuthClaims.CreatePrincipal(UserId, "organizer1@example.test", Roles.Organizer, "stamp-1");

    private static SessionUser Current(string role = Roles.Organizer, string stamp = "stamp-1", DateTime? lockout = null) =>
        new("organizer1@example.test", role, stamp, lockout);

    [Fact]
    public void Revalidation_is_due_after_interval_or_without_timestamp()
    {
        Assert.True(SessionValidator.IsDue(null, Now));
        Assert.True(SessionValidator.IsDue("garbage", Now));
        Assert.False(SessionValidator.IsDue(Now.AddMinutes(-4).ToString("O"), Now));
        Assert.True(SessionValidator.IsDue(Now.Add(-SessionValidator.Interval).ToString("O"), Now));
        Assert.True(SessionValidator.IsDue(Now.AddHours(1).ToString("O"), Now));
    }

    [Fact]
    public void Unchanged_user_is_kept() =>
        Assert.Equal(SessionDecision.Keep, SessionValidator.Decide(Principal, Current(), Now));

    [Fact]
    public void Role_change_refreshes_the_session() =>
        Assert.Equal(SessionDecision.Refresh, SessionValidator.Decide(Principal, Current(role: Roles.Student), Now));

    [Fact]
    public void Deleted_user_changed_stamp_or_lockout_is_rejected()
    {
        Assert.Equal(SessionDecision.Reject, SessionValidator.Decide(Principal, null, Now));
        Assert.Equal(SessionDecision.Reject, SessionValidator.Decide(Principal, Current(stamp: "stamp-2"), Now));
        Assert.Equal(SessionDecision.Reject,
            SessionValidator.Decide(Principal, Current(lockout: Now.UtcDateTime.AddMinutes(10)), Now));
    }
}
