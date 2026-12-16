# ---- build ----
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY UniCircle.Api/UniCircle.Api.csproj UniCircle.Api/
RUN dotnet restore UniCircle.Api/UniCircle.Api.csproj
COPY UniCircle.Api/ UniCircle.Api/
RUN dotnet publish UniCircle.Api/UniCircle.Api.csproj -c Release -o /app --no-restore

# ---- runtime ----
FROM mcr.microsoft.com/dotnet/aspnet:10.0-alpine
WORKDIR /app
COPY --from=build /app .
# Data Protection keys (session/CSRF cookie encryption) live on a volume mounted here,
# owned by the non-root app user so a new named volume inherits that ownership.
RUN mkdir -p /var/lib/unicircle/keys && chown "$APP_UID" /var/lib/unicircle/keys
USER $APP_UID
EXPOSE 8080
ENTRYPOINT ["dotnet", "UniCircle.Api.dll"]