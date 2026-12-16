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

    private static IEnumerable<string> UpdateFields(UpdateActivityRequest? req) =>
        ActivityValidation.ValidateUpdate(req).Select(e => e.Field);

    [Fact]
    public void Update_missing_or_empty_body_is_rejected()
    {
        Assert.Equal(["body"], UpdateFields(null));
        Assert.Equal(["body"], UpdateFields(new UpdateActivityRequest(null, null, null, null, null, null)));
    }

    [Fact]
    public void Update_valid_partial_fields_have_no_errors()
    {
        Assert.Empty(UpdateFields(new UpdateActivityRequest("Updated Title", null, null, null, null, null)));
        Assert.Empty(UpdateFields(new UpdateActivityRequest(null, null, null, null, 50, ActivityStatuses.Archived)));
        Assert.Empty(UpdateFields(new UpdateActivityRequest(null, Start, Start.AddHours(2), "Hall B", null, ActivityStatuses.Published)));
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-1)]
    [InlineData(ActivityValidation.MaxSeatCapacity + 1)]
    public void Update_seat_capacity_out_of_range_is_rejected(int capacity) =>
        Assert.Equal(["seat_capacity"], UpdateFields(new UpdateActivityRequest(null, null, null, null, capacity, null)));

    [Fact]
    public void Update_invalid_schedule_text_or_status_is_rejected()
    {
        Assert.Equal(["ends_at"], UpdateFields(new UpdateActivityRequest(null, Start, Start, null, null, null)));
        Assert.Equal(["title"], UpdateFields(new UpdateActivityRequest("   ", null, null, null, null, null)));
        Assert.Equal(["venue"], UpdateFields(new UpdateActivityRequest(null, null, null, new string('v', ActivityValidation.MaxVenueLength + 1), null, null)));
        Assert.Equal(["status"], UpdateFields(new UpdateActivityRequest(null, null, null, null, null, "draft")));
        Assert.Equal(["status"], UpdateFields(new UpdateActivityRequest(null, null, null, null, null, "deleted")));
    }
}
