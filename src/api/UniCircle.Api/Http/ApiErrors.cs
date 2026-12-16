namespace UniCircle.Api.Http;

/// <summary>Standard error envelope from docs/02-srs/SRS.md §5.3.</summary>
internal sealed record ApiError(string Code, string Message, IReadOnlyList<FieldError>? Details = null);

internal sealed record FieldError(string Field, string Message);

internal sealed record ErrorEnvelope(ApiError Error);

internal static class ApiErrors
{
    public static IResult Validation(IReadOnlyList<FieldError> details) =>
        Results.BadRequest(new ErrorEnvelope(new ApiError(
            "VALIDATION_ERROR", "The supplied request is invalid.", details)));

    public static IResult NotFound(string what) =>
        Results.NotFound(new ErrorEnvelope(new ApiError("NOT_FOUND", $"{what} was not found.")));

    public static IResult Unauthenticated(
        string code = "UNAUTHENTICATED", string message = "Sign in to use this endpoint.") =>
        Error(StatusCodes.Status401Unauthorized, code, message);

    public static IResult Forbidden(
        string code = "FORBIDDEN", string message = "You are not allowed to perform this action.") =>
        Error(StatusCodes.Status403Forbidden, code, message);

    public static IResult Conflict(string code, string message) =>
        Error(StatusCodes.Status409Conflict, code, message);

    public static IResult PayloadTooLarge(string message) =>
        Error(StatusCodes.Status413PayloadTooLarge, "FILE_TOO_LARGE", message);

    public static IResult UnsupportedMediaType(string message) =>
        Error(StatusCodes.Status415UnsupportedMediaType, "UNSUPPORTED_MEDIA_TYPE", message);

    public static IResult TooManyRequests(string code, string message) =>
        Error(StatusCodes.Status429TooManyRequests, code, message);

    public static IResult DatabaseUnavailable() =>
        Error(StatusCodes.Status503ServiceUnavailable, "DATABASE_UNAVAILABLE", "The database is not reachable.");

    private static IResult Error(int status, string code, string message) =>
        Results.Json(new ErrorEnvelope(new ApiError(code, message)), statusCode: status);
}
