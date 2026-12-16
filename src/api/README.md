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
| `POST` | `/api/activities/{activityId}/attachments/upload-url` | organizer of that family, or admin | Validate kind/type/size (`400`/`413`/`415`) and return a 5-minute presigned POST for a poster (`image/png`/`image/jpeg` ≤ 5 MB) or rulebook (`application/pdf` ≤ 10 MB). Inserts a `pending` row. |
| `POST` | `/api/activities/{activityId}/attachments/{attachmentId}/confirm` | organizer of that family, or admin | `HeadObject` check of stored type/size; records `s3_version_id` + `confirmed_at` and confirms the row (`409` if not uploaded/already confirmed/mismatch). |
| `GET` | `/api/activities/{activityId}/attachments` | signed in | Confirmed current poster and rulebook versions only (`{ "items": [...] }`). Pending uploads are hidden. |
| `GET` | `/api/activities/{activityId}/attachments/{attachmentId}/download-url` | signed in | 15-minute presigned GET pinned to the stored `VersionId` (confirmed attachments only). |
| `POST` | `/api/users/me/cv/upload-url` | student | PDF ≤ 10 MB presigned POST; optional `registration_id` must belong to the caller (`403 REGISTRATION_NOT_OWNED`). Key `users/<user-id>/cvs/<uuid>.pdf`. |
| `POST` | `/api/users/me/cv/{attachmentId}/confirm` | student | Confirm the caller's own CV upload (`HeadObject` check); another user's CV returns `404`. |
| `GET` | `/api/users/me/cv/download-url` | student | 15-minute presigned GET for the caller's latest confirmed CV (`404` if none). |

Errors use the SRS §5.3 envelope: `{"error":{"code":"VALIDATION_ERROR","message":"...","details":[...]}}`.

### S3 attachments (Issue #50, ADR-002)

- S3 access uses `AWSSDK.S3` with the SDK **default credential chain** only. On EC2 this is
  the attached `LabInstanceProfile` via IMDSv2; no static AWS access keys are read or required.
- `S3_BUCKET` and `AWS_REGION` configure the private, versioned bucket.
- Posters share the stable key `activities/<activityId>/posters/poster`; rulebooks share
  `activities/<activityId>/rulebooks/rulebook.pdf`, so each confirmed re-upload records a
  new `s3_version_id` on a new `attachments` row. The current version is the latest
  confirmed row per kind/stable key. CVs use a unique `users/<userId>/cvs/<uuid>.pdf` key.
- Presigned POST policies fix `Content-Type` and `content-length-range`; upload URLs expire
  after 5 minutes and version-pinned download URLs after 15 minutes.
- `IObjectStorage` (in `Storage/`) wraps presigning, `HeadObject` and server-side puts so
  tests use an in-memory fake and Issue #51 can reuse the same service for roster CSVs.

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
| `S3_BUCKET` | yes | — | Private versioned S3 bucket for posters, rulebooks, CVs and roster exports (placeholder in `.env.example`) |
| `AWS_REGION` | no | `us-east-1` | AWS region for S3 (`us-east-1` or `us-west-2`); credentials come from `LabInstanceProfile` on EC2 |

On start, the API applies the SQL files in `UniCircle.Api/Database/Migrations/` in
name order (tracked in `schema_migrations`). Add a new numbered file for schema changes;
never edit an applied one.

## Run locally without installing .NET

From the repository root (requires Docker with Compose v2):

```bash
cp .env.example .env          # PowerShell: Copy-Item .env.example .env
                              # for a local demo, set in .env: SEED_SAMPLE_DATA=true,
                              # SEED_USER_PASSWORD=<your own 12+ chars>
                              # (keep APP_DOMAIN=localhost and AUTH_COOKIE_SECURE=true behind Caddy)
docker compose config --quiet # validate
docker compose up --build -d
docker compose ps             # proxy, api, and db should all be (healthy)
```

- **Public entry point (Caddy `proxy`):** publishes `80/tcp` and `443/tcp` (`443/udp`) on `app_net` only, serves the React SPA at `https://${APP_DOMAIN}` (default `https://localhost`), reverse-proxies `/api/*` and `/health` to `api:8080`, and returns `404` on `/health/ready`. On EC2, open only `80/tcp` and `443/tcp` (plus operator `22/tcp`) on `sg-app`—never `8080` or `5432`.
- **API (`api`):** binds to loopback `127.0.0.1:8080` (`APP_BIND_IP` / `APP_PORT`) so external clients cannot bypass Caddy; internal `/health/ready` checks remain reachable on loopback. Set `AUTH_COOKIE_SECURE=false` only if calling `http://127.0.0.1:8080` directly without Caddy.
- **Database (`db`):** publishes no port and sits on the internal `data_net` network. Data persists in the `db_data` named volume (`docker compose down` keeps it; `docker compose down -v` deletes it).

```bash
# Via Caddy HTTPS (use -k locally for Caddy's internal CA; omit -k with a public DNS cert):
curl -ks https://localhost/health              # 200
curl -ks -o /dev/null -w '%{http_code}\n' https://localhost/health/ready  # 404 (blocked)
# Sign in (cookie jar keeps the __Host-unicircle-session Secure cookie); keep csrf_token for mutating requests.
CSRF=$(curl -ks -c jar -b jar -X POST https://localhost/api/auth/login -H 'Content-Type: application/json' \
  -d "{\"email\":\"organizer1@example.test\",\"password\":\"$SEED_USER_PASSWORD\"}" | jq -r .csrf_token)
curl -ks -b jar https://localhost/api/users/me
curl -ks -b jar https://localhost/api/student-families
curl -ks -b jar -X POST https://localhost/api/activities -H 'Content-Type: application/json' -H "X-CSRF-TOKEN: $CSRF" -d '{
  "student_family_id": "00000000-0000-4000-8000-0000000000f3",
  "title": "Synthetic Hackathon Event",
  "starts_at": "2026-12-20T09:00:00Z", "ends_at": "2026-12-20T17:00:00Z",
  "venue": "Campus Hall A", "seat_capacity": 100 }'
curl -ks -b jar "https://localhost/api/activities?family_id=00000000-0000-4000-8000-0000000000f3"
curl -ks -b jar -c jar -X POST https://localhost/api/auth/logout -H "X-CSRF-TOKEN: $CSRF" -o /dev/null -w '%{http_code}\n'  # 204
```

## Tests

Unit tests cover validation, password hashing, lockout and session re-check rules, family
ownership, attachment rules, and in-memory HTTP tests (`WebApplicationFactory`, no database,
in-memory `IObjectStorage`/`IAttachmentStore` fakes, so no AWS calls) for `401`, `403`, `404`,
`409`, `413`, `415`, CSRF rejection, cross-user CV denial, confirm mismatches, stable
versioned keys and hiding pending uploads.

```bash
docker run --rm -v "$PWD:/src" -w /src/UniCircle.Api.Tests mcr.microsoft.com/dotnet/sdk:10.0 dotnet test
```
