# Milestone 4 (Bonus) Self-Check — AI Agent & Remote MCP

- **Issue(s):** `#75` (security verification), `#77` (demo)
- **Source checklist:** `CSE363_Bonus_AI_Agent_MCP_Guide.pdf` §9 *Final self-check* (quoted verbatim below)
- **Compiled At (UTC):** `2026-12-17` (updated `2026-12-19` for `#72`/`#74`/`#75` merged evidence; finalized `2026-12-20` for `#77`)
- **Environment / Commit:** `main @ 984608f` + local Docker Compose run ([`M4_BONUS_SECURITY_EVIDENCE.md`](./M4_BONUS_SECURITY_EVIDENCE.md)), live EC2 HTTPS ([`M4_72_LIVE_VERIFICATION.md`](./M4_72_LIVE_VERIFICATION.md)), and live Claude/Codex clients ([`M4_BONUS_CLIENT_PORTABILITY.md`](./M4_BONUS_CLIENT_PORTABILITY.md))
- **Overall:** **10/10 `[x]`** — local security, live HTTPS, Claude/Codex clients, live in-app agent run and the recorded `#77` demo video ([`M4_BONUS_DEMO_VIDEO.md`](./M4_BONUS_DEMO_VIDEO.md))

> **How to read the marks:** `[x]` means the item is already proven in `main` plus a real local end-to-end run recorded in this repository. `[ ]` means it is not yet proven and is deferred to the live Learner Lab session or the recorded demo. Nothing is marked `[x]` on the strength of an intention.

---

## 1. Official §9 Checklist (verbatim) with Honest Status

| # | Checklist item (exact wording from the guide) | Status | Evidence / why pending |
| :---: | :--- | :---: | :--- |
| 1 | MCP server has at least 3 tools, including one read and one create or update. | `[x]` | `tools/list` returns 5 tools: `search_activities`, `get_activity_availability`, `list_my_registrations` (read) and `register_for_activity`, `cancel_registration` (write). See S2/S3 in [`M4_BONUS_SECURITY_EVIDENCE.md`](./M4_BONUS_SECURITY_EVIDENCE.md). |
| 2 | Each tool has a name, a description, and a typed input schema. | `[x]` | `tools/list` returns `name`, `title`, `description` and JSON Schema `inputSchema` with types, bounds, `enum`, `format: uuid/date-time` and `additionalProperties: false` (`src/mcp/src/tools.ts`). |
| 3 | Server is deployed remotely over HTTPS on port 443 using Streamable HTTP. | `[x]` | `[measured]` live AWS: Let's Encrypt TLS on `https://<APP_DOMAIN>/mcp` (`proxy` publishes `443`, `mcp` has no host port) with `/mcp` answering `401 UNAUTHENTICATED` for missing/invalid tokens; Streamable HTTP `initialize`/`tools/list` proven locally over Caddy HTTPS. See [`M4_72_LIVE_VERIFICATION.md`](./M4_72_LIVE_VERIFICATION.md) §§1–4 and `M4_BONUS_SECURITY_EVIDENCE.md` S1. |
| 4 | Requests without a valid token are rejected, and this is shown in the demo. | `[x]` | Rejection is `[measured]` locally: `/mcp` without a header `401`, unknown token `401`, `/api/agent/chat` without a header `401` (S1). Shown in Scene 4 of the recorded demo video (item 9). |
| 5 | Tools are scoped per user, and inputs are validated on the server. | `[x]` | `[measured]` locally: `read_only` token cannot write (`403 INSUFFICIENT_TOKEN_SCOPE`, S2); `student2` cannot cancel `student1`'s registration (`403 FORBIDDEN`, S3); invalid UUID / extra field / overlong `q` rejected by Zod (`-32602`, S4). |
| 6 | The agent discovers tools from the MCP server and completes a multi-step task. | `[x]` | `[measured]` live AWS (2026-12-19): `POST /api/agent/chat` with `LLM_MODEL=gemini-3.5-flash-lite` returned HTTP `200` after 4 steps. The agent discovered the tools at runtime and chained `search_activities` → `register_for_activity` → `list_my_registrations`. Gemini 3.x thought-signature passthrough fix + regression test in `src/agent` (`#77`). Shown in Scene 1 of the [demo video](https://drive.google.com/file/d/1pUnPcep8votnMNaViV_NFe8c9dmTnuEu/view?usp=sharing). |
| 7 | The same server works from the app, Claude, and Codex. | `[x]` | `[measured]` live AWS: Claude custom connector (`UniCircle Campus Hub`) called `search_activities` and Codex CLI `0.179.0` called `search_activities` on the same `https://<APP_DOMAIN>/mcp` server; the in-app agent path is proven locally (`S2`/`S3`). See [`M4_BONUS_CLIENT_PORTABILITY.md`](./M4_BONUS_CLIENT_PORTABILITY.md) and `M4_BONUS_SECURITY_EVIDENCE.md`. |
| 8 | README includes setup, deployment, Claude steps, and the Codex snippet. | `[x]` | `README.md` §Optional Bonus (merged in `#76` / PR #116, `main @ 533e223`) includes prerequisites, env table, local/EC2 deployment, `/mcp` URL, 5-tool table, token setup, concrete Claude custom-connector steps, and the Codex `~/.codex/config.toml` snippet with `bearer_token_env_var`. See [`src/mcp/README.md`](../../src/mcp/README.md) for server details. |
| 9 | Architecture diagram and demo video are included. | `[x]` | Bonus architecture diagram: [`docs/05-diagrams/architecture-hld-bonus.png`](../05-diagrams/architecture-hld-bonus.png). 4-scene demo video (agent, Claude, Codex, rejected token): primary team recording <https://drive.google.com/file/d/1pUnPcep8votnMNaViV_NFe8c9dmTnuEu/view?usp=sharing>; plus repository-hosted supplementary recording [`UniCircle_Bonus_Demo_CSE363.mp4`](../09-presentation/UniCircle_Bonus_Demo_CSE363.mp4) (3:06, 1080p, frame-checked in [`M4_BONUS_DEMO_VIDEO.md`](./M4_BONUS_DEMO_VIDEO.md) §4). See [`M4_BONUS_DEMO_VIDEO.md`](./M4_BONUS_DEMO_VIDEO.md). |
| 10 | No secrets are committed; .env.example is provided. | `[x]` | `.env.example` is committed with placeholders only; `.env` stays untracked. `gitleaks detect --source . --redact` reports `no leaks found` after the two justified synthetic-test fingerprints in `.gitleaksignore` (see S6 and §3 below). No `uc_pat_…` token, cookie or password is committed. |

**Final score of the 10 items: 10 `[x]` · 0 `[ ]`. Items 3 and 7 were updated on 2026-12-19 from the merged live `#72`/`#74` evidence. Items 6 and 9 were closed on 2026-12-20 by the live agent run and the recorded `#77` demo video.**

---

## 2. Four-Part Bonus Verification Matrix

Per `.agents/skills/cse363-verification-evidence/SKILL.md` §2 and the Bonus Guide §6.

| Part | Requirement | Status | Evidence |
| :---: | :--- | :---: | :--- |
| **1** | **Remote MCP Transport & Boundary Isolation** — reachable over the approved transport/proxy; MCP container has zero direct DB access or DB credentials. | `PASS (local + live)` | `mcp` publishes no host port, is attached to `app_net` only, has `ReadonlyRootfs=true` and receives no DB credentials (`compose.yaml` allowlist; S6). Streamable HTTP `/mcp` answered `initialize`/`tools/list` locally; live AWS serves `/mcp` over Let's Encrypt HTTPS on port `443` ([`M4_72_LIVE_VERIFICATION.md`](./M4_72_LIVE_VERIFICATION.md) §§1, 5). |
| **2** | **Per-User Authentication & Authorization Enforcement** — valid call plus `401` and cross-user `403` negatives. | `PASS (local)` | S1 (`401` × 3), S2 (`read_only` write rejected), S3 (`403 FORBIDDEN` cross-user, owner cancel succeeds), S5 (revoked token `401`). |
| **3** | **End-to-End AI Agent Workflow** — agent invokes MCP tools against the Application API, handles validation, state verified in the app. | `PASS (local + live)` | MCP tool chain against the real API is `[measured]` locally (search → register → cross-user cancel rejected → owner cancel). The live LLM agent loop completed a 4-step run on AWS (HTTP `200`), shown in Scene 1 of the demo video. |
| **4** | **Claude Code / Codex Live Client Proof** — redacted session output/screenshot showing connection, tool discovery and a live workflow. | `PASS (live)` | Redacted live transcripts/screenshots in [`M4_BONUS_CLIENT_PORTABILITY.md`](./M4_BONUS_CLIENT_PORTABILITY.md) and `evidence/m4/74/`: Claude connector discovered `Search activities` and returned `M4 Bonus Demo Activity`; Codex `mcp_tool_call` `search_activities` completed. |

---

## 3. Notes for the Grader / Reviewer

- All 10 items are now `[x]`. Each one links to a measured local/live record or to the recorded demo video. The video content was checked by the recording team, not by an AI assistant.
- The local run used an isolated Compose project because the shared workstation already had another stack on ports `80/443`; the service definitions and security settings are the same as `compose.yaml` (see the evidence record's isolation note).
- `gitleaks` initially flagged two synthetic Vitest placeholder values in `src/agent/test/` that were already present on `main` (commit `2fbc3e7`). They are not credentials. The two exact fingerprints are documented in `.gitleaksignore`, and the resulting full-history scan is genuinely clean.
- The demo video is indexed in [`M4_BONUS_DEMO_VIDEO.md`](./M4_BONUS_DEMO_VIDEO.md) (recorded per [`BONUS_DEMO_RUNBOOK.md`](../09-presentation/BONUS_DEMO_RUNBOOK.md) §4).
