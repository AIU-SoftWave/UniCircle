# UniCircle API

ASP.NET Core 10 (LTS) Minimal API + PostgreSQL 16, following the **Accepted** `ADR-000`
and `docs/02-srs/SRS.md`. Database access uses plain SQL through `Npgsql`.

> **Status:** Milestone C. Authentication and authorization follow the **Accepted**
> `ADR-004` (Issue #47): cookie sessions, role policies and family ownership checks.
> Per-user bearer tokens for MCP come with Issue #70. Use synthetic data only.

## Endpoints

| Method | Path | Who | Notes |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | anyone | Liveness, no database call. Use this for the container healthcheck. |
| `GET` | `/health/ready` | anyone (internal) | Readiness, checks the database (`503` if unreachable). |
| `POST` | `/api/auth/login` | anyone | `{"email","password"}` → session cookie + `csrf_token`. `401` wrong credentials, `429` rate limit / lockout. |
| `POST` | `/api/auth/logout` | signed in | Ends the cookie session (`204`). |
| `GET` | `/api/auth/csrf` | signed in | Fresh CSRF token (e.g. after a page reload). |
| `GET` | `/api/users/me` | signed in | Id, e-mail, role, `created_at`. |
| `GET` | `/api/student-families?limit=&offset=` | signed in | Seeded synthetic families (paginated, includes `organizer_id`). |
| `POST` | `/api/activities` | organizer of that family, or admin | Create + publish an activity (SRS §5.1 body). |
| `GET` | `/api/activities?family_id=&from=&to=&limit=&offset=` | signed in | Filtered, paginated activities (published-only for students; organizers also see own non-published; admin sees all). |
| `GET` | `/api/activities/{activityId}` | signed in | Activity details with `seat_capacity`, `registered_count`, and `remaining_seats`. |
| `PATCH` | `/api/activities/{activityId}` | organizer of that family, or admin | Partial update of title, schedule, venue, `seat_capacity` (`409` if below `registered_count`), or `status` (`published`/`archived`). |

Errors use the SRS §5.3 envelope: `{"error":{"code":"VALIDATION_ERROR","message":"...","details":[...]}}`.

### Authentication rules (ADR-004)

- **No credential → `401 UNAUTHENTICATED`; wrong role or not your family → `403`**
  (`FORBIDDEN` / `NOT_FAMILY_ORGANIZER`). The API never redirects.
- **Session cookie:** `HttpOnly`, `SameSite=Strict`, `Secure` (name `__Host-unicircle-session`),
  8 h sliding. Every 5 minutes it is re-checked against the database, so a deleted or locked-out
  user, a changed password (new `security_stamp`) or a new role takes effect.
- **CSRF:** `POST`/`PATCH`/`DELETE` with the cookie must send the `csrf_token` in the
  `X-CSRF-TOKEN` header, otherwise `403 CSRF_TOKEN_INVALID`. Login is exempt.
- **Passwords:** Identity `PasswordHasher` V3 (PBKDF2-HMAC-SHA512, 210,000 iterations).
- **Login protection:** 10 attempts per minute per client IP (`429 RATE_LIMITED`), and
  5 wrong passwords lock the account for 15 minutes (`429 ACCOUNT_LOCKED`).
- **Keys:** cookies are encrypted with ASP.NET Core Data Protection keys stored in
  `DATA_PROTECTION_KEYS_DIR` (the `api_keys` volume in Compose), so recreating the
  container does not sign everyone out. Never commit or bake these keys into the image.

### Synthetic seed users (`SEED_SAMPLE_DATA=true`)

All use the password from `SEED_USER_PASSWORD` in your untracked `.env`.

| E-mail | Role | Owns families |
| :--- | :--- | :--- |
| `student1@example.test` | student | — |
| `organizer1@example.test` | organizer | `…f1`–`…f5` |
| `organizer2@example.test` | organizer | `…f6` (Synthetic Robotics Club) |
| `admin1@example.test` | admin | all (admin bypass) |

## Configuration (environment variables)

| Variable | Required | Default | Purpose |
| :--- | :---: | :--- | :--- |
| `DB_HOST`, `DB_NAME`, `DB_USER`, `DB_PASSWORD` | yes | — | PostgreSQL connection |
| `DB_PORT` | no | `5432` | PostgreSQL port |
| `APP_PORT` | no | `8080` | HTTP port inside the container |
| `SEED_SAMPLE_DATA` | no | `false` | `true` inserts synthetic users + 6 student families |
| `SEED_USER_PASSWORD` | if seeding | — | Password (12+ chars) for every seed user; changing it rehashes and ends their sessions |
| `AUTH_COOKIE_SECURE` | no | `true` | `false` drops the `Secure` flag and `__Host-` prefix, for local `http://` demos only |
| `DATA_PROTECTION_KEYS_DIR` | no | per-user default | Where cookie-encryption keys are kept (Compose: `/var/lib/unicircle/keys` on the `api_keys` volume) |
| `DB_STARTUP_RETRIES` | no | `30` | Connection attempts (2 s apart) before startup fails |

On start, the API applies the SQL files in `UniCircle.Api/Database/Migrations/` in
name order (tracked in `schema_migrations`). Add a new numbered file for schema changes;
never edit an applied one.

## Run locally without installing .NET

From the repository root (requires Docker with Compose v2):

```bash
cp .env.example .env          # PowerShell: Copy-Item .env.example .env
                              # for a local demo, set in .env: SEED_SAMPLE_DATA=true,
                              # SEED_USER_PASSWORD=<your own 12+ chars>, AUTH_COOKIE_SECURE=false
docker compose config --quiet # validate
docker compose up --build -d
docker compose ps             # both services should be (healthy)
```

The database container publishes no port and sits on the internal `data_net` network;
only the API is reachable, on `127.0.0.1:8080` (`APP_BIND_IP` / `APP_PORT` in `.env`). Data persists in the `db_data` named volume
(`docker compose down` keeps it; `docker compose down -v` deletes it).

```bash
curl -s localhost:8080/health
# Sign in (cookie jar keeps the session); keep the csrf_token for mutating requests.
CSRF=$(curl -s -c jar -b jar -X POST localhost:8080/api/auth/login -H 'Content-Type: application/json' \
  -d "{\"email\":\"organizer1@example.test\",\"password\":\"$SEED_USER_PASSWORD\"}" | jq -r .csrf_token)
curl -s -b jar localhost:8080/api/users/me
curl -s -b jar localhost:8080/api/student-families
curl -s -b jar -X POST localhost:8080/api/activities -H 'Content-Type: application/json' -H "X-CSRF-TOKEN: $CSRF" -d '{
  "student_family_id": "00000000-0000-4000-8000-0000000000f3",
  "title": "Synthetic Hackathon Event",
  "starts_at": "2026-12-20T09:00:00Z", "ends_at": "2026-12-20T17:00:00Z",
  "venue": "Campus Hall A", "seat_capacity": 100 }'
curl -s -b jar "localhost:8080/api/activities?family_id=00000000-0000-4000-8000-0000000000f3"
curl -s -b jar -c jar -X POST localhost:8080/api/auth/logout -H "X-CSRF-TOKEN: $CSRF" -o /dev/null -w '%{http_code}\n'  # 204
```

## Tests

Unit tests cover validation, password hashing, lockout and session re-check rules, family
ownership, and in-memory HTTP tests (`WebApplicationFactory`, no database) for `401`,
`403`, CSRF rejection and the login rate limit.

```bash
docker run --rm -v "$PWD:/src" -w /src/UniCircle.Api.Tests mcr.microsoft.com/dotnet/sdk:10.0 dotnet test
```
