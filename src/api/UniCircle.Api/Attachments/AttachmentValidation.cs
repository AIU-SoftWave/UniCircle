using UniCircle.Api.Http;

namespace UniCircle.Api.Attachments;

/// <summary>Allowlist, size limits, key layout and short URL lifetimes from SRS §4.2/§5.</summary>
internal static class AttachmentRules
{
    public const long MaxPosterBytes = 5L * 1024 * 1024;
    public const long MaxRulebookBytes = 10L * 1024 * 1024;
    public const long MaxCvBytes = 10L * 1024 * 1024;

    public static readonly TimeSpan UploadUrlLifetime = TimeSpan.FromMinutes(5);
    public static readonly TimeSpan DownloadUrlLifetime = TimeSpan.FromMinutes(15);

    public const string PosterKind = "poster";
    public const string RulebookKind = "rulebook";
    public const string CvKind = "cv";

    public static bool IsActivityKind(string kind) => kind is PosterKind or RulebookKind;

    public static bool IsAllowedContentType(string kind, string contentType) => kind switch
    {
        PosterKind => contentType is "image/png" or "image/jpeg",
        RulebookKind or CvKind => contentType == "application/pdf",
        _ => false,
    };

    public static long MaxBytesFor(string kind) => kind switch
    {
        PosterKind => MaxPosterBytes,
        RulebookKind => MaxRulebookBytes,
        CvKind => MaxCvBytes,
        _ => 0,
    };

    public static string PosterKey(Guid activityId) =>
        $"activities/{activityId:D}/posters/poster";

    public static string RulebookKey(Guid activityId) =>
        $"activities/{activityId:D}/rulebooks/rulebook.pdf";

    public static string CvKey(Guid userId) =>
        $"users/{userId:D}/cvs/{Guid.NewGuid():D}.pdf";

    public static string NormalizeContentType(string value) =>
        value.Trim().ToLowerInvariant();

    public static List<FieldError> ValidateActivityUpload(ActivityUploadUrlRequest? req)
    {
        var errors = new List<FieldError>();
        if (req is null)
        {
            errors.Add(new FieldError("body", "A JSON request body is required."));
            return errors;
        }

        var kind = req.Kind?.Trim().ToLowerInvariant();
        if (string.IsNullOrEmpty(kind))
            errors.Add(new FieldError("kind", "Required ('poster' or 'rulebook')."));
        else if (!IsActivityKind(kind))
            errors.Add(new FieldError("kind", "Must be 'poster' or 'rulebook'."));

        if (string.IsNullOrWhiteSpace(req.ContentType))
            errors.Add(new FieldError("content_type", "Required."));
        if (req.SizeBytes is null)
            errors.Add(new FieldError("size_bytes", "Required."));
        else if (req.SizeBytes <= 0)
            errors.Add(new FieldError("size_bytes", "Must be greater than zero."));

        if (req.FileName is { Length: > 255 })
            errors.Add(new FieldError("file_name", "Must be at most 255 characters."));
        return errors;
    }

    public static List<FieldError> ValidateCvUpload(CvUploadUrlRequest? req)
    {
        var errors = new List<FieldError>();
        if (req is null)
        {
            errors.Add(new FieldError("body", "A JSON request body is required."));
            return errors;
        }

        if (string.IsNullOrWhiteSpace(req.ContentType))
            errors.Add(new FieldError("content_type", "Required."));
        if (req.SizeBytes is null)
            errors.Add(new FieldError("size_bytes", "Required."));
        else if (req.SizeBytes <= 0)
            errors.Add(new FieldError("size_bytes", "Must be greater than zero."));

        if (req.RegistrationId == Guid.Empty)
            errors.Add(new FieldError("registration_id", "Must not be empty when supplied."));
        if (req.FileName is { Length: > 255 })
            errors.Add(new FieldError("file_name", "Must be at most 255 characters."));
        return errors;
    }
}
