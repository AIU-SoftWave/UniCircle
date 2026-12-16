using UniCircle.Api.Rosters;
using Xunit;

namespace UniCircle.Api.Tests;

public class RosterCsvBuilderTests
{
    [Theory]
    [InlineData("student1@example.test", "student1@example.test")]
    [InlineData("", "")]
    [InlineData("a,b", "\"a,b\"")]
    [InlineData("a\"b", "\"a\"\"b\"")]
    [InlineData("line1\nline2", "\"line1\nline2\"")]
    [InlineData("line1\r\nline2", "\"line1\r\nline2\"")]
    [InlineData("=1+1", "'=1+1")]
    [InlineData("+1+1", "'+1+1")]
    [InlineData("-1+1", "'-1+1")]
    [InlineData("@SUM(A1:A2)", "'@SUM(A1:A2)")]
    [InlineData("\t=cmd", "'\t=cmd")]
    [InlineData("\r=cmd", "\"'\r=cmd\"")]
    [InlineData("=HYPERLINK(\"http://example.test\",\"click\")", "\"'=HYPERLINK(\"\"http://example.test\"\",\"\"click\"\")\"")]
    public void EscapeCell_escapes_csv_specials_and_neutralises_formulas(string input, string expected)
    {
        Assert.Equal(expected, RosterCsvBuilder.EscapeCell(input));
    }

    [Fact]
    public void Build_returns_header_only_for_empty_roster()
    {
        var csv = RosterCsvBuilder.Build([]);
        Assert.Equal("registration_id,student_email,registered_at,status\n", csv);
    }

    [Fact]
    public void Build_formats_attendee_rows_with_iso_8601_utc_timestamps()
    {
        var regId = Guid.Parse("11111111-1111-4111-8111-111111111111");
        var timestamp = new DateTime(2026, 12, 16, 14, 30, 0, DateTimeKind.Utc);

        var csv = RosterCsvBuilder.Build([
            new RosterAttendee(regId, "student1@example.test", timestamp, "registered"),
        ]);

        var expected =
            "registration_id,student_email,registered_at,status\n" +
            "11111111-1111-4111-8111-111111111111,student1@example.test,2026-12-16T14:30:00.0000000Z,registered\n";
        Assert.Equal(expected, csv);
    }
}
