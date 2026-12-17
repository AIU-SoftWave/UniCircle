# Milestone C Verification Record — T2: Multi-Container Cooperation & Health (`R6`)

- **Issue:** `#56` (`Refs #56`; `T3` persistence is added separately on this branch)
- **Requirement(s):** `R6` (Docker Complete Multi-Container Solution: Compose cooperation, status, health checks, logs)
- **Status:** **`PASS`** *(non-destructive live verification across `unicircle-app-ec2` and `unicircle-db-ec2`)*
- **Executed At (UTC):** `2026-12-17T07:01:57Z – 2026-12-17T07:02:19Z`
- **Environment / Commit:** AWS Academy Learner Lab (`us-east-1` / `us-east-1a`), 2-EC2 split stack (`unicircle-app-ec2` `i-06521d3f265c044db` `t3.small` + `unicircle-db-ec2` `i-09e81f11115a89f80` `t3.micro`) | Git SHA `01cd0de` (`origin/main`)
- **Evidence Files:**
  - [`docs/07-verification/evidence/m3/56/03-t2-app-host-compose-and-logs.txt`](./evidence/m3/56/03-t2-app-host-compose-and-logs.txt)
  - [`docs/07-verification/evidence/m3/56/04-t2-db-host-compose-and-socket.txt`](./evidence/m3/56/04-t2-db-host-compose-and-socket.txt)

---

## 1. Individual Test Record (`TEST_RECORD_TEMPLATE.md` §2 Format)

### Test Record: `T2 — Container Cooperation: Proxy -> API -> Private DB, Health Checks & Logs`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R6`: Compose services (`unicircle-proxy-1`, `unicircle-api-1`, and `unicircle-db-1`) run with `healthy` Docker healthchecks, cooperate across tiers (`proxy` → `api` over internal Docker network; `api` → `db` over private VPC path), emit real logs for handled requests, and keep PostgreSQL bound strictly to `<EC2_DB_PRIVATE_IP>:5432`. |
| **Input / Steps** | 1. **Proxy → API:** Sent `curl --resolve <APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>` to `https://<APP_DOMAIN>/health` and `https://<APP_DOMAIN>/api/activities` through Caddy.<br>2. **App EC2 (`unicircle-app-ec2`):** Ran read-only `sudo docker ps --format`, `sudo docker compose ... ps`, `sudo docker inspect --format '{{.State.Health.Status}}'` for `unicircle-api-1` and `unicircle-proxy-1`, loopback `curl -sS -i http://127.0.0.1:8080/health/ready` (`api` → `db`), and `sudo docker logs --tail 20` for both `unicircle-proxy-1` and `unicircle-api-1`.<br>3. **DB EC2 (`unicircle-db-ec2` via bastion SSH ProxyCommand):** Ran read-only `sudo docker ps --format`, `sudo docker inspect --format '{{.State.Health.Status}}' unicircle-db-1`, `sudo docker logs --tail 20 unicircle-db-1`, and `sudo ss -ltnp \| grep 5432`. |
| **Expected Output** | - All three containers (`unicircle-proxy-1`, `unicircle-api-1`, `unicircle-db-1`) report `healthy`.<br>- Requests through Caddy include `via: 1.1 Caddy` and return API JSON responses; `unicircle-api-1` logs show the matching handled requests (`student1@example.test` sign-in, registration, cancellation, sign-out).<br>- Loopback `http://127.0.0.1:8080/health/ready` returns `HTTP/1.1 200 OK` with `{"status":"ready","database":"ok"}`.<br>- `unicircle-db-1` logs confirm PostgreSQL 16 is accepting connections, and `ss -ltnp \| grep 5432` shows port `5432` bound exclusively to `<EC2_DB_PRIVATE_IP>:5432` (never `0.0.0.0`). |
| **Actual Result** | `[measured]` Every check passed without restarting or modifying any container:<br>- **App EC2 status & health:** `unicircle-api-1` (`healthy`, `127.0.0.1:8080->8080/tcp`) and `unicircle-proxy-1` (`healthy`, `80/443`) confirmed via `docker ps`, `docker compose ps`, and `docker inspect`.<br>- **Proxy → API:** `GET https://<APP_DOMAIN>/health` returned `HTTP/2 200` (`via: 1.1 Caddy`, `{"status":"ok"}`); `GET https://<APP_DOMAIN>/api/activities` returned `HTTP/2 401` (`via: 1.1 Caddy`, `{"error":{"code":"UNAUTHENTICATED","message":"Sign in to use this endpoint."}}`). `unicircle-api-1` logs recorded the exact T1 workflow (`User 00000000-0000-4000-8000-000000000003 signed in`, `registered for activity dc22f322-6d62-47c0-82cb-4d5fecc7164f`, `cancelled registration db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d`, `signed out`); `unicircle-proxy-1` logs showed Caddy's 15s healthcheck probes (`GET 127.0.0.1:2019/config/`).<br>- **API → DB:** `curl -sS -i http://127.0.0.1:8080/health/ready` returned `HTTP/1.1 200 OK`, `Server: Kestrel`, `{"status":"ready","database":"ok"}`.<br>- **DB EC2 status, logs & socket:** `unicircle-db-1` (`postgres:16-alpine`) reported `healthy`; logs showed PostgreSQL 16.16 `database system is ready to accept connections` and healthy checkpoint; `sudo ss -ltnp \| grep 5432` showed `LISTEN 0 4096 <EC2_DB_PRIVATE_IP>:5432 0.0.0.0:* users:(("docker-proxy",pid=29869,fd=5))`. |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17` (`07:01:57Z – 07:02:19Z`) |
| **Evidence Ref** | [`03-t2-app-host-compose-and-logs.txt`](./evidence/m3/56/03-t2-app-host-compose-and-logs.txt), [`04-t2-db-host-compose-and-socket.txt`](./evidence/m3/56/04-t2-db-host-compose-and-socket.txt) |

---

## 2. Redacted Command / Output Snippets

### 2.1 App EC2 (`unicircle-app-ec2`): Compose Status, Health & API → DB Readiness

```text
# sudo docker compose --env-file ~/.unicircle.env -f compose.yaml -f infra/compose.app-ec2.yaml ps
NAME                IMAGE                 COMMAND                  SERVICE   CREATED          STATUS                    PORTS
unicircle-api-1     unicircle-api:0.1     "dotnet UniCircle.Ap…"   api       10 minutes ago   Up 10 minutes (healthy)   127.0.0.1:8080->8080/tcp
unicircle-proxy-1   unicircle-proxy:0.1   "caddy run --config …"   proxy     10 minutes ago   Up 10 minutes (healthy)   0.0.0.0:80->80/tcp, [::]:80->80/tcp, 0.0.0.0:443->443/tcp, [::]:443->443/tcp, 0.0.0.0:443->443/udp, [::]:443->443/udp, 2019/tcp

# sudo docker inspect --format '{{.State.Health.Status}}' unicircle-api-1 unicircle-proxy-1
unicircle-api-1: healthy
unicircle-proxy-1: healthy

# curl -sS -i http://127.0.0.1:8080/health/ready
HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Server: Kestrel

{"status":"ready","database":"ok"}
```

### 2.2 Proxy → API Forwarding & Matching API Log Lines

```text
# curl -sS -i --resolve "<APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>" "https://<APP_DOMAIN>/api/activities"
HTTP/2 401
via: 1.1 Caddy
content-type: application/json; charset=utf-8
{"error":{"code":"UNAUTHENTICATED","message":"Sign in to use this endpoint."}}

# sudo docker logs --tail 20 unicircle-api-1 (excerpt matching T1 requests proxied through Caddy)
info: Auth[0]
      User 00000000-0000-4000-8000-000000000003 signed in with role student
info: Registrations[0]
      Student 00000000-0000-4000-8000-000000000003 registered for activity dc22f322-6d62-47c0-82cb-4d5fecc7164f (registration db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d)
info: Registrations[0]
      Student 00000000-0000-4000-8000-000000000003 cancelled registration db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d
info: Auth[0]
      User 00000000-0000-4000-8000-000000000003 signed out
```

### 2.3 DB EC2 (`unicircle-db-ec2`): Container Health & Private-Only Socket Binding

```text
# sudo docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"
NAMES            IMAGE                STATUS                    PORTS
unicircle-db-1   postgres:16-alpine   Up 13 minutes (healthy)   <EC2_DB_PRIVATE_IP>:5432->5432/tcp

# sudo docker inspect --format '{{.State.Health.Status}}' unicircle-db-1
unicircle-db-1: healthy

# sudo ss -ltnp | grep 5432
LISTEN 0      4096       <EC2_DB_PRIVATE_IP>:5432       0.0.0.0:*    users:(("docker-proxy",pid=29869,fd=5))
```

---

## 3. Pre-Commit Redaction Checklist

- [x] Real domain (`<APP_DOMAIN>`), public IPv4 (`<EC2_APP_PUBLIC_IP>`), private IPv4s (`<EC2_APP_PRIVATE_IP>`, `<EC2_DB_PRIVATE_IP>`), and client IPs (`<CLIENT_IP>`) redacted
- [x] Zero 12-digit AWS Account IDs, passwords, cookies, tokens, `.env` contents, or `.pem` contents
- [x] Strictly non-destructive read-only inspection (no containers or instances stopped, restarted, or modified)
