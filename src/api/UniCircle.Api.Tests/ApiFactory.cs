using System.Security.Claims;
using System.Text.Encodings.Web;
using System.Text.Json;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using UniCircle.Api.Attachments;
using UniCircle.Api.Auth;
using UniCircle.Api.Database;
using UniCircle.Api.Rosters;
using UniCircle.Api.Storage;

namespace UniCircle.Api.Tests;

/// <summary>
/// Runs the real API pipeline in memory without a database: startup migration is removed,
/// and tests that need a signed-in user send <c>X-Test-User: role[:guid]</c>. The test
/// identity is built like a real cookie session (same claims and authentication type), so
/// role policies, ownership and the CSRF check behave as they do in production.
/// Only checks that fail before any database call are tested here.
/// </summary>
public class ApiFactory : WebApplicationFactory<Program>
{
    public const string TestUserHeader = "X-Test-User";

    internal FakeObjectStorage ObjectStorage { get; } = new();

    internal InMemoryAttachmentStore AttachmentStore { get; } = new();

    internal InMemoryRosterStore RosterStore { get; } = new();

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseSetting("DB_HOST", "db.invalid");
        builder.UseSetting("DB_NAME", "unused");
        builder.UseSetting("DB_USER", "unused");
        builder.UseSetting("DB_PASSWORD", "unused");
        builder.UseSetting("AUTH_COOKIE_SECURE", "false");
        builder.UseSetting("S3_BUCKET", "unicircle-test-placeholder");

        builder.ConfigureTestServices(services =>
        {
            var startup = services.Single(d => d.ImplementationType == typeof(DatabaseStartup));
            services.Remove(startup);

            // Tests never contact AWS or PostgreSQL.
            services.RemoveAll<IObjectStorage>();
            services.AddSingleton<IObjectStorage>(ObjectStorage);
            services.RemoveAll<IAttachmentStore>();
            services.AddSingleton<IAttachmentStore>(AttachmentStore);
            services.RemoveAll<IRosterStore>();
            services.AddSingleton<IRosterStore>(RosterStore);

            services.AddAuthentication().AddScheme<AuthenticationSchemeOptions, TestAuthHandler>(
                TestAuthHandler.SchemeName, _ => { });
            services.PostConfigure<PolicySchemeOptions>(AuthSetup.DefaultScheme, o =>
            {
                var real = o.ForwardDefaultSelector!;
                o.ForwardDefaultSelector = ctx =>
                    ctx.Request.Headers.ContainsKey(TestUserHeader) ? TestAuthHandler.SchemeName : real(ctx);
            });
        });
    }

    public HttpClient ClientAs(string? role, Guid? userId = null)
    {
        var client = CreateClient();
        if (role is not null)
            client.DefaultRequestHeaders.Add(TestUserHeader, $"{role}:{userId ?? Guid.NewGuid()}");
        return client;
    }

    /// <summary>
    /// Test identities use the cookie authentication type, so mutating requests must carry
    /// a valid antiforgery token just like browser sessions (ADR-004).
    /// </summary>
    public async Task<HttpClient> MutatingClientAsAsync(string? role, Guid? userId = null)
    {
        var client = ClientAs(role, userId);
        var response = await client.GetAsync("/api/auth/csrf");
        response.EnsureSuccessStatusCode();
        using var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        var token = json.RootElement.GetProperty("csrf_token").GetString();
        client.DefaultRequestHeaders.Add(AuthSetup.CsrfHeaderName, token);
        return client;
    }
}

internal sealed class TestAuthHandler(
    IOptionsMonitor<AuthenticationSchemeOptions> options, ILoggerFactory logger, UrlEncoder encoder)
    : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
{
    public const string SchemeName = "Test";

    protected override Task<AuthenticateResult> HandleAuthenticateAsync()
    {
        var value = Request.Headers[ApiFactory.TestUserHeader].ToString().Split(':');
        var principal = AuthClaims.CreatePrincipal(
            Guid.Parse(value[1]), $"{value[0]}1@example.test", value[0], "test-stamp");
        return Task.FromResult(AuthenticateResult.Success(new AuthenticationTicket(principal, SchemeName)));
    }
}
