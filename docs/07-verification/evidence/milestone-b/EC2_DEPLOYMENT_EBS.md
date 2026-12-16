# Milestone B Evidence Snapshot — 2-EC2 Deployment, Vertical-Slice Workflow & EBS Persistence (`R1`, `R2`, `R4`, `R6`, `R8`)

- **Source:** Merged Issue [#26](https://github.com/AIU-SoftWave/UniCircle/issues/26) / PR [#79](https://github.com/AIU-SoftWave/UniCircle/pull/79) verification record [`../../M2_APP_EC2_DEPLOYMENT.md`](../../M2_APP_EC2_DEPLOYMENT.md)
- **Executor / Date:** `@Omaral-Mukhtar` · `2026-12-16T18:09Z`–`18:16Z` (live AWS Academy Learner Lab, `us-east-1` / `us-east-1a`); post-run stop check at `18:36:32Z`
- **Canonical Record:** [`../../M2_APP_EC2_DEPLOYMENT.md`](../../M2_APP_EC2_DEPLOYMENT.md)
- **Status:** **`Passed`** for `M2-DEP-1`, `M2-DEP-2`, `M2-DEP-3`, `M2-DEP-4` (`[measured]`); public HTTPS reverse proxy and full EC2 stop/start application recovery remain pending M3

> **Snapshot & Redaction Note:** Extracted from the merged canonical record; AWS instance IDs and private IPv4s normalized to placeholders (`<APP_INSTANCE_ID>`, `<DB_INSTANCE_ID>`, `<EC2_APP_PRIVATE_IP>`, `<EC2_DB_PRIVATE_IP>`), ephemeral public IP masked as `<EC2_APP_PUBLIC_IP>`. Only synthetic seeded families and one synthetic activity are present. No secrets or PII. This snapshot is not a new live run by Issue #27.

---

## 1. Deployment Summary (`[measured]`)

| Item | Observed Result | Evidence Tag |
| :--- | :--- | :---: |
| Topology | 2-EC2 split (`unicircle-app-ec2` public + `unicircle-db-ec2` private) bootstrapped via `ec2-bootstrap.sh` and Docker Compose from Git | `[measured]` |
| App container | `unicircle-api-1` (`unicircle-api:0.1`, .NET 10 Alpine, non-root), `Up 3 minutes (healthy)`, strictly `127.0.0.1:8080->8080/tcp` | `[measured]` |
| DB container | `unicircle-db-1` (`postgres:16-alpine`, PostgreSQL `16.16`), bound strictly to `<EC2_DB_PRIVATE_IP>:5432->5432/tcp` | `[measured]` |
| EBS mount | `/dev/nvme1n1` (`ext4`, `9.8G`, `47M` used, `9.2G` avail) mounted at `/mnt/db-data`; `/mnt/db-data/postgres` mode `0700`, UID/GID `70:70` | `[measured]` |
| Migrations & synthetic seed | `001_initial_schema.sql` applied; 5 synthetic student families ensured | `[measured]` |
| Health & readiness | `GET /health` -> `200 OK` `{"status":"ok"}`; `GET /health/ready` -> `200 OK` `{"status":"ready","database":"ok"}` via SSH port-forward `127.0.0.1:8080` | `[measured]` |
| End-to-end workflow | `POST /api/activities` -> `201 Created` (`5ad9f12c-ec06-4200-8329-9cf1f0835637`); `GET /api/activities` -> `200 OK` (`total: 1`) before and after DB restart | `[measured]` |
| DB container restart recovery | `18:15:41Z` fast shutdown -> `18:15:42Z` PG ready (`Skipping initialization`) -> `18:15:48Z` `/health/ready` transient `503 DATABASE_UNAVAILABLE` then `GET /api/activities` `200 OK` -> `18:16:34Z` `/health/ready` `200 OK`; DB container `Up 56 seconds (healthy)` | `[measured]` |
| Post-run credit hygiene | Both instances `stopped` with `PublicIpAddress: None` via read-only `./infra/ec2/manage_instances.sh status` at `2026-12-16T18:36:32Z` | `[measured]` |

---

## 2. Redacted Live Verification Excerpts

### 2.1 Health & Readiness (via SSH Port-Forward)

```text
HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Server: Kestrel

{"status":"ok"}

HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Server: Kestrel

{"status":"ready","database":"ok"}
```

### 2.2 Synthetic Student Families & Activity Workflow

```text
GET /api/student-families -> 200 OK
{"items":[
  {"id":"00000000-0000-4000-8000-0000000000f5","name":"Synthetic Cultural Club","category":"cultural_club"},
  {"id":"00000000-0000-4000-8000-0000000000f3","name":"Synthetic Hackathon Family","category":"hackathon"},
  {"id":"00000000-0000-4000-8000-0000000000f2","name":"Synthetic Job Fair Family","category":"job_fair"},
  {"id":"00000000-0000-4000-8000-0000000000f1","name":"Synthetic Sports Family","category":"sports"},
  {"id":"00000000-0000-4000-8000-0000000000f4","name":"Synthetic Tech Club","category":"technical_club"}],
  "limit":20,"offset":0,"total":5}

POST /api/activities -> 201 Created
Location: /api/activities/5ad9f12c-ec06-4200-8329-9cf1f0835637
{"id":"5ad9f12c-ec06-4200-8329-9cf1f0835637","student_family_id":"00000000-0000-4000-8000-0000000000f4","title":"Milestone B Cloud Architecture Workshop","starts_at":"2026-12-20T14:00:00Z","ends_at":"2026-12-20T16:00:00Z","venue":"Main Auditorium","seat_capacity":50,"registered_count":0,"status":"published"}

GET /api/activities -> 200 OK
{"items":[{"id":"5ad9f12c-ec06-4200-8329-9cf1f0835637","student_family_id":"00000000-0000-4000-8000-0000000000f4","title":"Milestone B Cloud Architecture Workshop",...}],"limit":20,"offset":0,"total":1}
```

### 2.3 EBS Mount & PostgreSQL Restart on `unicircle-db-ec2`

```text
Filesystem      Size  Used Avail Use% Mounted on
/dev/nvme1n1    9.8G   47M  9.2G   1% /mnt/db-data
drwx------. 19   70   70 4096 Dec 16 18:15 /mnt/db-data/postgres

CONTAINER ID   IMAGE                COMMAND                  STATUS                    PORTS                               NAMES
<db-container> postgres:16-alpine   "docker-entrypoint.s…"   Up 5 seconds (health: starting)   <EC2_DB_PRIVATE_IP>:5432->5432/tcp  unicircle-db-1

db-1  | 2026-12-16 18:09:31.006 UTC [1] LOG:  starting PostgreSQL 16.16 on x86_64-pc-linux-musl
db-1  | 2026-12-16 18:15:41.764 UTC [1] LOG:  received fast shutdown request
db-1  | 2026-12-16 18:15:41.803 UTC [1] LOG:  database system is shut down
db-1  | PostgreSQL Database directory appears to contain a database; Skipping initialization
db-1  | 2026-12-16 18:15:42.524 UTC [1] LOG:  starting PostgreSQL 16.16 on x86_64-pc-linux-musl
db-1  | 2026-12-16 18:15:42.546 UTC [1] LOG:  database system is ready to accept connections
```

### 2.4 Automatic Recovery After DB Restart

```text
# Immediate post-restart readiness check (stale pooled connection)
HTTP/1.1 503 Service Unavailable
{"error":{"code":"DATABASE_UNAVAILABLE","message":"The database is not reachable."}}

# Persisted activity retrieved from /mnt/db-data/postgres after DB restart
HTTP/1.1 200 OK
{"items":[{"id":"5ad9f12c-ec06-4200-8329-9cf1f0835637","title":"Milestone B Cloud Architecture Workshop",...}],"total":1}

# Subsequent readiness check
HTTP/1.1 200 OK
{"status":"ready","database":"ok"}

CONTAINER ID   IMAGE                COMMAND                  STATUS                  PORTS                               NAMES
<db-container> postgres:16-alpine   "docker-entrypoint.s…"   Up 56 seconds (healthy) <EC2_DB_PRIVATE_IP>:5432->5432/tcp  unicircle-db-1
```

### 2.5 Post-Run Stopped State (`manage_instances.sh status`, Read-Only)

```text
[2026-12-16T18:36:32Z] EC2 instance status in us-east-1 (Project=CSE363):
| unicircle-db-ec2   | <DB_INSTANCE_ID>  | t3.micro | stopped | us-east-1a | <EC2_DB_PRIVATE_IP>  | None |
| unicircle-app-ec2  | <APP_INSTANCE_ID> | t3.small | stopped | us-east-1a | <EC2_APP_PRIVATE_IP> | None |
sg-app (<SG_APP_ID>) TCP/22 allowlist: <OPERATOR_IP>/32
```

---

## 3. Interpretation & Limitations

- **Measured (`[measured]`):** Both containers ran healthy on separate EC2 hosts; DB port is reachable only on the private VPC IP (`sg-app -> sg-db`); API served synthetic workflow over an SSH port-forward; data persisted across DB container restart via `/mnt/db-data/postgres`; API recovered automatically after a brief transient `503`; both instances were stopped afterward with no public IPv4.
- **Not claimed:** Public HTTPS reachability (`T1` / `T6-A1`), Caddy 2 reverse proxy, authentication, full EC2 stop/start application recovery, and official `T1`–`T8` pass records are not claimed here.
- **Operational note:** API is reached through SSH port-forward at loopback `127.0.0.1:8080` in this milestone; the public domain/HTTPS endpoint remains a Milestone C deliverable.
