# Milestone B Evidence Snapshot — Vertical-Slice API (`R1`, `R6`)

- **Source:** Merged PR [#38](https://github.com/AIU-SoftWave/UniCircle/pull/38) evidence body (feat(api): vertical slice — activities API + health checks, Issue [#23](https://github.com/AIU-SoftWave/UniCircle/issues/23))
- **Executor / Date:** `@yomnaElmenawy` · `2026-12-12` (local Docker only, not a `T1`–`T8` AWS run)
- **Files audited:** [`src/api/UniCircle.Api/`](../../../../src/api/UniCircle.Api/), [`src/api/UniCircle.Api.Tests/`](../../../../src/api/UniCircle.Api.Tests/), [`src/api/README.md`](../../../../src/api/README.md), [`docs/02-srs/SRS.md`](../../../02-srs/SRS.md)
- **Canonical Record:** PR #38 body; merged code under `src/api/`
- **Status:** **`Passed`** for local vertical-slice API verification (`[measured]`)

> **Snapshot Note:** Copied from merged PR #38 evidence with the same synthetic test data and no secrets. This snapshot is not a new execution by Issue #27.

---

## 1. Delivered Slice Summary

Per PR #38 and `src/api/README.md`:

- ASP.NET Core 10 (LTS) Minimal API + PostgreSQL 16 via `Npgsql`; parameterized SQL only.
- SQL migrations (`001_initial_schema.sql`) tracked in `schema_migrations`; synthetic sample seed (`SEED_SAMPLE_DATA=true`) creates `@example.test` users and 5 student families with fixed IDs.
- Endpoints exercised in Milestone B: `GET /health`, `GET /health/ready`, `GET /api/student-families`, `POST /api/activities`, `GET /api/activities`, `GET /api/activities/{id}`.
- Structured SRS §5.3 error envelope for validation errors, malformed JSON, invalid query parameters, unknown routes/methods, and database outage (`503 DATABASE_UNAVAILABLE`).
- Startup connection retry for transient database errors; fail-fast on wrong credentials.
- **Authentication is not implemented yet** (deferred to Auth ADR / SRS §5.2); test data is 100% synthetic.

---

## 2. Redacted Local Verification Output (from PR #38)

```text
$ dotnet build / dotnet test
    0 Warning(s)
    0 Error(s)
Passed!  - Failed:     0, Passed:    13, Skipped:     0, Total:    13

$ curl localhost:8080/health                      -> {"status":"ok"} [HTTP 200]
$ curl localhost:8080/health/ready                -> {"status":"ready","database":"ok"} [HTTP 200]
$ curl -X POST localhost:8080/api/activities ...   -> HTTP/1.1 201 Created
  Location: /api/activities/ffffc7be-c327-42fe-84ba-a73137012085
  {"id":"ffffc7be-...","student_family_id":"00000000-0000-4000-8000-0000000000f3","title":"Synthetic Hackathon Event",
   "starts_at":"2026-12-20T09:00:00Z","ends_at":"2026-12-20T17:00:00Z","venue":"Campus Hall A","seat_capacity":100,
   "registered_count":0,"status":"published"}
$ curl "localhost:8080/api/activities?family_id=...f3&from=2026-12-01T00:00:00Z&to=2026-12-31T00:00:00Z"
  -> {"items":[{...same activity...}],"limit":20,"offset":0,"total":1} [HTTP 200]

# Error cases
POST {}                                -> 400 VALIDATION_ERROR, details for all 6 fields
ends_at < starts_at, seat_capacity 0   -> 400, details: ends_at, seat_capacity
unknown student_family_id              -> 400, "No student family has this id."
malformed JSON / "seat_capacity":"abc" -> 400 VALIDATION_ERROR
?limit=0&offset=-1                     -> 400, details: limit, offset
?family_id=xyz                         -> 400 VALIDATION_ERROR
GET /api/activities/not-a-guid         -> 404 NOT_FOUND (envelope)
DELETE /api/activities                 -> 405 METHOD_NOT_ALLOWED (envelope)

# Database stopped
/health 200 · /health/ready 503 DATABASE_UNAVAILABLE · /api/activities 503 DATABASE_UNAVAILABLE
# Database started again -> /health/ready 200, data still present

# API started 45 s before the database
Database not reachable (attempt 1/30): Name or service not known
...
Database not reachable (attempt 7/30): Name or service not known
Synthetic sample data ensured (5 student families)
Application started.

# Wrong DB_PASSWORD -> exits immediately (no retries)
Unhandled exception. Npgsql.PostgresException (0x80004005): 28P01: password authentication failed for user "app_user"
```

---

## 3. Interpretation & Limitations

- **Measured (`[measured]`):** Unit tests 13/13 passed; API/DB health split behaves as specified; synthetic activity create/list works; validation rejects malformed/invalid requests with SRS §5.3 envelopes; DB outage returns `503` while `/health` stays `200`; startup retry eventually connects; wrong credentials fail fast.
- **Not claimed:** No AWS deployment, HTTPS reverse proxy, auth/RBAC, S3 attachment, or official `T1`–`T8` result is claimed by this local evidence.
- **Milestone C dependency:** The API is currently unauthenticated and must be protected by the Auth ADR-004 design before public exposure; see [`../../M2_TECHNICAL_CHECKPOINT.md`](../../M2_TECHNICAL_CHECKPOINT.md) §5.
