# Milestone B Verification Record — 2-EC2 Containerized App Deployment & EBS Persistence

- **Owner / Executor:** `@Omaral-Mukhtar` (Role 2: AWS Compute & Networking)
- **Date (UTC):** `2026-12-16` (`18:09`–`18:16 UTC`)
- **Linked Architecture & Infra Docs:** [`VPC_NETWORKING.md`](../03-architecture/VPC_NETWORKING.md) · [`STORAGE.md`](../03-architecture/STORAGE.md) · [`ADR-000`](../04-adr/ADR-000-tech-stack.md) · [`ADR-001`](../04-adr/ADR-001-compute-ec2-vs-managed.md) · [`ADR-002`](../04-adr/ADR-002-storage-ebs-vs-s3.md) · [`infra/README.md`](../../infra/README.md)
- **Prerequisite Evidence:** [`M2_VPC_EC2_PROVISIONING.md`](./M2_VPC_EC2_PROVISIONING.md) (`#21`) · [`M2_EBS_S3_STORAGE.md`](./M2_EBS_S3_STORAGE.md) (`#22`)
- **Deployment Configs Used:** [`compose.yaml`](../../compose.yaml) · [`infra/compose.app-ec2.yaml`](../../infra/compose.app-ec2.yaml) · [`infra/compose.db-ec2.yaml`](../../infra/compose.db-ec2.yaml) · [`infra/compose.ebs.yaml`](../../infra/compose.ebs.yaml) · [`infra/scripts/ec2-bootstrap.sh`](../../infra/scripts/ec2-bootstrap.sh)
- **CSE363 Scope:** `R1` (EC2 Application Delivery), `R2` (Private DB VPC/SG Isolation), `R4` (EBS Persistence on `/mnt/db-data`), `R6` (Multi-Container Compose Health & Logging), `R8` (Credit Hygiene) · Milestone B Groundwork for `T1`, `T2`, `T3`
- **Overall Status:** **`Passed`** *(all checks executed live in AWS Academy Learner Lab `us-east-1` / `us-east-1a` on `2026-12-16`; all IPs and identifiers redacted)*

> **Credit Hygiene Note:** Immediately after capturing the verified Milestone B evidence below, both EC2 instances (`unicircle-app-ec2` and `unicircle-db-ec2`) were stopped cleanly via `./infra/ec2/manage_instances.sh stop` to conserve AWS Academy Learner Lab credits.
>
> **Security & Redaction Audit:** Public EC2 IPv4 (`<EC2_APP_PUBLIC_IP>`), private EC2 IPv4s (`<EC2_APP_PRIVATE_IP>`, `<EC2_DB_PRIVATE_IP>`), AWS Account IDs (`<REDACTED_ACCOUNT_ID>`), and operator CIDRs (`<OPERATOR_IP>/32`) are redacted. Zero passwords, `.env` secrets, SSH private keys, or session tokens appear in this document. Only synthetic test data was checked in this run: 5 seeded synthetic student families (`00000000-0000-4000-8000-0000000000f1` through `00000000-0000-4000-8000-0000000000f5`) and 1 synthetic activity (`Milestone B Cloud Architecture Workshop`, `5ad9f12c-ec06-4200-8329-9cf1f0835637`), with zero real student PII or user accounts.

---

## 1. Deployment Summary & `[measured]` Metrics

Live 2-EC2 split deployment bootstrapped from Git (`ec2-bootstrap.sh` / `docker compose up -d`) on Amazon Linux 2023 in AWS Academy Learner Lab (`us-east-1` / `us-east-1a`):

| Metric / Parameter | Recorded Value | Evidence Tag | Notes |
| :--- | :--- | :---: | :--- |
| **Execution Window (UTC)** | `2026-12-16T18:09Z` – `2026-12-16T18:16Z` | `[measured]` | Live AWS Academy Learner Lab session |
| **Topology** | 2-EC2 Split (`unicircle-app-ec2` public + `unicircle-db-ec2` private) | `[measured]` | Zero NAT Gateway, zero public IP on DB host |
| **App Container** | `unicircle-api-1` (`unicircle-api:0.1`, .NET 10 Alpine, non-root) | `[measured]` | `Up 3 minutes (healthy)`, bound strictly to `127.0.0.1:8080->8080/tcp` |
| **DB Container** | `unicircle-db-1` (`postgres:16-alpine`, PostgreSQL `16.16`) | `[measured]` | `Up 56 seconds (healthy)` post-restart, bound strictly to `<EC2_DB_PRIVATE_IP>:5432->5432/tcp` |
| **EBS Persistence Mount** | `/dev/nvme1n1` (`ext4`, `9.8G`, `47M` used, `9.2G` avail, `1%`) on `/mnt/db-data` | `[measured]` | `/mnt/db-data/postgres` mode `drwx------` (`0700`), UID/GID `70:70` |
| **Auto-Migration & Synthetic Seed** | `001_initial_schema.sql` applied; 5 synthetic student families ensured | `[measured]` | Observed in `unicircle-api-1` startup logs (Production environment) |
| **Liveness & Readiness (`127.0.0.1:8080`)** | `GET /health` → `200 OK` · `GET /health/ready` → `200 OK` (`database: "ok"`) | `[measured]` | Verified over SSH local port-forward tunnel (`-L 8080:127.0.0.1:8080`) |
| **End-to-End Activity Write / Read** | `POST /api/activities` → `201 Created` (`5ad9f12c-ec06-4200-8329-9cf1f0835637`) | `[measured]` | `GET /api/activities` → `200 OK` (`total: 1`) before and after DB restart |
| **DB Container Restart Recovery** | `18:15:41Z` shutdown → `18:15:42Z` PG ready → `18:15:48Z` `503` `/health/ready` (stale pooled conn) then `200 OK` `GET /api/activities` (fresh conn) → `18:16:34Z` `200 OK` `/health/ready` | `[measured]` | `PostgreSQL Database directory appears to contain a database; Skipping initialization` |
| **Post-Verification Credit Hygiene** | Both EC2 instances verified `stopped` (`PublicIpAddress: None`) via read-only `manage_instances.sh status` at `18:36:32Z` | `[measured]` | Stopped via `./infra/ec2/manage_instances.sh stop`; redacted `DescribeInstances` output in §3.8 |

---

## 2. Master Verification Matrix (Milestone B EC2 Deployment)

| Test ID | CSE363 Scope | Test Title | Status | Executed Date (UTC) | Executed By | Evidence Ref |
| :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| **`M2-DEP-1`** | `R1`, `R6` | Clean 2-EC2 Bootstrap, Health & Readiness (`/health`, `/health/ready`, `docker ps`) | **`Pass`** | `2026-12-16` | `@Omaral-Mukhtar` | §3.1, §3.6, §3.7 |
| **`M2-DEP-2`** | `R1`, `R2`, `R6` | End-to-End API Workflow Over SSH Tunnel (`GET /api/student-families`, `POST` & `GET /api/activities`) | **`Pass`** | `2026-12-16` | `@Omaral-Mukhtar` | §3.2, §3.3, §3.4 |
| **`M2-DEP-3`** | `R4`, `R6` | EBS Persistence & Recovery Across `db` Container Restart (`/mnt/db-data/postgres`) | **`Pass`** | `2026-12-16` | `@Omaral-Mukhtar` | §3.5, §3.6, §3.7 |
| **`M2-DEP-4`** | `R8` | Post-Verification Learner Lab Credit Hygiene (`manage_instances.sh stop` + `status` proof) | **`Pass`** | `2026-12-16` | `@Omaral-Mukhtar` | §3.8 & §4 (`M2-DEP-4`) |

*(Note: Public HTTPS reverse proxy (`Caddy 2`) and full EC2 stop/start application recovery evidence remain tracked for the reverse-proxy and Milestone C `T1`–`T8` runs.)*

---

## 3. Redacted Live Capture Excerpts (`2026-12-16T18:15Z`–`18:16Z`)

### 3.1 Health & Readiness Probes (via SSH Port-Forward `127.0.0.1:8080`)

```bash
# Tunnel open from workstation:
# ssh -i "<PATH_TO_KEY.pem>" -N -L 8080:127.0.0.1:8080 "ec2-user@<EC2_APP_PUBLIC_IP>"
curl -fsS -i http://127.0.0.1:8080/health
curl -fsS -i http://127.0.0.1:8080/health/ready
```

```text
HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Date: Wed, 16 Dec 2026 18:15:36 GMT
Server: Kestrel
Transfer-Encoding: chunked

{"status":"ok"}

HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Date: Wed, 16 Dec 2026 18:15:36 GMT
Server: Kestrel
Transfer-Encoding: chunked

{"status":"ready","database":"ok"}
```

### 3.2 List Synthetic Student Families (`GET /api/student-families`)

```bash
curl -fsS -i http://127.0.0.1:8080/api/student-families
```

```text
HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Date: Wed, 16 Dec 2026 18:15:37 GMT
Server: Kestrel
Transfer-Encoding: chunked

{"items":[{"id":"00000000-0000-4000-8000-0000000000f5","name":"Synthetic Cultural Club","category":"cultural_club"},{"id":"00000000-0000-4000-8000-0000000000f3","name":"Synthetic Hackathon Family","category":"hackathon"},{"id":"00000000-0000-4000-8000-0000000000f2","name":"Synthetic Job Fair Family","category":"job_fair"},{"id":"00000000-0000-4000-8000-0000000000f1","name":"Synthetic Sports Family","category":"sports"},{"id":"00000000-0000-4000-8000-0000000000f4","name":"Synthetic Tech Club","category":"technical_club"}],"limit":20,"offset":0,"total":5}
```

### 3.3 Create Synthetic Activity (`POST /api/activities`)

```bash
curl -fsS -i -X POST http://127.0.0.1:8080/api/activities \
  -H 'Content-Type: application/json' \
  -d '{"student_family_id":"00000000-0000-4000-8000-0000000000f4","title":"Milestone B Cloud Architecture Workshop","starts_at":"2026-12-20T14:00:00Z","ends_at":"2026-12-20T16:00:00Z","venue":"Main Auditorium","seat_capacity":50}'
```

```text
HTTP/1.1 201 Created
Content-Type: application/json; charset=utf-8
Date: Wed, 16 Dec 2026 18:15:37 GMT
Server: Kestrel
Location: /api/activities/5ad9f12c-ec06-4200-8329-9cf1f0835637
Transfer-Encoding: chunked

{"id":"5ad9f12c-ec06-4200-8329-9cf1f0835637","student_family_id":"00000000-0000-4000-8000-0000000000f4","title":"Milestone B Cloud Architecture Workshop","starts_at":"2026-12-20T14:00:00Z","ends_at":"2026-12-20T16:00:00Z","venue":"Main Auditorium","seat_capacity":50,"registered_count":0,"status":"published"}
```

### 3.4 Retrieve Activities Before DB Restart (`GET /api/activities`)

```text
HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Date: Wed, 16 Dec 2026 18:15:38 GMT
Server: Kestrel
Transfer-Encoding: chunked

{"items":[{"id":"5ad9f12c-ec06-4200-8329-9cf1f0835637","student_family_id":"00000000-0000-4000-8000-0000000000f4","title":"Milestone B Cloud Architecture Workshop","starts_at":"2026-12-20T14:00:00Z","ends_at":"2026-12-20T16:00:00Z","venue":"Main Auditorium","seat_capacity":50,"registered_count":0,"status":"published"}],"limit":20,"offset":0,"total":1}
```

### 3.5 EBS Mount Verification & PostgreSQL Container Restart on `unicircle-db-ec2` (`<EC2_DB_PRIVATE_IP>`)

```text
Filesystem      Size  Used Avail Use% Mounted on
/dev/nvme1n1    9.8G   47M  9.2G   1% /mnt/db-data
drwxr-xr-x.  4 root root 4096 Dec 16 18:09 /mnt/db-data
drwx------. 19   70   70 4096 Dec 16 18:15 /mnt/db-data/postgres

CONTAINER ID   IMAGE                COMMAND                  CREATED         STATUS                            PORTS                               NAMES
7bb2e267f778   postgres:16-alpine   "docker-entrypoint.s…"   6 minutes ago   Up 5 seconds (health: starting)   <EC2_DB_PRIVATE_IP>:5432->5432/tcp  unicircle-db-1

db-1  | 2026-12-16 18:09:31.006 UTC [1] LOG:  starting PostgreSQL 16.16 on x86_64-pc-linux-musl, compiled by gcc (Alpine 15.2.0) 15.2.0, 64-bit
db-1  | 2026-12-16 18:09:31.029 UTC [1] LOG:  database system is ready to accept connections
db-1  | 2026-12-16 18:15:41.764 UTC [1] LOG:  received fast shutdown request
db-1  | 2026-12-16 18:15:41.779 UTC [55] LOG:  checkpoint starting: shutdown immediate
db-1  | 2026-12-16 18:15:41.798 UTC [55] LOG:  checkpoint complete: wrote 17 buffers (0.1%); 0 WAL file(s) added, 0 removed, 0 recycled; write=0.004 s, sync=0.006 s, total=0.022 s; ...
db-1  | 2026-12-16 18:15:41.803 UTC [1] LOG:  database system is shut down
db-1  |
db-1  | PostgreSQL Database directory appears to contain a database; Skipping initialization
db-1  |
db-1  | 2026-12-16 18:15:42.524 UTC [1] LOG:  starting PostgreSQL 16.16 on x86_64-pc-linux-musl, compiled by gcc (Alpine 15.2.0) 15.2.0, 64-bit
db-1  | 2026-12-16 18:15:42.538 UTC [28] LOG:  database system was shut down at 2026-12-16 18:15:41 UTC
db-1  | 2026-12-16 18:15:42.546 UTC [1] LOG:  database system is ready to accept connections
```

### 3.6 Persistence Verification & Container Logs After DB Restart

```text
# Immediate readiness check during brief post-restart reconnection (verifies structured 503 envelope):
HTTP/1.1 503 Service Unavailable
Content-Type: application/json; charset=utf-8
Date: Wed, 16 Dec 2026 18:15:48 GMT
Server: Kestrel
Transfer-Encoding: chunked

{"error":{"code":"DATABASE_UNAVAILABLE","message":"The database is not reachable."}}

# Persisted activity retrieved immediately from /mnt/db-data/postgres after DB restart:
HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Date: Wed, 16 Dec 2026 18:15:48 GMT
Server: Kestrel
Transfer-Encoding: chunked

{"items":[{"id":"5ad9f12c-ec06-4200-8329-9cf1f0835637","student_family_id":"00000000-0000-4000-8000-0000000000f4","title":"Milestone B Cloud Architecture Workshop","starts_at":"2026-12-20T14:00:00Z","ends_at":"2026-12-20T16:00:00Z","venue":"Main Auditorium","seat_capacity":50,"registered_count":0,"status":"published"}],"limit":20,"offset":0,"total":1}

# App EC2 container status & startup logs (unicircle-app-ec2, <EC2_APP_PUBLIC_IP> / <EC2_APP_PRIVATE_IP>):
CONTAINER ID   IMAGE               COMMAND                  CREATED         STATUS                   PORTS                      NAMES
a1f99329312e   unicircle-api:0.1   "dotnet UniCircle.Ap…"   3 minutes ago   Up 3 minutes (healthy)   127.0.0.1:8080->8080/tcp   unicircle-api-1

api-1  | info: UniCircle.Api.Database.Migrator[0]
api-1  |       Applied migration 001_initial_schema.sql
api-1  | info: UniCircle.Api.Database.SampleData[0]
api-1  |       Synthetic sample data ensured (5 student families)
api-1  | info: Microsoft.Hosting.Lifetime[14]
api-1  |       Now listening on: http://[::]:8080
api-1  | info: Microsoft.Hosting.Lifetime[0]
api-1  |       Application started. Press Ctrl+C to shut down.
api-1  | info: Microsoft.Hosting.Lifetime[0]
api-1  |       Hosting environment: Production
api-1  | info: Microsoft.Hosting.Lifetime[0]
api-1  |       Content root path: /app
api-1  | info: Activities[0]
api-1  |       Activity 5ad9f12c-ec06-4200-8329-9cf1f0835637 created in family 00000000-0000-4000-8000-0000000000f4
```

### 3.7 Post-Restart Healthy Status (`unicircle-db-1` & `/health/ready`)

```text
HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Date: Wed, 16 Dec 2026 18:16:34 GMT
Server: Kestrel
Transfer-Encoding: chunked

{"status":"ready","database":"ok"}

CONTAINER ID   IMAGE                COMMAND                  CREATED         STATUS                    PORTS                               NAMES
7bb2e267f778   postgres:16-alpine   "docker-entrypoint.s…"   7 minutes ago   Up 56 seconds (healthy)   <EC2_DB_PRIVATE_IP>:5432->5432/tcp  unicircle-db-1
```

### 3.8 Post-Verification Stopped State (`manage_instances.sh status`, Read-Only)

```bash
./infra/ec2/manage_instances.sh status
```

```text
[2026-12-16T18:36:32Z] EC2 instance status in us-east-1 (Project=CSE363):
------------------------------------------------------------------------------------------------------------------------
|                                                  DescribeInstances                                                   |
+-------------------+----------------------+-----------+----------+-------------+-----------------------+--------------+
|  unicircle-db-ec2 |  i-00987a0867cf5f129 |  t3.micro |  stopped |  us-east-1a |  <EC2_DB_PRIVATE_IP>  |  None        |
|  unicircle-app-ec2|  i-098f2d50376989004 |  t3.small |  stopped |  us-east-1a |  <EC2_APP_PRIVATE_IP> |  None        |
+-------------------+----------------------+-----------+----------+-------------+-----------------------+--------------+
sg-app (sg-026d4cdb0a5d7898f) TCP/22 allowlist: <OPERATOR_IP>/32
```

---

## 4. Individual Test Records (`TEST_RECORD_TEMPLATE.md` Format)

### Test Record: `M2-DEP-1 — Clean 2-EC2 Bootstrap, Health & Container Cooperation`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R6`: `unicircle-db-1` (`postgres:16-alpine`) on private `unicircle-db-ec2` and `unicircle-api-1` (`unicircle-api:0.1`) on public `unicircle-app-ec2` boot cleanly via `ec2-bootstrap.sh` / Docker Compose, reach `healthy`, bind strictly to `<EC2_DB_PRIVATE_IP>:5432` and `127.0.0.1:8080`, and pass `/health` + `/health/ready`. |
| **Input / Steps** | 1. Bootstrap Private DB EC2: `bash ~/ec2-bootstrap.sh --branch main --role db --db-ip <EC2_DB_PRIVATE_IP> --offline --env-file ~/.unicircle.env`<br>2. Bootstrap Public App EC2: `bash ~/ec2-bootstrap.sh --branch main --role app --db-ip <EC2_DB_PRIVATE_IP> --env-file ~/.unicircle.env`<br>3. Open SSH tunnel (`-L 8080:127.0.0.1:8080`), call `GET /health` and `GET /health/ready`, and inspect `docker ps` and `docker compose logs`. |
| **Expected Output** | Both hosts bootstrap cleanly (`ec2-bootstrap.sh` waits for `pg_isready` on DB and probes `/health/ready` on App), initial migration `001_initial_schema.sql` applies cleanly on first API startup, and `/health` + `/health/ready` return HTTP `200 OK`. |
| **Actual Result** | Initial DB bootstrap health was verified by `ec2-bootstrap.sh --role db` waiting for `pg_isready` before exiting `0` and by `unicircle-api-1` connecting over `<EC2_DB_PRIVATE_IP>:5432` to log `Applied migration 001_initial_schema.sql` (note: repeat-boot migration idempotency across multiple API starts was not exercised in this single-boot run). `unicircle-api-1` (`Up 3 minutes (healthy)`) served `200 OK` on `/health` (`{"status":"ok"}`) and `/health/ready` (`{"status":"ready","database":"ok"}`); note that the `unicircle-db-1 ... (healthy)` `docker ps` snippet in §3.7 was captured after the `M2-DEP-3` restart. |
| **Pass / Fail** | **`Pass`** |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_APP_EC2_DEPLOYMENT.md` §3.1, §3.6, §3.7 |

### Test Record: `M2-DEP-2 — End-to-End API Workflow Over SSH Port-Forward`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R2`/`R6`: complete synthetic vertical-slice API workflow (`GET /api/student-families`, `POST /api/activities`, `GET /api/activities`) over private App-to-DB VPC connectivity (`sg-app -> sg-db:5432`). |
| **Input / Steps** | Call `GET /api/student-families`, `POST /api/activities` (`"Milestone B Cloud Architecture Workshop"` in `00000000-0000-4000-8000-0000000000f4`), and `GET /api/activities` via `http://127.0.0.1:8080`. |
| **Expected Output** | `GET /api/student-families` returns `200 OK` (`total: 5`), `POST /api/activities` returns `201 Created` with a UUID `Location` header, and `GET /api/activities` returns `200 OK` (`total: 1`). |
| **Actual Result** | All three requests succeeded with expected HTTP status codes and payloads; created synthetic activity ID `5ad9f12c-ec06-4200-8329-9cf1f0835637` logged in `unicircle-api-1`. |
| **Pass / Fail** | **`Pass`** |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_APP_EC2_DEPLOYMENT.md` §3.2–§3.4, §3.6 |

### Test Record: `M2-DEP-3 — EBS Persistence Across DB Container Restart`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R4`/`R6` (`T3` groundwork): PostgreSQL data stored on `/mnt/db-data/postgres` (`/dev/nvme1n1`, `ext4`, `0700`, `70:70`) survives a `docker compose ... restart db` cycle without re-initialization or data loss, and the API recovers automatically. |
| **Input / Steps** | 1. Verify `/mnt/db-data` mount and `/mnt/db-data/postgres` permissions on `unicircle-db-ec2`.<br>2. Restart `db`: `sudo env EC2_DB_IP=<EC2_DB_PRIVATE_IP> docker compose --env-file ~/.unicircle.env -f compose.yaml -f infra/compose.ebs.yaml -f infra/compose.db-ec2.yaml restart db` and inspect PostgreSQL logs.<br>3. Re-query `GET /health/ready` and `GET /api/activities` via `unicircle-app-ec2`. |
| **Expected Output** | PostgreSQL skips database re-initialization, restarts cleanly to `(healthy)`, `GET /api/activities` still returns `5ad9f12c-ec06-4200-8329-9cf1f0835637`, and `GET /health/ready` returns `200 OK`. |
| **Actual Result** | Observed timeline: at `18:15:41Z` PostgreSQL received a fast shutdown; at `18:15:42Z` it logged `PostgreSQL Database directory appears to contain a database; Skipping initialization` and `database system is ready to accept connections`; at `18:15:48Z` (~6s later), the first `GET /health/ready` returned `503 Service Unavailable` (`DATABASE_UNAVAILABLE`) on the stale pooled connection, followed in the same second (`18:15:48Z`) by `GET /api/activities` returning `200 OK` with `5ad9f12c-ec06-4200-8329-9cf1f0835637` intact once Npgsql established a fresh connection; at `18:16:34Z`, the subsequent `GET /health/ready` returned `200 OK` (`{"status":"ready","database":"ok"}`) with `unicircle-db-1` showing `Up 56 seconds (healthy)`. |
| **Pass / Fail** | **`Pass`** |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_APP_EC2_DEPLOYMENT.md` §3.5–§3.7 |

### Test Record: `M2-DEP-4 — Post-Verification Credit Conservation (Learner Lab Hygiene)`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R8`: stop both EC2 hosts immediately after capturing verification evidence so Learner Lab credits are not consumed while idle. |
| **Input / Steps** | 1. Run `./infra/ec2/manage_instances.sh stop` from the workstation after verification completes.<br>2. Confirm `stopped` state and released ephemeral IPv4 via read-only `./infra/ec2/manage_instances.sh status`. |
| **Expected Output** | Both `unicircle-app-ec2` and `unicircle-db-ec2` show state `stopped` with `PublicIpAddress: None` while preserving the attached EBS volume. |
| **Actual Result** | Read-only `./infra/ec2/manage_instances.sh status` at `2026-12-16T18:36:32Z` confirmed both `unicircle-db-ec2` (`i-00987a0867cf5f129`) and `unicircle-app-ec2` (`i-098f2d50376989004`) are in `stopped` state with `PublicIpAddress: None` (redacted `DescribeInstances` output attached in §3.8). |
| **Pass / Fail** | **`Pass`** |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_APP_EC2_DEPLOYMENT.md` §3.8 (`2026-12-16T18:36:32Z`) |

---

## 5. Pre-Commit Redaction Checklist

- [x] Ephemeral public EC2 IPv4 replaced with `<EC2_APP_PUBLIC_IP>`
- [x] Private EC2 IPv4s replaced with `<EC2_APP_PRIVATE_IP>` and `<EC2_DB_PRIVATE_IP>`
- [x] Zero 12-digit AWS Account IDs, operator CIDRs, `.env` passwords, AWS keys, session tokens, or `.pem` contents
- [x] Only synthetic test data checked (5 seeded synthetic student families `00000000-0000-4000-8000-0000000000f1`–`f5` and 1 synthetic activity `5ad9f12c-ec06-4200-8329-9cf1f0835637`; zero real student PII or user accounts)
- [x] Raw capture `/tmp/milestone_b_deploy.log` removed and `gitleaks detect --source . --redact --no-banner` passed with 0 leaks
