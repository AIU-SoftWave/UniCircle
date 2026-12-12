namespace UniCircle.Api.Activities;

/// <summary>POST /api/activities body (SRS §5.1). Fields are nullable so missing values can be reported.</summary>
internal sealed record CreateActivityRequest(
    Guid? StudentFamilyId,
    string? Title,
    DateTimeOffset? StartsAt,
    DateTimeOffset? EndsAt,
    string? Venue,
    int? SeatCapacity);

internal sealed record ActivityResponse(
    Guid Id,
    Guid StudentFamilyId,
    string Title,
    DateTime StartsAt,
    DateTime EndsAt,
    string Venue,
    int SeatCapacity,
    int RegisteredCount,
    string Status);

internal sealed record StudentFamilyResponse(Guid Id, string Name, string Category);

internal sealed record Page<T>(IReadOnlyList<T> Items, int Limit, int Offset, long Total);
