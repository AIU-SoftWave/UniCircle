namespace UniCircle.Api.Registrations;

/// <summary>Response for <c>POST /api/activities/{activityId}/registrations</c> (SRS §5.1).</summary>
internal sealed record RegistrationCreatedResponse(Guid RegistrationId, Guid ActivityId, string Status);

/// <summary>Activity summary embedded in the student's registration list.</summary>
internal sealed record RegistrationActivityResponse(
    Guid Id,
    Guid StudentFamilyId,
    string Title,
    DateTime StartsAt,
    DateTime EndsAt,
    string Venue,
    int SeatCapacity,
    string Status);

/// <summary>One row of <c>GET /api/users/me/registrations</c>.</summary>
internal sealed record RegistrationItemResponse(
    Guid RegistrationId,
    string Status,
    DateTime RegisteredAt,
    DateTime? CancelledAt,
    RegistrationActivityResponse Activity);
