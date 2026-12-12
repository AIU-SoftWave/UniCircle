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

    public static IResult DatabaseUnavailable() =>
        Results.Json(
            new ErrorEnvelope(new ApiError("DATABASE_UNAVAILABLE", "The database is not reachable.")),
            statusCode: StatusCodes.Status503ServiceUnavailable);
}
