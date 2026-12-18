# Milestone 4 — Cloud Security Reviewer Persona Audit (MCP + In-App Agent)

- **Issue(s):** `#75` (Bonus security evidence; persona review required by issue scope), `#77` (final Bonus self-check)
- **Reviewer persona:** `.agents/agents/cloud-security-reviewer.md`
- **Scope reviewed:** `src/mcp/`, `src/agent/`, MCP/agent Compose definitions and Caddy routes, API token/scope enforcement, and local Bonus security evidence
- **Reviewed At (UTC):** `2026-12-18T17:20:00Z`
- **Git base:** `main @ 533e223`
- **Evidence type:** Local static/code audit + local `gitleaks` scan; no live AWS calls are claimed in this review

---

## Security Verdict

**`APPROVED`** — no open `CRITICAL`, `HIGH`, or `MEDIUM` findings for the local MCP/AI-agent scope. One accepted `LOW` design limitation is recorded below.

---

## Findings Table

| Severity | File / Resource | Control / Concern | Status / Remediation |
| :---: | :--- | :--- | :--- |
| **LOW** | `src/mcp/src/rateLimit.ts`, `src/agent/src/rateLimit.ts` | Per-IP fixed-window limiter is in-memory: counters reset on container restart and a shared NAT IP shares the quota. | **Accepted for Learner Lab single-instance topology** (`MCP_RATE_LIMIT_PER_MIN=60`, `AGENT_RATE_LIMIT_PER_MIN=20`); upstream API auth/rate limits and body caps remain in force. Revisit with persistent/distributed limiter if scaled beyond one instance. |
| — | All reviewed files | No `CRITICAL` / `HIGH` / `MEDIUM` findings. | — |

---

## Audit Checklist & Sign-Off Summary

| Area | Result | Evidence Inspected / Notes |
| :--- | :---: | :--- |
| **R1–R3 — Learner Lab compute / network / IAM** | **PASS** | `compose.yaml` + `infra/compose.app-ec2.yaml` keep `mcp`/`agent` on `app_net` only with no published host ports; only `proxy` publishes `80/443`; DB stays on isolated `data_net`/private host; no Learner Lab-forbidden services introduced by MCP/agent. |
| **R4–R5 — Storage / TLS boundary** | **PASS** | MCP/agent have no DB credentials and no direct DB network access; Caddy terminates HTTPS and adds HSTS/security headers; `/health/ready` remains blocked (`404`); `/mcp` and `/api/agent/*` are behind Caddy. |
| **R6 — Container hardening** | **PASS** | `mcp` and `agent`: explicit env allowlist, `read_only: true`, bounded `tmpfs /tmp` with `noexec,nosuid`, non-root image user, healthchecks, `restart: unless-stopped`, bounded json-file logging (`max-size: 10m`, `max-file: 3`), pinned image tags. |
| **Secrets, privacy & repo hygiene** | **PASS** | `gitleaks` full local repo scan → **0 leaks** (`158 commits scanned`); `.gitleaksignore` pins only two pre-existing synthetic Vitest placeholders; no real PII in fixtures/audit code; `.env.example` contains placeholders only. |
| **Bonus MCP — strict API-only boundary** | **PASS** | `src/mcp/src/apiClient.ts` is the only data path; no DB/ORM drivers or connection env in `src/mcp/` or `src/agent/` source or dependencies (`@modelcontextprotocol/sdk`, `express`, `zod` only). |
| **Bonus MCP — per-user AuthN/AuthZ** | **PASS** | Every `/mcp` request verifies caller Bearer token via `GET /api/users/me` before MCP handling; token is forwarded per tool call and never stored/logged; `TokenEndpoints` require `CookieOnly` (Bearer cannot mint/list/rotate/revoke tokens); `EnforceBearerTokenScopeAsync` blocks writes for `read_only` tokens with `403 INSUFFICIENT_TOKEN_SCOPE`; cross-user ownership returns `403 FORBIDDEN`. |
| **Bonus MCP — validation & prompt-injection defense** | **PASS** | MCP tool schemas use strict `zod` (`additionalProperties: false`, UUID/date bounds, enums, max lengths); agent request schema is strict (`message` ≤ 2000 chars, history ≤ 20 items); tool results are bounded and framed as `untrusted_tool_output: true`; agent system prompt treats all tool output as data; agent tool allowlist is derived from runtime `listTools()` only. |
| **Bonus MCP — abuse, errors & audit** | **PASS** | Per-IP rate limits, JSON content-type enforcement, request body caps (`64 KiB` MCP / `32 KiB` agent), request/upstream timeouts, generic error envelopes without stack traces/secret echo; MCP audit line contains only caller UUID/role/tool/status/latency; agent audit line contains only step/tool counts/status/latency; agent scrubs `Bearer`, `uc_pat_*`, `LLM_API_KEY`, and sensitive keys from traces/replies. |
| **Bonus MCP — container boundary** | **PASS** | `compose.yaml`: `mcp` has no `DB_*` or `LLM_API_KEY`; `agent` has no `DB_*`/`S3_BUCKET`; both `app_net` only and read-only root FS; Caddy routes only `/mcp*` and `/api/agent/*`. |

---

## Commands Executed `[measured]`

### 1. Secret scan (local Docker gitleaks v8.21.2)

```bash
docker run --rm -v "$PWD:/repo" zricethezav/gitleaks:v8.21.2 \
  detect --source /repo --redact --no-banner
```

```text
158 commits scanned.
scan completed in 227ms
no leaks found
```

### 2. Forbidden DB/data access check in MCP/agent source

```bash
git grep -n -i -E 'postgres|npgsql|pg\b|DB_PASSWORD|DB_HOST|DB_USER|S3_BUCKET|datasource' \
  -- src/mcp/src src/agent/src
```

```text
(no matches)
```

### 3. Dependency surface

```text
src/mcp/package.json   dependencies = @modelcontextprotocol/sdk, express, zod
src/agent/package.json dependencies = @modelcontextprotocol/sdk, express, zod
```

### 4. Compose env/port isolation inspection

```text
mcp:   app_net only, no ports:, read_only: true, env = MCP_PORT, MCP_API_BASE_URL, MCP_REQUEST_TIMEOUT_MS, MCP_MAX_BODY_BYTES, MCP_RATE_LIMIT_PER_MIN
agent: app_net only, no ports:, read_only: true, env = AGENT_PORT, MCP_SERVER_URL, LLM_BASE_URL, LLM_MODEL, LLM_API_KEY, MAX_AGENT_STEPS, AGENT_REQUEST_TIMEOUT_MS, AGENT_RATE_LIMIT_PER_MIN
```

---

## Follow-up / Scope Notes

- Local functional security evidence (`S1`–`S6`: `401`, read-only `403`, cross-user `403`, validation `-32602`, revocation, container isolation) is recorded in [`M4_BONUS_SECURITY_EVIDENCE.md`](./M4_BONUS_SECURITY_EVIDENCE.md).
- Live HTTPS endpoint evidence for issue `#72` is recorded in PR `#119` (`M4_72_LIVE_VERIFICATION.md`); live cross-user/validation/client checks remain tracked under `#75` / `#74` / `#77`.
- No code changes were required by this review; no secrets, tokens, or real personal data are present in this record.
