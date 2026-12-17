# Milestone C Verification Record — T8: Operational Failure Diagnosis, Recovery & R8 Observability (`R8`)

- **Issue:** `Closes #61`
- **Requirement(s):** `R8` (Operations, Reliability, Observability & Failure Recovery; NFR-08 target `< 5 min`)
- **Status:** **`PASS`** *(injected DB container outage detected in `4s`, diagnosed in `11s`, and fully recovered in `29s` — well within the `< 5 min` NFR-08 target)*
- **Executed At (UTC):** `2026-12-17T07:39:19Z – 2026-12-17T07:40:04Z`
- **Environment / Commit:** AWS Academy Learner Lab (`us-east-1` / `us-east-1a`), 2-EC2 split stack (`unicircle-app-ec2` `i-06521d3f265c044db` `t3.small` + `unicircle-db-ec2` `i-09e81f11115a89f80` `t3.micro`) | Branch `test/61-t8-failure-recovery`
- **Evidence Files:**
  - [`docs/07-verification/evidence/m3/61/01-t8-baseline-observability.txt`](./evidence/m3/61/01-t8-baseline-observability.txt)
  - [`docs/07-verification/evidence/m3/61/02-t8-failure-diagnosis-recovery.txt`](./evidence/m3/61/02-t8-failure-diagnosis-recovery.txt)

---

## 1. Individual Test Record (`TEST_RECORD_TEMPLATE.md` §2 Format)

### Test Record: `T8 — Operational Failure: Diagnose Stopped DB Container, Correlate Metrics/Logs & Recover`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R8` & NFR-08 (`< 5 min` recovery): capture baseline observability (`docker stats`, EC2 status checks, CloudWatch `CPUUtilization`), inject a realistic failure (`docker stop unicircle-db-1`), detect and diagnose the fault across HTTPS responses, `/health/ready`, API logs, `docker ps -a`, and EC2 status checks, recover the database container cleanly, and record `[measured]` time to detect and time to recover. |
| **Input / Steps** | 1. **Baseline:** Verified HTTPS `/health` (`200`) and logged-in `GET /api/activities` (`200`), captured `docker stats --no-stream` on both hosts, `aws ec2 describe-instance-status` for both instances, and 1-hour 5-min CloudWatch `CPUUtilization` metrics (free basic monitoring) for both instances.<br>2. **Inject Failure (`T0`):** Ran `sudo docker stop unicircle-db-1` on `unicircle-db-ec2`.<br>3. **Detect & Diagnose:** Probed HTTPS `GET /api/activities`, app-host loopback `http://127.0.0.1:8080/health/ready`, `sudo docker logs --tail 25 unicircle-api-1`, DB-host `sudo docker ps -a`, and `aws ec2 describe-instance-status`.<br>4. **Recover (`T_recovered`):** Ran `docker compose --env-file ~/.unicircle.env -f compose.yaml -f infra/compose.ebs.yaml -f infra/compose.db-ec2.yaml up -d --wait db` on `unicircle-db-ec2`, then verified loopback `/health/ready` → `200` and HTTPS `GET /api/activities` → `200`. |
| **Expected Output** | - Baseline healthy (`200`), EC2 status `ok`/`ok`, CloudWatch metrics and `docker stats` recorded.<br>- During outage: HTTPS API call fails gracefully (`503`), `/health/ready` returns `503`, `unicircle-api-1` logs DB connection errors, DB host `docker ps -a` shows `Exited (0)`, while EC2 status checks remain `ok`/`ok` (isolating fault to the container layer).<br>- After `docker compose up -d --wait db`: `unicircle-db-1` returns to `healthy`, `/health/ready` returns `200` (`{"status":"ready","database":"ok"}`), and HTTPS `GET /api/activities` returns `200` in `< 300s`. |
| **Actual Result** | `[measured]` All baseline, fault-isolation, and recovery checks passed:<br>- **Baseline:** `/health` `200`, `/api/activities` `200` (`total: 2`), `docker stats` showed low steady-state footprint (`proxy` `10.57 MiB`, `api` `46.55 MiB`, `db` `40.14 MiB`), EC2 checks `ok`/`ok`, and 12 CloudWatch 5-min `CPUUtilization` datapoints returned for both hosts.<br>- **Fault isolation (`+4s` to `+11s`):** HTTPS `GET /api/activities` returned `HTTP 503` (`DATABASE_UNAVAILABLE`), loopback `/health/ready` returned `HTTP 503`, `unicircle-api-1` logged `Npgsql` `SqlState: 57P01` (`terminating connection due to administrator command`), `docker ps -a` showed `unicircle-db-1` `Exited (0) 7 seconds ago`, and `describe-instance-status` remained `ok`/`ok` on both EC2 instances.<br>- **Recovery (`+12s` to `+29s`):** `docker compose up -d --wait db` brought `unicircle-db-1` back to `Up 10 seconds (healthy)`, `/health/ready` returned `HTTP 200` (`{"status":"ready","database":"ok"}`), and HTTPS `GET /api/activities` returned `HTTP 200` (`total: 2`).<br>- **Measured timings:** Time to Detect = `4s`, Time to Diagnose = `11s`, Recovery Action = `17s`, Total Time to Recover = **`29s`** (`< 300s` NFR-08 target). |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17` (`07:39:19Z – 2026-12-17T07:40:04Z`) |
| **Evidence Ref** | [`01-t8-baseline-observability.txt`](./evidence/m3/61/01-t8-baseline-observability.txt), [`02-t8-failure-diagnosis-recovery.txt`](./evidence/m3/61/02-t8-failure-diagnosis-recovery.txt) |

---

## 2. `[measured]` Failure & Recovery Timeline (Target `< 5 min`, NFR-08)

| UTC Timestamp | Elapsed (`Δt`) | Event / Observation | Evidence Tag | Result |
| :--- | :---: | :--- | :---: | :--- |
| `2026-12-17T07:39:35Z` | `+0s` (`T0`) | Injected failure: `sudo docker stop unicircle-db-1` on `unicircle-db-ec2` | `[measured]` | Container stopped cleanly |
| `2026-12-17T07:39:39Z` | `+4s` | **Detected:** HTTPS `GET /api/activities` returned `HTTP 503` (`DATABASE_UNAVAILABLE`) | `[measured]` | **Time to Detect = `4s`** |
| `2026-12-17T07:39:39Z` | `+4s` | App EC2 loopback `http://127.0.0.1:8080/health/ready` returned `HTTP 503` | `[measured]` | Readiness probe failed as designed |
| `2026-12-17T07:39:41Z` | `+6s` | `unicircle-api-1` logs showed `Npgsql` `FATAL` `SqlState: 57P01` | `[measured]` | Root cause linked to DB disconnect |
| `2026-12-17T07:39:43Z` | `+8s` | DB EC2 `docker ps -a` showed `unicircle-db-1` `Exited (0) 7 seconds ago` | `[measured]` | Stopped DB container confirmed |
| `2026-12-17T07:39:46Z` | `+11s` | `aws ec2 describe-instance-status` showed both instances `ok`/`ok` | `[measured]` | **Time to Diagnose = `11s`** (container fault, not EC2) |
| `2026-12-17T07:39:47Z` | `+12s` | Executed `docker compose ... up -d --wait db` on `unicircle-db-ec2` | `[measured]` | Recovery initiated |
| `2026-12-17T07:40:04Z` | `+29s` (`T_rec`) | `unicircle-db-1` `healthy`; `/health/ready` `200` (`database: ok`); HTTPS `GET /api/activities` `200` | `[measured]` | **Total Time to Recover = `29s`** (`< 300s` PASS) |

---

## 3. Pre-Commit Redaction Checklist

- [x] Real domain (`<APP_DOMAIN>`), public IP (`<EC2_APP_PUBLIC_IP>`), and private DB IP (`<EC2_DB_PRIVATE_IP>`) redacted
- [x] Zero 12-digit AWS Account IDs, passwords, cookies, CSRF tokens, or `.pem` contents committed
- [x] Only synthetic user (`student1@example.test`) and basic free CloudWatch metrics used
