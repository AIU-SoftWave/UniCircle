# Milestone 4 (Bonus) Demo Video — Recorded Walkthrough & Evidence Index

- **Issue:** `#77` — Bonus Demo Video (Agent, Claude, Codex, Rejected Token) & Final Bonus Self-Check
- **Branch:** `docs/77-bonus-demo-video`
- **Compiled At (UTC):** `2026-12-19` (finalized `2026-12-20`)
- **Status:** **`RECORDED`** — the 4-scene demo was recorded by the team on the live Learner Lab stack and uploaded on `2026-12-19`.
- **Recording guide:** [`BONUS_DEMO_RUNBOOK.md`](../09-presentation/BONUS_DEMO_RUNBOOK.md) §4 (4 scenes, 3–5 minutes, 1080p)
- **Public video link (primary):** <https://drive.google.com/file/d/1pUnPcep8votnMNaViV_NFe8c9dmTnuEu/view?usp=sharing> (Google Drive, `mcp-demo.mp4`, visibility *anyone with the link*). The primary team recording is linked here and is not committed to Git.
- **Repository-hosted supplementary video:** [`UniCircle_Bonus_Demo_CSE363.mp4`](../09-presentation/UniCircle_Bonus_Demo_CSE363.mp4) (3:06, 1920×1080, 20 fps, H.264/MP4, 7.5 MB) — committed for offline/in-repo playback and indexed with frame-checked timestamps in §4.

> **Integrity note:** The recording team (human) recorded the primary Drive scenes and checked the content and redaction before upload. The AI assistant only checked that the Drive link resolves to an unlisted MP4 file; it did **not** review the primary Drive video frames, so no timestamps are claimed for that file here. The repository-hosted supplementary video in §4 was recorded as real screen captures by the agent on the local Compose stack and was checked frame-by-frame before commit; tokens, cookies, passwords, public IPs and `<APP_DOMAIN>` are kept hidden.

---

## 1. Required 4 Scenes (from Bonus Guide §6 / runbook §4)

| Scene | Demonstrated capability | What must be visible | What must be hidden | Linked existing evidence |
| :---: | :--- | :--- | :--- | :--- |
| **1** | In-app AI agent multi-step task (search → availability → register → list) | Chained agent tool calls and the resulting registration in the UI | Bearer token / network panel, other students' data | Local MCP tool chain S2/S3 in [`M4_BONUS_SECURITY_EVIDENCE.md`](./M4_BONUS_SECURITY_EVIDENCE.md) |
| **2** | Claude custom connector (`UniCircle Campus Hub`) | Connector name, tool discovery, tool call + result | `Authorization` header value in connector settings | Live [`M4_BONUS_CLIENT_PORTABILITY.md`](./M4_BONUS_CLIENT_PORTABILITY.md) §1, `evidence/m4/74/claude-connector-result.png` |
| **3** | Codex MCP client (`unicircle` server) | `/mcp` connected tools, `search_activities` tool result | `UNICIRCLE_MCP_TOKEN`, `~/.codex/config.toml` secret values | Live [`M4_BONUS_CLIENT_PORTABILITY.md`](./M4_BONUS_CLIENT_PORTABILITY.md) §2, `evidence/m4/74/codex-mcp-call.png` |
| **4** | Rejected requests: missing token → `401`, invalid token → `401`, optional `read_only` write → `403 INSUFFICIENT_TOKEN_SCOPE` | Both `401 UNAUTHENTICATED` responses and the `403` (if shown) | Wrong-token value (blur) | Live TLS/HTTPS [`M4_72_LIVE_VERIFICATION.md`](./M4_72_LIVE_VERIFICATION.md) §§3–4; local S1/S2 in [`M4_BONUS_SECURITY_EVIDENCE.md`](./M4_BONUS_SECURITY_EVIDENCE.md) |

---

## 2. Recording Checklist (completed during the 2026-12-19 recording session)

- [x] Learner Lab session active; `https://<APP_DOMAIN>/mcp` reachable with valid Let's Encrypt TLS (`/health` `200`, `/assistant` `200`, `/mcp` without a token `401` checked before recording).
- [x] `LLM_API_KEY` present only in untracked `~/.unicircle.env` on the app host (`LLM_MODEL=gemini-3.5-flash-lite`); all 4 app containers (`proxy`/`api`/`mcp`/`agent`) healthy.
- [x] Pre-recording live agent run: `POST /api/agent/chat` returned HTTP `200` after 4 steps (`search_activities` → `register_for_activity` → `list_my_registrations`). The test registration was then cancelled to restore the baseline.
- [x] Scene 1 recorded: in-app agent multi-step task (team-confirmed).
- [x] Scene 2 recorded: Claude custom connector tool calls (team-confirmed).
- [x] Scene 3 recorded: Codex `/mcp` + tool-backed prompt (team-confirmed).
- [x] Scene 4 recorded: missing/invalid token rejected with `401` (team-confirmed).
- [x] Secrets redaction checked by the recording team before upload.
- [x] Video uploaded (link-only visibility) and URL added to the header above.
- [x] `M4_BONUS_SELF_CHECK.md` items 6 and 9 updated to `[x]` with the video link.
- [ ] **Human, after submission:** revoke the `demo-*` tokens at `/tokens` and stop the Learner Lab instances (runbook §5).

---

## 3. Post-Recording Acceptance Criteria (`#77`)

- [x] Video link committed in this file.
- [x] Recorded video covers all 4 scenes with tool calls visible and secrets hidden (confirmed by the recording team).
- [x] `M4_BONUS_SELF_CHECK.md` §9 checklist fully `[x]` (10/10) and four-part verification matrix complete.
- [x] `docs/08-report/AI_DECLARATION.md` updated for the recording/session work.
- [ ] Live demo tokens revoked; instances stopped / state saved per runbook §5 (human step after grading/demo).

---

## 4. Repository-Hosted Supplementary Recording (verified 2026-12-20)

- **File:** [`docs/09-presentation/UniCircle_Bonus_Demo_CSE363.mp4`](../09-presentation/UniCircle_Bonus_Demo_CSE363.mp4) (`3:06`, `1920×1080`, 20 fps, H.264 `yuv420p`, 7.5 MB, no audio track).
- **Environment (honest scope):** five-service `docker compose` stack on the local workstation (`proxy`, `api`, `mcp`, `agent`, `db`, all healthy), with the same Compose/Compose definitions and `compose.yaml`; **not** the AWS Learner Lab EC2 stack. Claude and Codex reached the server over public HTTPS `:443` through a temporary Cloudflare Quick Tunnel (`--no-tls-verify` origin to Caddy; removed after recording). The live in-app agent used `gemini-2.5-flash` with a real LLM key supplied only via an untracked environment variable; the live AWS EC2 `/mcp` evidence remains in [`M4_72_LIVE_VERIFICATION.md`](./M4_72_LIVE_VERIFICATION.md) and the primary Drive recording.
- **Recording method:** real headless-Firefox MCP screen capture (Scene 1, viewport `1920×1080`) and real COSMIC Wayland output captures of full-screen Firefox/xterm windows (Scenes 2–4), encoded with `ffmpeg`; title cards were generated with Pillow and no demo scene was re-rendered or simulated.

### Frame-checked timeline

| Final video time | Segment | Measured content (observed in captured frames) |
| :---: | :--- | :--- |
| `0:00–0:07` | Intro | Title card: UniCircle Bonus Demo overview, 4 scenes |
| `0:07–0:16` | Architecture slide | One MCP server, three clients; per-user token / no DB credentials; local-stack + tunnel scope labeled |
| `0:16–0:44` | **Scene 1** (card `0:16–0:20`) | `student1@example.test` signs in on `/assistant`, mints an in-memory `read_write` session token, asks: *"Find the M4 Security Verification Activity, check its availability, register me for it, then list my registrations."* UI shows **Discovered MCP tools** (5), **5 steps**, final reply, and **Tool Calls (4)**: `search_activities` → `get_activity_availability` → `register_for_activity` → `list_my_registrations` (all `ok`), plus registered result |
| `0:44–1:25` | **Scene 2** (card `0:44–0:48`) | Claude web in fullscreen with `UniCircle Campus Hub` custom connector enabled; prompt asks search → register → list; three `Search activities` / `Register for activity` / `List my registrations` tool approvals (`Allow once` each), then expanded **Used UniCircle Campus Hub integration, loaded tools** trace and final confirmation with registration ID |
| `1:25–2:33` | **Scene 3** (card `1:25–1:29`) | Codex CLI `0.179.0` fullscreen terminal: `/mcp` reports `unicircle: connected (5 tools)`; `codex exec` (read-only sandbox, `approval_policy=never`) shows `mcp: unicircle/search_activities started` → `(completed)` and result `**M4 Local Security Verification Activity** — Synthetic Lab Hall` |
| `2:33–2:54` | **Scene 4** (card `2:33–2:37`) | Fullscreen terminal `curl` against `$APP_URL/mcp` (value hidden): no token → `HTTP/2 401` + `UNAUTHENTICATED` *"A per-user Bearer token is required…"*; `$WRONG_TOKEN` → `HTTP/2 401` + invalid/expired/revoked message; `$RO_TOKEN` `read_only` attempting `register_for_activity` → JSON `INSUFFICIENT_TOKEN_SCOPE` with `status: 403` and `"This access token has read_only scope and cannot perform write operations."` |
| `2:54–3:06` | Closing statement | Security boundaries slide: API-only MCP (never DB), per-user scoped tokens, `401`/scope/ownership rejections, no bearer tokens shown, synthetic data only |

### Redaction and post-recording cleanup checks

- Tokens entered only through untracked environment variables / in-memory UI fields; the terminal scenes reference `$WRONG_TOKEN`, `$RO_TOKEN`, `$APP_URL`, `$PANEL` and `$CALL` so no token, public IP or tunnel hostname appears on screen. The Claude browser chrome, tabs, address bar and connector settings page were outside the fullscreen frame.
- All four scenes use synthetic accounts/activities only (`student1@example.test`, `M4 Local Security Verification Activity`).
- After recording, the temporary `demo-*` tokens and in-app session token were revoked, the test registration was cancelled, the temporary Claude connector was removed from the Claude account, the Cloudflare tunnel container was removed, all demo xterm/tmux sessions were closed, and the local `agent` container was recreated without the LLM key; the committed video contains none of those credentials.
