using UniCircle.Api.Http;

namespace UniCircle.Api.Registrations;

/// <summary>Query validation for the student registration endpoints (SRS §5).</summary>
internal static class RegistrationValidation
{
    public const int DefaultLimit = 20;
    public const int MaxLimit = 100;

    public static List<FieldError> ValidateList(int? limit, int? offset)
    {
        var errors = new List<FieldError>();
        if (limit is < 1 or > MaxLimit)
            errors.Add(new FieldError("limit", $"Must be between 1 and {MaxLimit}."));
        if (offset is < 0)
            errors.Add(new FieldError("offset", "Must not be negative."));
        return errors;
    }
}
