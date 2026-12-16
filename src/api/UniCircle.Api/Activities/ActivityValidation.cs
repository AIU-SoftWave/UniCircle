using UniCircle.Api.Http;

namespace UniCircle.Api.Activities;

/// <summary>Server-side input validation for the activity endpoints (SRS §4.1 constraints).</summary>
internal static class ActivityValidation
{
    public const int MaxTitleLength = 200;
    public const int MaxVenueLength = 200;
    public const int MaxSeatCapacity = 10_000;
    public const int DefaultLimit = 20;
    public const int MaxLimit = 100;

    public static List<FieldError> ValidateCreate(CreateActivityRequest? req)
    {
        var errors = new List<FieldError>();
        if (req is null)
        {
            errors.Add(new FieldError("body", "A JSON request body is required."));
            return errors;
        }

        if (req.StudentFamilyId is null || req.StudentFamilyId == Guid.Empty)
            errors.Add(new FieldError("student_family_id", "Required."));

        CheckText(errors, "title", req.Title, MaxTitleLength);
        CheckText(errors, "venue", req.Venue, MaxVenueLength);

        if (req.StartsAt is null) errors.Add(new FieldError("starts_at", "Required (ISO 8601)."));
        if (req.EndsAt is null) errors.Add(new FieldError("ends_at", "Required (ISO 8601)."));
        if (req.StartsAt is not null && req.EndsAt is not null && req.EndsAt <= req.StartsAt)
            errors.Add(new FieldError("ends_at", "Must be after starts_at."));

        if (req.SeatCapacity is null)
            errors.Add(new FieldError("seat_capacity", "Required."));
        else if (req.SeatCapacity is <= 0 or > MaxSeatCapacity)
            errors.Add(new FieldError("seat_capacity", $"Must be between 1 and {MaxSeatCapacity}."));

        return errors;
    }

    public static List<FieldError> ValidateUpdate(UpdateActivityRequest? req)
    {
        var errors = new List<FieldError>();
        if (req is null)
        {
            errors.Add(new FieldError("body", "A JSON request body is required."));
            return errors;
        }

        if (req.Title is null && req.StartsAt is null && req.EndsAt is null
            && req.Venue is null && req.SeatCapacity is null && req.Status is null)
        {
            errors.Add(new FieldError("body", "At least one updatable field is required."));
            return errors;
        }

        if (req.Title is not null)
            CheckText(errors, "title", req.Title, MaxTitleLength);
        if (req.Venue is not null)
            CheckText(errors, "venue", req.Venue, MaxVenueLength);

        if (req.StartsAt is not null && req.EndsAt is not null && req.EndsAt <= req.StartsAt)
            errors.Add(new FieldError("ends_at", "Must be after starts_at."));

        if (req.SeatCapacity is <= 0 or > MaxSeatCapacity)
            errors.Add(new FieldError("seat_capacity", $"Must be between 1 and {MaxSeatCapacity}."));

        if (req.Status is not null
            && req.Status is not (ActivityStatuses.Published or ActivityStatuses.Archived))
        {
            errors.Add(new FieldError("status", "Must be 'published' or 'archived'."));
        }

        return errors;
    }

    public static List<FieldError> ValidateList(DateTimeOffset? from, DateTimeOffset? to, int? limit, int? offset)
    {
        var errors = new List<FieldError>();
        if (from is not null && to is not null && to < from)
            errors.Add(new FieldError("to", "Must not be before from."));
        if (limit is < 1 or > MaxLimit)
            errors.Add(new FieldError("limit", $"Must be between 1 and {MaxLimit}."));
        if (offset is < 0)
            errors.Add(new FieldError("offset", "Must not be negative."));
        return errors;
    }

    private static void CheckText(List<FieldError> errors, string field, string? value, int max)
    {
        if (string.IsNullOrWhiteSpace(value))
            errors.Add(new FieldError(field, "Required."));
        else if (value.Trim().Length > max)
            errors.Add(new FieldError(field, $"Must be at most {max} characters."));
    }
}
