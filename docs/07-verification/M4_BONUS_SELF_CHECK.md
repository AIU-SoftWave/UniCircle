# Milestone 4 (Bonus) Self-Check — AI Agent & Remote MCP

- **Issue(s):** `#75` (security verification), `#77` (demo)
- **Source checklist:** `CSE363_Bonus_AI_Agent_MCP_Guide.pdf` §9 *Final self-check* (quoted verbatim below)
- **Compiled At (UTC):** `2026-12-17`
- **Environment / Commit:** `main @ 4c83d6f` + local Docker Compose run documented in [`M4_BONUS_SECURITY_EVIDENCE.md`](./M4_BONUS_SECURITY_EVIDENCE.md)
- **Overall:** local Bonus security evidence `PASS`; live EC2 / Claude / Codex / demo-video items `PENDING LIVE SESSION`

> **How to read the marks:** `[x]` means the item is already proven in `main` plus a real local end-to-end run recorded in this repository. `[ ]` means it is not yet proven and is deferred to the live Learner Lab session or the recorded demo. Nothing is marked `[x]` on the strength of an intention.

---

## 1. Official §9 Checklist (verbatim) with Honest Status

| # | Checklist item (exact wording from the guide) | Status | Evidence / why pending |
| :---: | :--- | :---: | :--- |
| 1 | MCP server has at least 3 tools, including one read and one create or update. | `[x]` | `tools/list` returns 5 tools: `search_activities`, `get_activity_availability`, `list_my_registrations` (read) and `register_for_activity`, `cancel_registration` (write). See S2/S3 in [`M4_BONUS_SECURITY_EVIDENCE.md`](./M4_BONUS_SECURITY_EVIDENCE.md). |
| 2 | Each tool has a name, a description, and a typed input schema. | `[x]` | `tools/list` returns `name`, `title`, `description` and JSON Schema `inputSchema` with types, bounds, `enum`, `format: uuid/date-time` and `additionalProperties: false` (`src/mcp/src/tools.ts`). |
| 3 | Server is deployed remotely over HTTPS on port 443 using Streamable HTTP. | `[ ]` | **PENDING LIVE SESSION.** Streamable HTTP is proven locally over Caddy HTTPS, but the public `https://<APP_DOMAIN>/mcp` endpoint on port `443` with the live EC2 stack was not running during this run. Deferred to the live slot in the evidence record. |
| 4 | Requests without a valid token are rejected, and this is shown in the demo. | `[x]` | Rejection is `[measured]` locally: `/mcp` without a header `401`, unknown token `401`, `/api/agent/chat` without a header `401` (S1). The *demo video* that shows it is still pending under item 9. |
| 5 | Tools are scoped per user, and inputs are validated on the server. | `[x]` | `[measured]` locally: `read_only` token cannot write (`403 INSUFFICIENT_TOKEN_SCOPE`, S2); `student2` cannot cancel `student1`'s registration (`403 FORBIDDEN`, S3); invalid UUID / extra field / overlong `q` rejected by Zod (`-32602`, S4). |
| 6 | The agent discovers tools from the MCP server and completes a multi-step task. | `[ ]` | **PENDING LIVE SESSION.** The agent service is merged (`#73`) and discovers tools at runtime, but a real multi-step LLM run needs `LLM_API_KEY` and a live token; it will be recorded in the `#77` demo. The MCP-side tool chain itself is proven locally (S2/S3). |
| 7 | The same server works from the app, Claude, and Codex. | `[ ]` | **PENDING LIVE SESSION.** The app path is proven locally; Claude custom connector and Codex MCP client require the public HTTPS endpoint and their own accounts (`#74`). |
| 8 | README includes setup, deployment, Claude steps, and the Codex snippet. | `[x]` | `README.md` §Optional Bonus (merged in `#76` / PR #116, `main @ 533e223`) includes prerequisites, env table, local/EC2 deployment, `/mcp` URL, 5-tool table, token setup, concrete Claude custom-connector steps, and the Codex `~/.codex/config.toml` snippet with `bearer_token_env_var`. See [`src/mcp/README.md`](../../src/mcp/README.md) for server details. |
| 9 | Architecture diagram and demo video are included. | `[ ]` | **PENDING (#77).** The Bonus architecture diagram exists ([`docs/05-diagrams/architecture-hld-bonus.png`](../05-diagrams/architecture-hld-bonus.png)); the demo video is not recorded yet. |
| 10 | No secrets are committed; .env.example is provided. | `[x]` | `.env.example` is committed with placeholders only; `.env` stays untracked. `gitleaks detect --source . --redact` reports `no leaks found` after the two justified synthetic-test fingerprints in `.gitleaksignore` (see S6 and §3 below). No `uc_pat_…` token, cookie or password is committed. |

**Local score of the 10 items: 6 `[x]` · 4 `[ ]` (remaining items are live-session or demo-video work). Following the local `gitleaks` + Cloud Security Reviewer persona audit, item 8 was updated on 2026-12-18 (`main @ 533e223`, PR #116).**

---

## 2. Four-Part Bonus Verification Matrix

Per `.agents/skills/cse363-verification-evidence/SKILL.md` §2 and the Bonus Guide §6.

| Part | Requirement | Status | Evidence |
| :---: | :--- | :---: | :--- |
| **1** | **Remote MCP Transport & Boundary Isolation** — reachable over the approved transport/proxy; MCP container has zero direct DB access or DB credentials. | `LOCAL PASS` / `LIVE PENDING` | `mcp` publishes no host port, is attached to `app_net` only, has `ReadonlyRootfs=true` and receives no DB credentials (`compose.yaml` allowlist; S6). Streamable HTTP `/mcp` answered `initialize` and `tools/list` locally. Public HTTPS `:443` pending. |
| **2** | **Per-User Authentication & Authorization Enforcement** — valid call plus `401` and cross-user `403` negatives. | `PASS (local)` | S1 (`401` × 3), S2 (`read_only` write rejected), S3 (`403 FORBIDDEN` cross-user, owner cancel succeeds), S5 (revoked token `401`). |
| **3** | **End-to-End AI Agent Workflow** — agent invokes MCP tools against the Application API, handles validation, state verified in the app. | `PARTIAL` / `LIVE PENDING` | MCP tool chain against the real API is `[measured]` (search → register → cross-user cancel rejected → owner cancel). The LLM agent loop with a real model key is pending the live session. |
| **4** | **Claude Code / Codex Live Client Proof** — redacted session output/screenshot showing connection, tool discovery and a live workflow. | `PENDING` | Requires the public HTTPS endpoint plus Claude and Codex accounts (`#74`). No fabricated output is included. |

---

## 3. Notes for the Grader / Reviewer

- The four pending items are not missing implementation work hidden behind a check mark; they are exactly the items that need a live public endpoint, external client accounts or a recorded video.
- The local run used an isolated Compose project because the shared workstation already had another stack on ports `80/443`; the service definitions and security settings are the same as `compose.yaml` (see the evidence record's isolation note).
- `gitleaks` initially flagged two synthetic Vitest placeholder values in `src/agent/test/` that were already present on `main` (commit `2fbc3e7`). They are not credentials. The two exact fingerprints are documented in `.gitleaksignore`, and the resulting full-history scan is genuinely clean.
- Live EC2, Claude, Codex and the demo video are tracked in [`BONUS_DEMO_RUNBOOK.md`](../09-presentation/BONUS_DEMO_RUNBOOK.md) and remain open under `#75` / `#77`.
