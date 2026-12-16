# Milestone B Evidence Snapshot — Local Multi-Container Stack (`R6`, `R2`)

- **Source:** Merged PR [#41](https://github.com/AIU-SoftWave/UniCircle/pull/41) evidence body (feat(docker): Dockerfile + compose stack with unpublished DB, Issue [#24](https://github.com/AIU-SoftWave/UniCircle/issues/24))
- **Executor / Date:** `@yomnaElmenawy` · `2026-12-12` (local Docker Desktop; not an AWS deployment)
- **Files audited:** [`src/api/Dockerfile`](../../../../src/api/Dockerfile), [`src/api/.dockerignore`](../../../../src/api/.dockerignore), [`compose.yaml`](../../../../compose.yaml), [`src/api/README.md`](../../../../src/api/README.md), [`.env.example`](../../../../.env.example)
- **Canonical Record:** PR #41 body; source files in this repository
- **Status:** **`Passed`** for local multi-container verification (`[measured]`); zero AWS `T1`–`T8` test claims

> **Snapshot Note:** Copied verbatim from the merged PR #41 evidence body; `docker compose ps` pre-/post-review-fix output is preserved to show the loopback binding fix. No credentials or real data were present in the original. This snapshot is not a new execution by Issue #27.

---

## 1. Container Implementation Summary

- Multi-stage `src/api/Dockerfile`: `dotnet/sdk:10.0` build publishes the API, runtime uses `dotnet/aspnet:10.0-alpine` running as the image's non-root `$APP_UID`.
- `compose.yaml` defines two cooperating services: `api` (built from `src/api`, image `unicircle-api:0.1`) and `db` (`postgres:16-alpine`).
- `db` publishes **no host port** (no `ports:`), attaches only to `data_net` with `internal: true`, stores data on named volume `db_data`, and uses `pg_isready` healthcheck.
- `api` exposes only `${APP_BIND_IP:-127.0.0.1}:${APP_PORT:-8080}:8080`, depends on `db` `service_healthy`, uses `/health` for its healthcheck, and receives only the needed environment variables.
- Both services use `restart: unless-stopped` and bounded `json-file` logging (`max-size: 10m`, `max-file: 3`).

---

## 2. Redacted Local Verification Output (from PR #41)

```text
$ docker build -t unicircle-api:test src/api
 => [build 4/6] RUN dotnet restore UniCircle.Api/UniCircle.Api.csproj
 => [build 6/6] RUN dotnet publish UniCircle.Api/UniCircle.Api.csproj -c Release -o /app --no-restore
 => => naming to docker.io/library/unicircle-api:test
$ docker images unicircle-api
unicircle-api:test   cc761bf577af   189MB   58.9MB

$ docker compose config --quiet        # no output = valid

$ docker compose up --build -d
$ docker compose ps
NAME              IMAGE                STATUS                    PORTS
unicircle-api-1   unicircle-api:0.1    Up 36 seconds (healthy)   0.0.0.0:8080->8080/tcp, [::]:8080->8080/tcp
unicircle-db-1    postgres:16-alpine   Up 47 seconds (healthy)   5432/tcp          <- not published

$ docker compose logs api
Applied migration 001_initial_schema.sql
Synthetic sample data ensured (5 student families)
Now listening on: http://[::]:8080

$ curl -s localhost:8080/health
{"status":"ok"}
$ curl -s localhost:8080/health/ready
{"status":"ready","database":"ok"}
$ curl -s localhost:8080/api/student-families
{"items":[ ...5 synthetic families... ],"limit":20,"offset":0,"total":5}

$ curl -s -X POST localhost:8080/api/activities -H 'Content-Type: application/json' -d '{...f3, "Synthetic Hackathon Event"...}'
{"id":"ab611699-d762-4b98-b415-da227c698e10","student_family_id":"00000000-0000-4000-8000-0000000000f3","title":"Synthetic Hackathon Event",...,"status":"published"}
[HTTP 201]
$ curl -s "localhost:8080/api/activities?family_id=00000000-0000-4000-8000-0000000000f3"
{"items":[{"id":"ab611699-...","title":"Synthetic Hackathon Event",...}],"limit":20,"offset":0,"total":1}
[HTTP 200]
$ curl -s -X POST localhost:8080/api/activities -H 'Content-Type: application/json' -d '{}'
{"error":{"code":"VALIDATION_ERROR","message":"The supplied request is invalid.","details":[{"field":"student_family_id","message":"Required."}, ... 6 fields ...]}}
[HTTP 400]

# After review fixes (bd3adb6): API bound to loopback, DB still unpublished
$ docker compose ps
unicircle-api-1   Up (healthy)   127.0.0.1:8080->8080/tcp
unicircle-db-1    Up (healthy)   5432/tcp
$ docker compose --env-file <file without DB_NAME> config --quiet
error while interpolating services.api.environment.DB_NAME: required variable DB_NAME is missing a value: set DB_NAME in .env

# Persistence across restart (named volume)
$ docker compose down          # without -v
$ docker compose up -d
$ curl -s "localhost:8080/api/activities?family_id=00000000-0000-4000-8000-0000000000f3"
{"items":[{"id":"ab611699-d762-4b98-b415-da227c698e10",...}],...,"total":1}
[HTTP 200]
```

---

## 3. Interpretation & Limitations

- **Measured (`[measured]`):** Compose stack builds/runs, both services reach `healthy`, DB port is not published, API starts on loopback `127.0.0.1:8080` after review fix, synthetic workflow returns expected status codes, empty body returns `400 VALIDATION_ERROR`, and data survives `docker compose down` / `up` without `-v`.
- **Known scope limit:** The pre-fix snippet shows `0.0.0.0:8080`; merged commit `bd3adb6` changed the default binding to `127.0.0.1` and the post-fix `docker compose ps` proves the merged behavior. The DB port remained unpublished throughout.
- **Not claimed:** No AWS EC2 deployment or official `T1`–`T8` result is claimed by this local evidence; live EC2 deployment evidence is in [`EC2_DEPLOYMENT_EBS.md`](./EC2_DEPLOYMENT_EBS.md).
