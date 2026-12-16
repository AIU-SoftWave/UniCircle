using Microsoft.AspNetCore.Authorization;

namespace UniCircle.Api.Auth;

/// <summary>A student family and its lead organizer (<c>student_families.organizer_id</c>).</summary>
internal sealed record FamilyResource(Guid FamilyId, Guid OrganizerId);

internal sealed class FamilyOwnerRequirement : IAuthorizationRequirement;

/// <summary>
/// Resource-based check from SRS §5.2: an organizer manages only the families they lead;
/// an admin manages every family. Students never pass.
/// </summary>
internal sealed class FamilyOwnerHandler : AuthorizationHandler<FamilyOwnerRequirement, FamilyResource>
{
    protected override Task HandleRequirementAsync(
        AuthorizationHandlerContext context, FamilyOwnerRequirement requirement, FamilyResource resource)
    {
        var user = context.User;
        if (user.IsInRole(Roles.Admin)
            || (user.IsInRole(Roles.Organizer) && user.UserId() == resource.OrganizerId))
        {
            context.Succeed(requirement);
        }
        return Task.CompletedTask;
    }
}
