using System.Globalization;
using System.Text;

namespace UniCircle.Api.Rosters;

internal sealed record RosterAttendee(
    Guid RegistrationId,
    string StudentEmail,
    DateTime RegisteredAtUtc,
    string Status);

/// <summary>
/// Builds RFC 4180 CSV rosters with spreadsheet formula-injection neutralisation
/// (Issue #51, SRS §4.2).
/// </summary>
internal static class RosterCsvBuilder
{
    public const string ContentType = "text/csv";
    public const string RosterKind = "roster";
    public const string Header = "registration_id,student_email,registered_at,status";

    public static string ObjectKey(Guid activityId) =>
        $"activities/{activityId:D}/rosters/{Guid.NewGuid():D}.csv";

    public static string Build(IEnumerable<RosterAttendee> attendees)
    {
        var sb = new StringBuilder();
        sb.Append(Header).Append('\n');
        foreach (var row in attendees)
        {
            var registeredAt = DateTime.SpecifyKind(row.RegisteredAtUtc, DateTimeKind.Utc)
                .ToString("O", CultureInfo.InvariantCulture);
            sb.Append(EscapeCell(row.RegistrationId.ToString("D")))
                .Append(',')
                .Append(EscapeCell(row.StudentEmail))
                .Append(',')
                .Append(EscapeCell(registeredAt))
                .Append(',')
                .Append(EscapeCell(row.Status))
                .Append('\n');
        }
        return sb.ToString();
    }

    public static string EscapeCell(string value)
    {
        if (value.Length > 0 && value[0] is '=' or '+' or '-' or '@' or '\t' or '\r')
            value = "'" + value;

        if (value.Contains(',') || value.Contains('"') || value.Contains('\n') || value.Contains('\r'))
            return $"\"{value.Replace("\"", "\"\"", StringComparison.Ordinal)}\"";

        return value;
    }
}
