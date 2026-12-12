# UniCircle API — vertical slice (Issue #23)

ASP.NET Core 10 (LTS) Minimal API + PostgreSQL 16, following the **Accepted** `ADR-000`
and `docs/02-srs/SRS.md`. Database access uses plain SQL through `Npgsql`.

> **Status:** Milestone B vertical slice. Authentication is **not enforced yet**
> (deferred to the Auth ADR, SRS §5.2). Use synthetic data only.

## Endpoints in this slice

| Method | Path | Notes |
| :--- | :--- | :--- |
| `GET` | `/health` | Liveness, no database call. Use this for the container healthcheck. |
| `GET` | `/health/ready` | Readiness, checks the database (`503` if unreachable). Internal only. |
| `GET` | `/api/student-families?limit=&offset=` | Seeded synthetic families. |
| `POST` | `/api/activities` | Create + publish an activity (SRS §5.1 body). |
| `GET` | `/api/activities?family_id=&from=&to=&limit=&offset=` | Published activities, paged. |
| `GET` | `/api/activities/{activityId}` | One published activity with `registered_count`. |

Errors use the SRS §5.3 envelope: `{"error":{"code":"VALIDATION_ERROR","message":"...","details":[...]}}`.

## Configuration (environment variables)

| Variable | Required | Default | Purpose |
| :--- | :---: | :--- | :--- |
| `DB_HOST`, `DB_NAME`, `DB_USER`, `DB_PASSWORD` | yes | — | PostgreSQL connection |
| `DB_PORT` | no | `5432` | PostgreSQL port |
| `APP_PORT` | no | `8080` | HTTP port inside the container |
| `SEED_SAMPLE_DATA` | no | `false` | `true` inserts synthetic users + 5 student families |
| `DB_STARTUP_RETRIES` | no | `30` | Connection attempts (2 s apart) before startup fails |

On start, the API applies the SQL files in `UniCircle.Api/Database/Migrations/` in
name order (tracked in `schema_migrations`). Add a new numbered file for schema changes;
never edit an applied one.

## Run locally without installing .NET

From the repository root (requires Docker with Compose v2):

```bash
cp .env.example .env          # PowerShell: Copy-Item .env.example .env
                              # for a local demo, set SEED_SAMPLE_DATA=true in .env
docker compose config --quiet # validate
docker compose up --build -d
docker compose ps             # both services should be (healthy)
```

The database container publishes no port and sits on the internal `data_net` network;
only the API is reachable, on `127.0.0.1:8080` (`APP_BIND_IP` / `APP_PORT` in `.env`). Data persists in the `db_data` named volume
(`docker compose down` keeps it; `docker compose down -v` deletes it).

```bash
curl -s localhost:8080/health
curl -s localhost:8080/api/student-families
curl -s -X POST localhost:8080/api/activities -H 'Content-Type: application/json' -d '{
  "student_family_id": "00000000-0000-4000-8000-0000000000f3",
  "title": "Synthetic Hackathon Event",
  "starts_at": "2026-12-20T09:00:00Z", "ends_at": "2026-12-20T17:00:00Z",
  "venue": "Campus Hall A", "seat_capacity": 100 }'
curl -s "localhost:8080/api/activities?family_id=00000000-0000-4000-8000-0000000000f3"
```

## Tests

```bash
docker run --rm -v "$PWD:/src" -w /src/UniCircle.Api.Tests mcr.microsoft.com/dotnet/sdk:10.0 dotnet test
```
