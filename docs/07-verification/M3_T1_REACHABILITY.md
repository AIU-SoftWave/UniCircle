# Milestone C Verification Record — T1: Public Reachability & End-to-End User Workflow (`R1`)

- **Issue:** `#56` (`Refs #56`; `T3` persistence is added separately on this branch)
- **Requirement(s):** `R1` (EC2 Cloud Compute & Application Delivery)
- **Status:** **`PASS`** *(API workflow, HTTPS/TLS certificate issuer, and SPA delivery verified live; Orca browser fallback documented transparently below)*
- **Executed At (UTC):** `2026-12-17T06:59:10Z – 2026-12-17T07:00:53Z`
- **Environment / Commit:** AWS Academy Learner Lab (`us-east-1` / `us-east-1a`), 2-EC2 split stack (`unicircle-app-ec2` `i-06521d3f265c044db` `t3.small` + `unicircle-db-ec2` `i-09e81f11115a89f80` `t3.micro`) | Git SHA `01cd0de` (`origin/main`)
- **Evidence Files:**
  - [`docs/07-verification/evidence/m3/56/01-t1-dns-tls-spa-browser.txt`](./evidence/m3/56/01-t1-dns-tls-spa-browser.txt)
  - [`docs/07-verification/evidence/m3/56/02-t1-api-workflow.txt`](./evidence/m3/56/02-t1-api-workflow.txt)

---

## 1. Individual Test Record (`TEST_RECORD_TEMPLATE.md` §2 Format)

### Test Record: `T1 — Reachability: Deployed EC2 Application Reached & Student Workflow Completed`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`: a user reaches the deployed UniCircle application over its public HTTPS endpoint (`https://<APP_DOMAIN>/`), receives the Caddy-served SPA with a valid Let's Encrypt certificate, and completes a meaningful end-to-end workflow (login → browse published activities → register → verify in "My registrations" → cancel/cleanup → logout). |
| **Input / Steps** | 1. Checked public DNS (`cloudflare-dns.com/dns-query`) vs. WSL local stub (`getent hosts <APP_DOMAIN>`).<br>2. Attempted interactive UI walkthrough via Orca's built-in browser (`orca tab create` + `orca goto`, plus `--headless` fallback check).<br>3. Verified Let's Encrypt TLS certificate issuer via `openssl s_client -servername <APP_DOMAIN> -connect <EC2_APP_PUBLIC_IP>:443`.<br>4. Verified Caddy SPA delivery via `GET https://<APP_DOMAIN>/` (`--resolve <APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>`).<br>5. Executed the full student API workflow via `curl` with cookie jar in `/tmp` and `X-CSRF-TOKEN` header on mutating calls: `POST /api/auth/login` (`student1@example.test`) → `GET /api/activities` → `POST /api/activities/{id}/registrations` → `GET /api/users/me/registrations` → `DELETE /api/registrations/{id}` (cleanup) → `GET /api/users/me/registrations` (confirm `cancelled`) → `POST /api/auth/logout`. |
| **Expected Output** | - Public DNS resolves `<APP_DOMAIN>` to `<EC2_APP_PUBLIC_IP>`.<br>- Valid Let's Encrypt TLS certificate issued for `<APP_DOMAIN>`.<br>- `GET /` returns `HTTP/2 200` with `content-type: text/html; charset=utf-8` and UniCircle SPA HTML.<br>- Login returns `200` with `student1@example.test` and CSRF token; `GET /api/activities` returns `200` with published activity; `POST .../registrations` returns `201` (`status: "registered"`); `GET /api/users/me/registrations` returns `200` containing the registration; `DELETE /api/registrations/{id}` returns `204` (transitions status to `cancelled`); `POST /api/auth/logout` returns `204`. |
| **Actual Result** | `[measured]` All HTTP/TLS/SPA/API checks passed:<br>- Public Cloudflare DoH resolved `<APP_DOMAIN>` → `<EC2_APP_PUBLIC_IP>` (WSL local stub resolver returned `NXDOMAIN` exit `2` due to negative caching, so workstation `curl` used `--resolve <APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>`).<br>- **Orca Browser Note:** Desktop Orca browser navigation failed with `ERR_SOCKS_CONNECTION_FAILED (-120)` because its WSL-bridged proxy could not resolve `<APP_DOMAIN>` under the WSL stub `NXDOMAIN` cache, and `orca tab create --headless` returned `browser_unavailable` (`reason: "unconfigured"`). Per test procedure, documented the exact error and verified via the full `curl` API workflow + SPA + TLS checks.<br>- TLS cert issuer: `issuer=C=US, O=Let's Encrypt, CN=YE2` (`Dec 17 05:52:32 2026 GMT` – `Mar 17 05:52:31 2027 GMT`).<br>- `GET /` returned `HTTP/2 200`, `content-type: text/html; charset=utf-8`, `<title>UniCircle — Student Activity Hub</title>`.<br>- Student workflow: `POST /api/auth/login` → `200`; `GET /api/activities` → `200` (1 published activity `dc22f322-6d62-47c0-82cb-4d5fecc7164f`); `POST /api/activities/dc22f322-6d62-47c0-82cb-4d5fecc7164f/registrations` → `201` (registration `db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d`, `status: "registered"`); `GET /api/users/me/registrations` → `200` (listed registration); `DELETE /api/registrations/db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d` → `204` (confirmed `status: "cancelled"` with `cancelled_at`); `POST /api/auth/logout` → `204`. |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17` (`06:59:10Z – 07:00:53Z`) |
| **Evidence Ref** | [`01-t1-dns-tls-spa-browser.txt`](./evidence/m3/56/01-t1-dns-tls-spa-browser.txt), [`02-t1-api-workflow.txt`](./evidence/m3/56/02-t1-api-workflow.txt) |

---

## 2. Redacted Command / Output Snippets

### 2.1 TLS Certificate & SPA Root (`GET /`)

```text
# openssl s_client -servername "<APP_DOMAIN>" -connect "<EC2_APP_PUBLIC_IP>:443" </dev/null 2>/dev/null \
#   | openssl x509 -noout -subject -issuer -dates
subject=CN=<APP_DOMAIN>
issuer=C=US, O=Let's Encrypt, CN=YE2
notBefore=Dec 17 05:52:32 2026 GMT
notAfter=Mar 17 05:52:31 2027 GMT

# curl -sS -D - --resolve "<APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>" "https://<APP_DOMAIN>/" | head -n 16
HTTP/2 200
content-type: text/html; charset=utf-8
strict-transport-security: max-age=31536000; includeSubDomains
x-content-type-options: nosniff
...
<!doctype html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <title>UniCircle — Student Activity Hub</title>
```

### 2.2 End-to-End Student API Workflow (`student1@example.test`)

```text
POST /api/auth/login -> HTTP 200
{"user":{"id":"00000000-0000-4000-8000-000000000003","email":"student1@example.test","role":"student"},"csrf_token":"<REDACTED_CSRF_TOKEN>"}

GET /api/activities -> HTTP 200
{"id": "dc22f322-6d62-47c0-82cb-4d5fecc7164f", "title": "T4 Synthetic Rulebook Verification Activity", "status": "published", "registered_count": 0}

POST /api/activities/dc22f322-6d62-47c0-82cb-4d5fecc7164f/registrations -> HTTP 201
{"registration_id":"db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d","activity_id":"dc22f322-6d62-47c0-82cb-4d5fecc7164f","status":"registered"}

GET /api/users/me/registrations -> HTTP 200
{"items":[{"registration_id":"db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d","status":"registered","activity":{"id":"dc22f322-6d62-47c0-82cb-4d5fecc7164f","status":"published"}}],"total":1}

DELETE /api/registrations/db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d -> HTTP 204
POST /api/auth/logout -> HTTP 204
```

### 2.3 Orca Browser Availability Note

- Desktop browser (`orca tab create --url "https://<APP_DOMAIN>/"` + `orca goto`): returned `browser_error`: `ERR_SOCKS_CONNECTION_FAILED (-120) loading 'https://<APP_DOMAIN>/'` (WSL stub resolver returned `NXDOMAIN`, breaking the browser's WSL-bridged proxy resolution).
- Headless browser (`orca tab create --headless --url "https://<APP_DOMAIN>/"`): returned `browser_unavailable` (`reason: "unconfigured"`).
- No screenshots were fabricated; the exact diagnostic errors are recorded in [`01-t1-dns-tls-spa-browser.txt`](./evidence/m3/56/01-t1-dns-tls-spa-browser.txt).

---

## 3. Pre-Commit Redaction Checklist

- [x] Real domain replaced with `<APP_DOMAIN>`; public IPv4 replaced with `<EC2_APP_PUBLIC_IP>`
- [x] Zero passwords, cookies, CSRF tokens (`<REDACTED_CSRF_TOKEN>`), AWS keys, session tokens, or 12-digit AWS Account IDs committed
- [x] Synthetic user (`student1@example.test`) and synthetic GUIDs only; temporary cookie jar in `/tmp/t1_raw/` deleted after run
