using System.Security.Claims;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Authorization.Policy;
using Microsoft.AspNetCore.DataProtection;
using UniCircle.Api.Http;

namespace UniCircle.Api.Auth;

/// <summary>Marks an endpoint that does not need the CSRF header (sign-in only).</summary>
internal sealed class CsrfExemptAttribute : Attribute;

/// <summary>
/// Marks a mutating endpoint that a <c>read_only</c> bearer token may call (self-revocation
/// via <c>POST /api/auth/logout</c>, ADR-004).
/// </summary>
internal sealed class AllowReadOnlyBearerAttribute : Attribute;

/// <summary>
/// Wires ADR-004 option A: cookie sessions for the SPA, role policies plus resource-based
/// ownership checks, CSRF header on mutating cookie requests, login rate limiting, and
/// Data Protection keys on a persistent path. Bearer tokens for MCP plug into the
/// <see cref="DefaultScheme"/> selector in Issue #70.
/// </summary>
internal static class AuthSetup
{
    public const string DefaultScheme = "UniCircle";
    public const string CsrfHeaderName = "X-CSRF-TOKEN";
    public static readonly TimeSpan SessionLifetime = TimeSpan.FromHours(8);

    public static void AddUniCircleAuth(this WebApplicationBuilder builder)
    {
        var config = builder.Configuration;
        var services = builder.Services;

        // Secure cookies need HTTPS (Caddy, ADR-000). AUTH_COOKIE_SECURE=false is only for local http demos.
        var secure = !string.Equals(config["AUTH_COOKIE_SECURE"], "false", StringComparison.OrdinalIgnoreCase);
        var prefix = secure ? "__Host-" : "";
        var securePolicy = secure ? CookieSecurePolicy.Always : CookieSecurePolicy.SameAsRequest;

        // Cookies and CSRF tokens are encrypted with these keys. Keep them outside the container
        // (DATA_PROTECTION_KEYS_DIR on a volume) so recreating the API does not sign everyone out.
        var dataProtection = services.AddDataProtection().SetApplicationName("UniCircle");
        if (config["DATA_PROTECTION_KEYS_DIR"] is { Length: > 0 } keysDir)
            dataProtection.PersistKeysToFileSystem(new DirectoryInfo(keysDir));

        services.AddSingleton(TimeProvider.System);
        services.AddSingleton<PasswordService>();

        services.AddAuthentication(DefaultScheme)
            .AddPolicyScheme(DefaultScheme, "Cookie session or Bearer API token", o =>
                o.ForwardDefaultSelector = ctx =>
                {
                    var auth = ctx.Request.Headers.Authorization.ToString();
                    return auth.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)
                        ? ApiTokenAuthHandler.SchemeName
                        : CookieAuthenticationDefaults.AuthenticationScheme;
                })
            .AddScheme<AuthenticationSchemeOptions, ApiTokenAuthHandler>(
                ApiTokenAuthHandler.SchemeName, _ => { })
            .AddCookie(o =>
            {
                o.Cookie.Name = prefix + "unicircle-session";
                o.Cookie.HttpOnly = true;
                o.Cookie.SameSite = SameSiteMode.Strict;
                o.Cookie.SecurePolicy = securePolicy;
                o.Cookie.Path = "/";
                o.ExpireTimeSpan = SessionLifetime;
                o.SlidingExpiration = true;
                // An API answers with status codes; it never redirects to a login page.
                o.Events.OnRedirectToLogin = c => SetStatus(c.Response, StatusCodes.Status401Unauthorized);
                o.Events.OnRedirectToAccessDenied = c => SetStatus(c.Response, StatusCodes.Status403Forbidden);
                o.Events.OnValidatePrincipal = SessionValidator.ValidateAsync;
            });

        services.AddAntiforgery(o =>
        {
            o.HeaderName = CsrfHeaderName;
            o.Cookie.Name = prefix + "unicircle-csrf";
            o.Cookie.HttpOnly = true;
            o.Cookie.SameSite = SameSiteMode.Strict;
            o.Cookie.SecurePolicy = securePolicy;
            o.Cookie.Path = "/";
        });

        services.AddSingleton<IAuthorizationHandler, FamilyOwnerHandler>();
        services.AddSingleton<IAuthorizationMiddlewareResultHandler, ApiAuthorizationResultHandler>();
        services.AddAuthorizationBuilder()
            // Every endpoint needs a signed-in user unless it is marked AllowAnonymous (SRS §5).
            .SetFallbackPolicy(new AuthorizationPolicyBuilder().RequireAuthenticatedUser().Build())
            .AddPolicy(AuthPolicies.Student, p => p.RequireRole(Roles.Student))
            .AddPolicy(AuthPolicies.OrganizerOrAdmin, p => p.RequireRole(Roles.Organizer, Roles.Admin))
            .AddPolicy(AuthPolicies.ManageFamily, p => p.AddRequirements(new FamilyOwnerRequirement()))
            .AddPolicy(AuthPolicies.CookieOnly, p => p
                .RequireAuthenticatedUser()
                .RequireAssertion(ctx =>
                    ctx.User.Identity?.AuthenticationType == CookieAuthenticationDefaults.AuthenticationScheme));

        services.AddRateLimiter(o =>
        {
            o.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
            o.AddPolicy(AuthPolicies.LoginRateLimit, http => RateLimitPartition.GetFixedWindowLimiter(
                http.Connection.RemoteIpAddress?.ToString() ?? "unknown",
                _ => new FixedWindowRateLimiterOptions
                {
                    PermitLimit = LoginRules.RateLimitPermits,
                    Window = LoginRules.RateLimitWindow,
                    QueueLimit = 0,
                }));
        });
    }

    public static void UseUniCircleAuth(this WebApplication app)
    {
        app.UseRateLimiter();
        app.UseAuthentication();
        app.UseAuthorization();
        app.Use(EnforceBearerTokenScopeAsync);
        app.Use(RequireCsrfTokenAsync);
    }

    /// <summary>
    /// Enforces least-privilege scopes on Bearer API tokens (ADR-005, Issue #70): a
    /// <c>read_only</c> token may only invoke safe HTTP methods (plus self-revocation via
    /// <c>POST /api/auth/logout</c>). Runs after authorization so 401 and cookie-only 403 come first.
    /// </summary>
    private static async Task EnforceBearerTokenScopeAsync(HttpContext context, RequestDelegate next)
    {
        if (context.User.Identity is { IsAuthenticated: true, AuthenticationType: ApiTokenAuthHandler.SchemeName })
        {
            var method = context.Request.Method;
            var safe = HttpMethods.IsGet(method) || HttpMethods.IsHead(method)
                       || HttpMethods.IsOptions(method) || HttpMethods.IsTrace(method);
            var scope = context.User.FindFirstValue(AuthClaims.TokenScope);
            if (!safe
                && scope != TokenScopes.ReadWrite
                && context.GetEndpoint()?.Metadata.GetMetadata<AllowReadOnlyBearerAttribute>() is null)
            {
                await ApiErrors.Forbidden("INSUFFICIENT_TOKEN_SCOPE",
                    "This access token has read_only scope and cannot perform write operations.")
                    .ExecuteAsync(context);
                return;
            }
        }
        await next(context);
    }

    /// <summary>
    /// Mutating requests made with the session cookie must echo the CSRF token in
    /// <see cref="CsrfHeaderName"/> (ADR-004). Bearer-token requests carry no ambient
    /// credential, so they are not checked. Runs after authorization, so 401/403 come first.
    /// </summary>
    private static async Task RequireCsrfTokenAsync(HttpContext context, RequestDelegate next)
    {
        var method = context.Request.Method;
        var safe = HttpMethods.IsGet(method) || HttpMethods.IsHead(method)
                   || HttpMethods.IsOptions(method) || HttpMethods.IsTrace(method);
        if (!safe
            && context.User.Identity is { IsAuthenticated: true, AuthenticationType: CookieAuthenticationDefaults.AuthenticationScheme }
            && context.GetEndpoint()?.Metadata.GetMetadata<CsrfExemptAttribute>() is null
            && !await context.RequestServices.GetRequiredService<IAntiforgery>().IsRequestValidAsync(context))
        {
            await ApiErrors.Forbidden("CSRF_TOKEN_INVALID",
                $"Send the token from GET /api/auth/csrf in the {CsrfHeaderName} header.").ExecuteAsync(context);
            return;
        }
        await next(context);
    }

    private static Task SetStatus(HttpResponse response, int status)
    {
        response.StatusCode = status;
        return Task.CompletedTask;
    }
}

/// <summary>Turns authorization failures into the SRS §5.3 error envelope (401 / 403).</summary>
internal sealed class ApiAuthorizationResultHandler : IAuthorizationMiddlewareResultHandler
{
    private readonly AuthorizationMiddlewareResultHandler _default = new();

    public Task HandleAsync(
        RequestDelegate next, HttpContext context, AuthorizationPolicy policy, PolicyAuthorizationResult authorizeResult)
    {
        if (authorizeResult.Challenged)
            return ApiErrors.Unauthenticated().ExecuteAsync(context);
        if (authorizeResult.Forbidden)
            return ApiErrors.Forbidden().ExecuteAsync(context);
        return _default.HandleAsync(next, context, policy, authorizeResult);
    }
}
