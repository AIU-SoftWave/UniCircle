# Milestone C Verification Record — T1: Public Reachability & End-to-End User Workflow (`R1`)

- **Issue:** `#56` (`Refs #56`; `T3` persistence is added separately on this branch)
- **Requirement(s):** `R1` (EC2 Cloud Compute & Application Delivery)
- **Status:** **`PASS`** *(real headless Chromium browser workflow with 5 screenshots + full `curl` API transcript + Let's Encrypt TLS & SPA delivery all verified live)*
- **Executed At (UTC):** `2026-12-17T06:59:10Z – 2026-12-17T07:00:53Z` (TLS/SPA/curl) · `2026-12-17T07:13:34Z – 2026-12-17T07:13:38Z` (headless Chromium Playwright browser workflow)
- **Environment / Commit:** AWS Academy Learner Lab (`us-east-1` / `us-east-1a`), 2-EC2 split stack (`unicircle-app-ec2` `i-06521d3f265c044db` `t3.small` + `unicircle-db-ec2` `i-09e81f11115a89f80` `t3.micro`) | Git SHA `01cd0de` (`origin/main`)
- **Evidence Files:**
  - [`docs/07-verification/evidence/m3/56/01-t1-dns-tls-spa-browser.txt`](./evidence/m3/56/01-t1-dns-tls-spa-browser.txt)
  - [`docs/07-verification/evidence/m3/56/02-t1-api-workflow.txt`](./evidence/m3/56/02-t1-api-workflow.txt)
  - [`t1-01-login.png`](./evidence/m3/56/t1-01-login.png) · [`t1-02-activities.png`](./evidence/m3/56/t1-02-activities.png) · [`t1-03-activity-detail.png`](./evidence/m3/56/t1-03-activity-detail.png) · [`t1-04-registered.png`](./evidence/m3/56/t1-04-registered.png) · [`t1-05-my-registrations.png`](./evidence/m3/56/t1-05-my-registrations.png)

---

## 1. Individual Test Record (`TEST_RECORD_TEMPLATE.md` §2 Format)

### Test Record: `T1 — Reachability: Deployed EC2 Application Reached & Student Workflow Completed`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`: a user reaches the deployed UniCircle application over its public HTTPS endpoint (`https://<APP_DOMAIN>/`), receives the Caddy-served SPA with a valid Let's Encrypt certificate, and completes a meaningful end-to-end workflow (login → browse published activities → register → verify in "My registrations" → cancel/cleanup → logout). |
| **Input / Steps** | 1. Checked public DNS (`cloudflare-dns.com/dns-query`) vs. WSL local stub (`getent hosts <APP_DOMAIN>`).<br>2. Executed the full interactive SPA workflow in headless Chromium (`mcr.microsoft.com/playwright/python:v1.49.0-noble`, viewport `1280×800`, TLS verification enabled, `--host-resolver-rules="MAP <APP_DOMAIN> <EC2_APP_PUBLIC_IP>"`): opened `https://<APP_DOMAIN>/`, signed in as `student1@example.test`, browsed activities, opened activity detail, registered for the published activity, opened "My Registrations", and cancelled the registration to leave state clean; captured 5 PNG screenshots.<br>3. Verified Let's Encrypt TLS certificate issuer via `openssl s_client -servername <APP_DOMAIN> -connect <EC2_APP_PUBLIC_IP>:443`.<br>4. Verified Caddy SPA delivery via `GET https://<APP_DOMAIN>/` (`--resolve <APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>`).<br>5. Executed the matching full student API workflow via `curl` with cookie jar in `/tmp` and `X-CSRF-TOKEN` header on mutating calls: `POST /api/auth/login` (`student1@example.test`) → `GET /api/activities` → `POST /api/activities/{id}/registrations` → `GET /api/users/me/registrations` → `DELETE /api/registrations/{id}` (cleanup) → `GET /api/users/me/registrations` (confirm `cancelled`) → `POST /api/auth/logout`. |
| **Expected Output** | - Public DNS resolves `<APP_DOMAIN>` to `<EC2_APP_PUBLIC_IP>`.<br>- Valid Let's Encrypt TLS certificate issued for `<APP_DOMAIN>`.<br>- `GET /` returns `HTTP/2 200` with `content-type: text/html; charset=utf-8` and UniCircle SPA HTML.<br>- Headless Chromium completes login, activity list, activity detail, registration confirmation, and "My Registrations" views over HTTPS with zero TLS errors.<br>- Login returns `200` with `student1@example.test` and CSRF token; `GET /api/activities` returns `200` with published activity; `POST .../registrations` returns `201` (`status: "registered"`); `GET /api/users/me/registrations` returns `200` containing the registration; `DELETE /api/registrations/{id}` returns `204` (transitions status to `cancelled`); `POST /api/auth/logout` returns `204`. |
| **Actual Result** | `[measured]` All browser, HTTP, TLS, SPA, and API checks passed:<br>- Public Cloudflare DoH resolved `<APP_DOMAIN>` → `<EC2_APP_PUBLIC_IP>` (the workstation's default ISP/router DNS resolver behind Windows returned `NXDOMAIN` exit `2`, which blocked the Orca desktop browser with `ERR_SOCKS_CONNECTION_FAILED (-120)`).<br>- **Headless Chromium (Playwright):** Completed all 6 steps (`2026-12-17T07:13:34Z – 07:13:38Z`) with strict TLS/SNI verification (`ignore_https_errors=False`) and captured 5 clean `1280×800` PNGs (`56–94 KB` each, zero domain/IP visible): login → activity list → activity detail → registration confirmation (`1 / 40 seats taken`, `39 left`) → My Registrations (`registered` badge) → cancelled cleanly.<br>- TLS cert issuer: `issuer=C=US, O=Let's Encrypt, CN=YE2` (`Dec 17 05:52:32 2026 GMT` – `Mar 17 05:52:31 2027 GMT`).<br>- `GET /` returned `HTTP/2 200`, `content-type: text/html; charset=utf-8`, `<title>UniCircle — Student Activity Hub</title>`.<br>- Student `curl` workflow: `POST /api/auth/login` → `200`; `GET /api/activities` → `200` (1 published activity `dc22f322-6d62-47c0-82cb-4d5fecc7164f`); `POST /api/activities/dc22f322-6d62-47c0-82cb-4d5fecc7164f/registrations` → `201` (registration `db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d`, `status: "registered"`); `GET /api/users/me/registrations` → `200` (listed registration); `DELETE /api/registrations/db3a1838-7daf-4e3c-a1b3-6c8c2bd6661d` → `204` (confirmed `status: "cancelled"` with `cancelled_at`); `POST /api/auth/logout` → `204`. |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17` (`06:59:10Z – 07:13:38Z`) |
| **Evidence Ref** | [`01-t1-dns-tls-spa-browser.txt`](./evidence/m3/56/01-t1-dns-tls-spa-browser.txt), [`02-t1-api-workflow.txt`](./evidence/m3/56/02-t1-api-workflow.txt), [`t1-01-login.png`](./evidence/m3/56/t1-01-login.png)–[`t1-05-my-registrations.png`](./evidence/m3/56/t1-05-my-registrations.png) |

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

### 2.3 Browser Workflow (Headless Chromium, Playwright)

- **Executed At (UTC):** `2026-12-17T07:13:34Z – 2026-12-17T07:13:38Z`
- **Why `--host-resolver-rules` was used:** The workstation's default ISP/router DNS resolver behind Windows retained an `NXDOMAIN` negative cache for `<APP_DOMAIN>` (causing `getent hosts <APP_DOMAIN>` to exit `2` and the Orca desktop browser to fail with `ERR_SOCKS_CONNECTION_FAILED (-120)`), while public DNS (`cloudflare-dns.com/dns-query` / `1.1.1.1`) resolved `<APP_DOMAIN>` to `<EC2_APP_PUBLIC_IP>` (see [`01-t1-dns-tls-spa-browser.txt`](./evidence/m3/56/01-t1-dns-tls-spa-browser.txt)). Passing `--host-resolver-rules="MAP <APP_DOMAIN> <EC2_APP_PUBLIC_IP>"` to headless Chromium bypasses only the stale local DNS stub while keeping full HTTPS TLS/SNI verification (`ignore_https_errors=False`) against `<APP_DOMAIN>` and its real Let's Encrypt certificate.

```bash
# Redacted Docker command (real values read from gitignored local env files; temporary script kept in /tmp)
docker run --rm \
  -e APP_DOMAIN="<APP_DOMAIN>" \
  -e APP_PUBLIC_IP="<EC2_APP_PUBLIC_IP>" \
  -e SEED_USER_PASSWORD="<REDACTED_PASSWORD>" \
  -v /tmp/t1_playwright/run_t1_browser.py:/work/run_t1_browser.py:ro \
  -v /tmp/t1_playwright/out:/out \
  mcr.microsoft.com/playwright/python:v1.49.0-noble \
  bash -lc 'pip install --quiet --no-cache-dir playwright==1.49.0 && python3 /work/run_t1_browser.py'
```

```text
[2026-12-17T07:13:34Z] Starting headless Chromium Playwright T1 workflow (viewport=1280x800, TLS verification enabled)
[2026-12-17T07:13:36Z] Step 1: GET https://<APP_DOMAIN>/ -> HTTP 200
[2026-12-17T07:13:36Z] Captured t1-01-login.png (title='UniCircle — Student Activity Hub')
[2026-12-17T07:13:37Z] Step 2-3: Logged in as student1@example.test; captured t1-02-activities.png (1 published activity card(s))
[2026-12-17T07:13:37Z] Captured t1-03-activity-detail.png
[2026-12-17T07:13:37Z] Step 4: Clicked 'Re-register for Activity' -> registration active
[2026-12-17T07:13:37Z] Captured t1-04-registered.png
[2026-12-17T07:13:38Z] Step 5: Captured t1-05-my-registrations.png
[2026-12-17T07:13:38Z] Step 6: Cancelled registration cleanly (state restored)
[2026-12-17T07:13:38Z] Page body text domain/IP leak check: leaked=False
[2026-12-17T07:13:38Z] Completed headless Chromium Playwright T1 workflow successfully.
```

#### Captured Screenshots (`1280×800`, PNG, `< 100 KB` each, visually inspected for zero domain/IP/PII)

1. **Login Page (`https://<APP_DOMAIN>/login`):**
   ![T1 Step 1 — UniCircle Login Page](./evidence/m3/56/t1-01-login.png)
2. **Published Activity List (`/activities`, signed in as `student1@example.test`):**
   ![T1 Step 2 — Published Activity List](./evidence/m3/56/t1-02-activities.png)
3. **Activity Detail Page (`/activities/{id}`):**
   ![T1 Step 3 — Activity Detail Page](./evidence/m3/56/t1-03-activity-detail.png)
4. **Successful Registration State (`1 / 40 seats taken`, `39 left`):**
   ![T1 Step 4 — Registration Confirmed](./evidence/m3/56/t1-04-registered.png)
5. **My Registrations Page (`/registrations`, showing `registered` badge prior to cleanup cancellation):**
   ![T1 Step 5 — My Registrations](./evidence/m3/56/t1-05-my-registrations.png)

---

## 3. Pre-Commit Redaction Checklist

- [x] Real domain replaced with `<APP_DOMAIN>`; public IPv4 replaced with `<EC2_APP_PUBLIC_IP>`
- [x] Zero passwords, cookies, CSRF tokens (`<REDACTED_CSRF_TOKEN>`), AWS keys, session tokens, or 12-digit AWS Account IDs committed
- [x] Synthetic user (`student1@example.test`) and synthetic GUIDs only; temporary cookie jar (`/tmp/t1_raw/`) and Playwright script (`/tmp/t1_playwright/`) deleted after run
- [x] All 5 Playwright PNG screenshots (`56–94 KB`, `1280×800`) visually inspected: zero real domain, zero IP, and zero non-synthetic email visible
