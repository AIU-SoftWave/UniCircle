# Milestone 4 (Bonus) Verification Record — Remote MCP & AI Agent Security

- **Test IDs:** `S1`–`S6` (Bonus security matrix, Issue `#75`)
- **Requirement(s):** Bonus Remote MCP + AI Agent track (`mcp-security-standards.md` invariants 1–5; CSE363 Bonus Guide §4)
- **Executed At (UTC):** `2026-12-17T15:43:05Z – 2026-12-17T15:45:30Z` *(local Docker Compose run; no AWS calls)*
- **Environment / Commit:** Local Docker Engine `29.1.3` / Compose `v5.8.1` · Git base `4c83d6f` (`main`) · 5 services (`db`, `api`, `mcp`, `agent`, `proxy`) · PostgreSQL `16-alpine`
- **Overall Status:** **`PASS` (local)** for `S1`–`S6`; **`[PENDING LIVE EC2]`** for the live `https://<APP_DOMAIN>/mcp` checks
- **Linked Docs:** [`M4_BONUS_SELF_CHECK.md`](./M4_BONUS_SELF_CHECK.md) · [`BONUS_DEMO_RUNBOOK.md`](../09-presentation/BONUS_DEMO_RUNBOOK.md) · [`mcp-security-standards.md`](../../.agents/rules/mcp-security-standards.md)

> **Zero Fabrication Note:** Every status code and JSON snippet below was copied from a real local run executed for this record. Nothing was simulated. Live AWS / Claude / Codex results are deliberately left `PENDING` because no Learner Lab session was active during this run.

> **Local Run Isolation Note:** the shared workstation already hosted another UniCircle stack on host ports `80/443`. This run therefore used an isolated Compose project (`unicircle-m4`) with a temporary copy of `compose.yaml` that only remapped host ports (`8081:80`, `8443:443`, API `18080`) and image tags. Service definitions, environment allowlists, networks, `read_only` settings and health checks are identical to the committed `compose.yaml`. The temporary env file and compose copy live outside Git (`/tmp`) and were never committed.

---

## 1. Summary Matrix (`[measured]`, local)

| ID | Security Property | Expected | Actual (`[measured]`) | Status |
| :--- | :--- | :--- | :--- | :---: |
| **S1** | Unauthenticated rejection | `401 UNAUTHENTICATED` on `/mcp` (no header and bad token) and `/api/agent/chat` (no header) | `HTTP/2 401` × 3 with the documented envelopes | **`PASS`** |
| **S2** | Read-only scope enforcement | `tools/list` + `search_activities` succeed; `register_for_activity` rejected with `INSUFFICIENT_TOKEN_SCOPE` | 5 tools listed, search returned `total: 1`, write tool returned `403 INSUFFICIENT_TOKEN_SCOPE` | **`PASS`** |
| **S3** | Cross-user isolation | `student2` cannot cancel `student1`'s registration (`403 FORBIDDEN`); owner cancels (`204` → success) | `FORBIDDEN` "You can only cancel your own registrations." then `{"status":"cancelled"}` | **`PASS`** |
| **S4** | Server-side input validation | Invalid UUID, unexpected field and overlong `q` rejected before tool execution | 3 × `MCP error -32602: Input validation error` (`isError: true`) | **`PASS`** |
| **S5** | Token revocation & cookie-only management | Bearer cannot mint tokens (`403`); revoked token immediately `401` | `HTTP/2 403 FORBIDDEN`, `DELETE … 204`, next `/mcp` call `401 UNAUTHENTICATED` | **`PASS`** |
| **S6** | Container isolation & secret scan | `db`/`mcp`/`agent` publish no host ports; `mcp`/`agent` on `app_net` only with read-only root FS; gitleaks 0 leaks | `PortBindings={}` for all three; `ReadonlyRootfs=true` and `app_net` only for `mcp`/`agent`; `gitleaks … no leaks found` | **`PASS`** |
| **S7** | Live EC2 MCP endpoint | `https://<APP_DOMAIN>/mcp` valid TLS + `401` | **Not executed** — no live session in this run | **`PENDING LIVE EC2`** |

> `S6` note: the first full-history `gitleaks` run reported two pre-existing `generic-api-key` findings in Vitest fixtures (`src/agent/test/config.test.ts:23`, `src/agent/test/agent.test.ts:16`, commit `2fbc3e7`) whose values are synthetic placeholders, not credentials. A justified `.gitleaksignore` with the two exact fingerprints was added; the rescan below is the real `0 leaks` output afterwards. The details are recorded in §7.

---

## 2. S1 — Unauthenticated Rejection (`401`)

- **Executed At (UTC):** `2026-12-17T15:44:43Z`
- **Goal:** `/mcp` and `/api/agent/chat` reject callers without a valid per-user Bearer token.

**Commands (parameterized):**
```bash
BASE=https://localhost:8443   # isolated host port; canonical deployment is https://localhost
# 1) MCP, no Authorization header
curl -ksS -i -X POST "$BASE/mcp" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"m4-curl","version":"0.0.0"}}}'
# 2) MCP, malformed/unknown Bearer token
curl -ksS -i -X POST "$BASE/mcp" \
  -H "Authorization: Bearer <REDACTED_TOKEN>" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"m4-curl","version":"0.0.0"}}}'
# 3) In-app agent, no Authorization header
curl -ksS -i -X POST "$BASE/api/agent/chat" \
  -H 'Content-Type: application/json' -d '{"message":"Hello"}'
```

**Actual Result (`[measured]`):**
```text
# 1) POST /mcp (no header)
HTTP/2 401
{"error":{"code":"UNAUTHENTICATED","message":"A per-user Bearer token is required (Authorization: Bearer <token>)."}}

# 2) POST /mcp (unknown token)
HTTP/2 401
{"error":{"code":"UNAUTHENTICATED","message":"The Bearer token is invalid, expired or revoked."}}

# 3) POST /api/agent/chat (no header)
HTTP/2 401
{"error":{"code":"UNAUTHENTICATED","message":"A per-user Bearer token is required (Authorization: Bearer <token>)."}}
```

---

## 3. S2 — Read-Only Scope Enforcement (`403 INSUFFICIENT_TOKEN_SCOPE`)

- **Executed At (UTC):** `2026-12-17T15:43:14Z` (token mint) · `15:43:25Z` (`tools/list`) · `15:43:46Z` (search + write attempt)
- **Setup:** signed in as `student1@example.test` (cookie session) and minted a `read_only` MCP token through the cookie+CSRF-protected endpoint:
```bash
curl -ksS -b cookies.txt -X POST "$BASE/api/auth/tokens" \
  -H "X-CSRF-TOKEN: $CSRF" -H 'Content-Type: application/json' \
  -d '{"name":"m4-read-only","scope":"read_only"}'
# HTTP/2 201  {"token":"<REDACTED_TOKEN>","token_info":{"token_prefix":"<REDACTED_TOKEN_PREFIX>","scope":"read_only",...}}
```

**Commands:**
```bash
RO=<REDACTED_TOKEN>   # read_only token
ACT=<ACTIVITY_UUID>
curl -ksS -X POST "$BASE/mcp" -H "Authorization: Bearer $RO" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'
curl -ksS -X POST "$BASE/mcp" -H "Authorization: Bearer $RO" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"search_activities","arguments":{"limit":5}}}'
curl -ksS -X POST "$BASE/mcp" -H "Authorization: Bearer $RO" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d "{\"jsonrpc\":\"2.0\",\"id\":4,\"method\":\"tools/call\",\"params\":{\"name\":\"register_for_activity\",\"arguments\":{\"activity_id\":\"$ACT\"}}}"
```

**Actual Result (`[measured]`):** HTTP `200` for all three MCP envelopes; the security outcome is inside the JSON-RPC result.

```text
# tools/list (5 tools, names only)
search_activities get_activity_availability list_my_registrations register_for_activity cancel_registration

# search_activities (trimmed)
{"items":[{"id":"a74eab13-8e17-4621-862a-d1bd55b31d2f","title":"M4 Security Verification Activity",
 "seat_capacity":5,"registered_count":0,"remaining_seats":5,"status":"published"}],"limit":5,"offset":0,"total":1}

# register_for_activity with the read_only token
{"error":{"code":"INSUFFICIENT_TOKEN_SCOPE","message":"This access token has read_only scope and cannot perform write operations.","status":403,"source":"unicircle_api"}}
```

---

## 4. S3 — Cross-User Isolation (`403 FORBIDDEN`)

- **Executed At (UTC):** `2026-12-17T15:44:12Z – 2026-12-17T15:44:18Z`
- **Setup / honest fixture note:** the repository seed (`SampleData.cs`) creates only one student (`student1@example.test`). For this local-only cross-user test, a second synthetic student row (`student2@example.test`, UUID `00000000-0000-4000-8000-000000000005`) was inserted into the local PostgreSQL container with `student1`'s local seed password hash. This is a test fixture only: no repository code, seed file or production data was changed, and both users are synthetic `@example.test` accounts.
- **Steps:** `student1` registered through MCP with a `read_write` token, then `student2` tried to cancel that registration, then the owner cancelled it.

```bash
RW1=<REDACTED_TOKEN>   # student1 read_write
RW2=<REDACTED_TOKEN>   # student2 read_write
curl -ksS -X POST "$BASE/mcp" -H "Authorization: Bearer $RW1" ... \
  -d "{\"jsonrpc\":\"2.0\",\"id\":5,\"method\":\"tools/call\",\"params\":{\"name\":\"register_for_activity\",\"arguments\":{\"activity_id\":\"$ACT\"}}}"
curl -ksS -X POST "$BASE/mcp" -H "Authorization: Bearer $RW2" ... \
  -d "{\"jsonrpc\":\"2.0\",\"id\":6,\"method\":\"tools/call\",\"params\":{\"name\":\"cancel_registration\",\"arguments\":{\"registration_id\":\"$REG\"}}}"
curl -ksS -X POST "$BASE/mcp" -H "Authorization: Bearer $RW1" ... \
  -d "{\"jsonrpc\":\"2.0\",\"id\":7,\"method\":\"tools/call\",\"params\":{\"name\":\"cancel_registration\",\"arguments\":{\"registration_id\":\"$REG\"}}}"
```

**Actual Result (`[measured]`):**
```text
# student1 registers
{"registration_id":"614c7a78-6dc2-47d3-8801-a8b14723a9b1","activity_id":"a74eab13-8e17-4621-862a-d1bd55b31d2f","status":"registered"}

# student2 cancels student1's registration
{"error":{"code":"FORBIDDEN","message":"You can only cancel your own registrations.","status":403,"source":"unicircle_api"}}

# student1 (owner) cancels
{"registration_id":"614c7a78-6dc2-47d3-8801-a8b14723a9b1","status":"cancelled"}
```

---

## 5. S4 — Server-Side Input Validation Rejections

- **Executed At (UTC):** `2026-12-17T15:44:27Z`
- **Goal:** the MCP server's strict Zod schemas reject bad arguments before any tool/API work.

```bash
# 1) non-UUID activity_id
-d '{"jsonrpc":"2.0","id":8,"method":"tools/call","params":{"name":"get_activity_availability","arguments":{"activity_id":"not-a-uuid"}}}'
# 2) unexpected extra field (additionalProperties: false)
-d '{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"search_activities","arguments":{"extra_field":"evil"}}}'
# 3) q over the 100-character maximum
-d '{"jsonrpc":"2.0","id":10,"method":"tools/call","params":{"name":"search_activities","arguments":{"q":"<101-character string>"}}}'
```

**Actual Result (`[measured]`):** all three returned HTTP `200` with a JSON-RPC tool error (`isError: true`); none reached the Application API.
```text
MCP error -32602: Input validation error: Invalid arguments for tool get_activity_availability: Invalid uuid at activity_id
MCP error -32602: Input validation error: Invalid arguments for tool search_activities: Unrecognized key(s) in object: 'extra_field'
MCP error -32602: Input validation error: Invalid arguments for tool search_activities: String must contain at most 100 character(s) at q
```

---

## 6. S5 — Token Revocation & Cookie-Only Token Management

- **Executed At (UTC):** `2026-12-17T15:44:36Z`
- **Goal:** a Bearer token can never mint tokens, and revocation takes effect on the next MCP request.

```bash
RW=<REDACTED_TOKEN>            # valid read_write token
RO_ID=<TOKEN_UUID>             # id of the read_only token
CSRF=<REDACTED_CSRF_TOKEN>      # from the cookie login response
# 1) Bearer token tries to mint another token
curl -ksS -i -X POST "$BASE/api/auth/tokens" -H "Authorization: Bearer $RW" \
  -H 'Content-Type: application/json' -d '{"name":"should-be-rejected","scope":"read_write"}'
# 2) Cookie session revokes the read_only token
curl -ksS -i -b cookies.txt -X DELETE "$BASE/api/auth/tokens/$RO_ID" -H "X-CSRF-TOKEN: $CSRF"
# 3) The revoked token is used immediately on MCP
curl -ksS -i -X POST "$BASE/mcp" -H "Authorization: Bearer $RO" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":11,"method":"tools/list","params":{}}'
```

**Actual Result (`[measured]`):**
```text
# 1) Bearer mint attempt
HTTP/2 403
{"error":{"code":"FORBIDDEN","message":"You are not allowed to perform this action."}}

# 2) DELETE /api/auth/tokens/<uuid>
HTTP/2 204
(empty body)

# 3) /mcp with the revoked token
HTTP/2 401
{"error":{"code":"UNAUTHENTICATED","message":"The Bearer token is invalid, expired or revoked."}}
```

---

## 7. S6 — Container Isolation & Secret Scan

- **Executed At (UTC):** `2026-12-17T15:44:50Z – 2026-12-17T15:45:30Z`

```bash
docker compose -p unicircle-m4 --env-file test.env -f compose.yaml ps
docker inspect unicircle-m4-db-1    --format '{{json .HostConfig.PortBindings}}'
docker inspect unicircle-m4-mcp-1   --format '{{json .HostConfig.PortBindings}} {{.HostConfig.ReadonlyRootfs}} {{range $k,$v := .NetworkSettings.Networks}}{{$k}} {{end}}'
docker inspect unicircle-m4-agent-1 --format '{{json .HostConfig.PortBindings}} {{.HostConfig.ReadonlyRootfs}} {{range $k,$v := .NetworkSettings.Networks}}{{$k}} {{end}}'
gitleaks detect --source . --redact
```

**Actual Result (`[measured]`):**
```text
NAME                   SERVICE   PORTS
unicircle-m4-agent-1   agent     8091/tcp
unicircle-m4-api-1     api       127.0.0.1:18080->8080/tcp
unicircle-m4-db-1      db        5432/tcp
unicircle-m4-mcp-1     mcp       8090/tcp
unicircle-m4-proxy-1   proxy     2019/tcp, 0.0.0.0:8081->80/tcp, [::]:8081->80/tcp, 0.0.0.0:8443->443/tcp, [::]:8443->443/tcp, [::]:8443->443/udp

unicircle-m4-db-1    PortBindings={} ReadonlyRootfs=false Networks=unicircle-m4_data_net
unicircle-m4-mcp-1   PortBindings={} ReadonlyRootfs=true  Networks=unicircle-m4_app_net
unicircle-m4-agent-1 PortBindings={} ReadonlyRootfs=true  Networks=unicircle-m4_app_net
unicircle-m4-api-1   PortBindings={"8080/tcp":[{"HostIp":"127.0.0.1","HostPort":"18080"}]} ReadonlyRootfs=false
                     Networks=unicircle-m4_app_net unicircle-m4_data_net
```

`gitleaks` (8.21.2) first run, before the justified ignore:
```text
Finding:     LLM_API_KEY: 'REDACTED'
RuleID:      generic-api-key
File:        src/agent/test/config.test.ts
Line:        23
Commit:      2fbc3e75108294700674cb80dee97c34ad34d356
...
Finding:     const TEST_LLM_KEY = 'REDACTED'
RuleID:      generic-api-key
File:        src/agent/test/agent.test.ts
Line:        16
Commit:      2fbc3e75108294700674cb80dee97c34ad34d356
...
leaks found: 2
```
Both values are synthetic Vitest placeholders (`test-key-value`, `test-llm-key`) introduced by PR `#113`; neither is a credential. Adding the two exact fingerprints to `.gitleaksignore` (with a comment explaining why) makes the rescan:
```text
157 commits scanned.
scan completed in 398ms
no leaks found
```

### Teardown (`[measured]`)

After evidence capture, the isolated stack was removed with its volumes:

```bash
docker compose -p unicircle-m4 --env-file test.env -f compose.yaml down -v
```

All five containers, four volumes (`api_keys`, `caddy_data`, `caddy_config`, `db_data`) and two networks (`app_net`, `data_net`) were removed. Follow-up filters returned no containers, volumes or networks named `unicircle-m4*`.

---

## 8. Live EC2 Verification Slot (`[PENDING LIVE EC2]`)

**Status: `PENDING`** — requires an active AWS Academy Learner Lab session and the deployed stack. No live result has been produced or claimed yet.

When the session is active, run from the workstation (after `./infra/ec2/manage_instances.sh start` and `./infra/dns/update_dns.sh --wait`) and paste the real output below:

```bash
# 1) TLS certificate is valid for the public domain (no -k)
openssl s_client -connect "$APP_DOMAIN:443" -servername "$APP_DOMAIN" </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -issuer -dates
# 2) The MCP endpoint rejects an unauthenticated request over the real HTTPS endpoint
curl -sS -i -X POST "https://$APP_DOMAIN/mcp" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"live-check","version":"0.0.0"}}}'
```

Expected (to be replaced by real output): `HTTP/1.1 401` / `HTTP/2 401` with `{"error":{"code":"UNAUTHENTICATED",...}}` and a certificate issued to `<APP_DOMAIN>` with valid dates.

---

## 9. Pre-Commit Redaction Checklist

- [x] All `uc_pat_…` tokens replaced with `<REDACTED_TOKEN>`
- [x] Session cookies and CSRF tokens replaced with `<REDACTED_COOKIE>` / `<REDACTED_CSRF_TOKEN>`
- [x] `SEED_USER_PASSWORD` and `DB_PASSWORD` replaced with placeholders
- [x] No real PII: only synthetic `student1/student2@example.test`
- [x] No AWS account IDs, access keys, session tokens, domains or public IPs in this record
- [x] Raw unredacted outputs kept outside Git (`/tmp/opencode/unicircle-m4/raw/`)

---

## 10. Cloud Security Reviewer Persona Audit (2026-12-18, local)

- **Reviewer:** `.agents/agents/cloud-security-reviewer.md` persona
- **Scope:** `src/mcp/`, `src/agent/`, MCP/agent Compose definitions and Caddy routes, API token/scope enforcement, and local Bonus evidence
- **Verdict:** **`APPROVED`** — no open `CRITICAL`/`HIGH`/`MEDIUM` findings; one documented `LOW` limitation (in-memory per-IP rate limiter)
- **Secret scan:** `gitleaks` v8.21.2 (Docker) full local repo scan → `158 commits scanned`, **`no leaks found`**
- **Full review record:** [`M4_CLOUD_SECURITY_REVIEW.md`](./M4_CLOUD_SECURITY_REVIEW.md)

> This audit is local/static only; live HTTPS endpoint evidence is tracked separately under `#72` (`M4_72_LIVE_VERIFICATION.md` in PR #119).

---

## 11. Local Re-Run on `main @ 533e223` (2026-12-18)

- **Scope:** Fresh local-only re-execution of the `#75` security matrix against the running Docker Compose stack (`https://localhost`, Caddy internal CA; no AWS calls).
- **Fixture:** Synthetic `student2@example.test` inserted locally with the same synthetic seed password hash as `student1@example.test`; one published synthetic activity added for the cross-user test; all test registrations removed after the run.
- **Result:** `S1`–`S6` all **PASS** again on the current commit — unauthenticated `/mcp` and `/api/agent/chat` → `401`; invalid token → `401`; `read_only` write → `403 INSUFFICIENT_TOKEN_SCOPE`; cross-user cancel → `403 FORBIDDEN`; owner cancel → cancelled; invalid UUID / extra field / overlong `q` → MCP `-32602` validation errors; bearer-only token mint → `403`; revoked token → immediate `401`; `mcp`/`agent` have no host port bindings, read-only root FS, and `app_net` only.
- **Raw redacted output:** [`evidence/m4/75/local-security-rerun-2026-12-18.txt`](evidence/m4/75/local-security-rerun-2026-12-18.txt)
- **Raw terminal screenshot:** gitleaks no-leaks scan, compact redacted `S1`–`S6` evidence extract and persona verdict (cropped to the terminal window from a raw Wayland compositor capture; no overlay or compositing):

![Local #75 security verification terminal](evidence/m4/75/local-security-rerun.png)
