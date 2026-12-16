namespace UniCircle.Api.Activities;

/// <summary>Values of <c>activities.status</c> (SRS §4.1).</summary>
internal static class ActivityStatuses
{
    public const string Draft = "draft";
    public const string Published = "published";
    public const string Archived = "archived";
}

/// <summary>POST /api/activities body (SRS §5.1). Fields are nullable so missing values can be reported.</summary>
internal sealed record CreateActivityRequest(
    Guid? StudentFamilyId,
    string? Title,
    DateTimeOffset? StartsAt,
    DateTimeOffset? EndsAt,
    string? Venue,
    int? SeatCapacity);

/// <summary>PATCH /api/activities/{id} body (FR-02, FR-11). Any omitted field keeps its current value.</summary>
internal sealed record UpdateActivityRequest(
    string? Title,
    DateTimeOffset? StartsAt,
    DateTimeOffset? EndsAt,
    string? Venue,
    int? SeatCapacity,
    string? Status);

internal sealed record ActivityResponse(
    Guid Id,
    Guid StudentFamilyId,
    string Title,
    DateTime StartsAt,
    DateTime EndsAt,
    string Venue,
    int SeatCapacity,
    int RegisteredCount,
    string Status)
{
    public int RemainingSeats => Math.Max(0, SeatCapacity - RegisteredCount);
}

internal sealed record StudentFamilyResponse(Guid Id, Guid OrganizerId, string Name, string Category);

internal sealed record Page<T>(IReadOnlyList<T> Items, int Limit, int Offset, long Total);
