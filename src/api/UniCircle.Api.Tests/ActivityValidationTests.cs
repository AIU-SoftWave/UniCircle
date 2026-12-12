using UniCircle.Api.Activities;
using Xunit;

namespace UniCircle.Api.Tests;

public class ActivityValidationTests
{
    private static readonly DateTimeOffset Start = new(2026, 12, 20, 9, 0, 0, TimeSpan.Zero);

    private static CreateActivityRequest Valid() => new(
        Guid.NewGuid(), "Synthetic Hackathon Event", Start, Start.AddHours(8), "Campus Hall A", 100);

    private static IEnumerable<string> Fields(CreateActivityRequest? req) =>
        ActivityValidation.ValidateCreate(req).Select(e => e.Field);

    [Fact]
    public void Valid_request_has_no_errors() => Assert.Empty(Fields(Valid()));

    [Fact]
    public void Missing_body_is_rejected() => Assert.Equal(["body"], Fields(null));

    [Fact]
    public void All_missing_fields_are_reported()
    {
        var fields = Fields(new CreateActivityRequest(null, null, null, null, null, null)).ToHashSet();
        Assert.Equal(
            new HashSet<string> { "student_family_id", "title", "venue", "starts_at", "ends_at", "seat_capacity" },
            fields);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-5)]
    [InlineData(ActivityValidation.MaxSeatCapacity + 1)]
    public void Seat_capacity_out_of_range_is_rejected(int capacity) =>
        Assert.Equal(["seat_capacity"], Fields(Valid() with { SeatCapacity = capacity }));

    [Fact]
    public void Ends_at_must_be_after_starts_at()
    {
        Assert.Equal(["ends_at"], Fields(Valid() with { EndsAt = Start }));
        Assert.Equal(["ends_at"], Fields(Valid() with { EndsAt = Start.AddMinutes(-1) }));
    }

    [Fact]
    public void Blank_or_too_long_text_is_rejected()
    {
        Assert.Equal(["title"], Fields(Valid() with { Title = "   " }));
        Assert.Equal(["venue"], Fields(Valid() with { Venue = new string('x', ActivityValidation.MaxVenueLength + 1) }));
    }

    [Fact]
    public void Empty_family_id_is_rejected() =>
        Assert.Equal(["student_family_id"], Fields(Valid() with { StudentFamilyId = Guid.Empty }));

    [Theory]
    [InlineData(0, 0)]
    [InlineData(ActivityValidation.MaxLimit + 1, 0)]
    [InlineData(10, -1)]
    public void List_paging_out_of_range_is_rejected(int limit, int offset) =>
        Assert.Single(ActivityValidation.ValidateList(null, null, limit, offset));

    [Fact]
    public void List_to_before_from_is_rejected() =>
        Assert.Equal("to", Assert.Single(ActivityValidation.ValidateList(Start, Start.AddDays(-1), null, null)).Field);
}
