# Milestone 4 (Bonus) Demo Video — Recorded Walkthrough & Evidence Index

- **Issue:** `#77` — Bonus Demo Video (Agent, Claude, Codex, Rejected Token) & Final Bonus Self-Check
- **Branch:** `docs/77-bonus-demo-video`
- **Compiled At (UTC):** `2026-12-19` (finalized `2026-12-20`)
- **Status:** **`RECORDED`** — the 4-scene demo was recorded by the team on the live Learner Lab stack and uploaded on `2026-12-19`.
- **Recording guide:** [`BONUS_DEMO_RUNBOOK.md`](../09-presentation/BONUS_DEMO_RUNBOOK.md) §4 (4 scenes, 3–5 minutes, 1080p)
- **Public video link:** <https://drive.google.com/file/d/1pUnPcep8votnMNaViV_NFe8c9dmTnuEu/view?usp=sharing> (Google Drive, `mcp-demo.mp4`, visibility *anyone with the link*). The video file itself is not committed to Git.

> **Integrity note:** The recording team (human) recorded the scenes and checked the content and redaction before upload. The AI assistant only checked that the link resolves to an unlisted MP4 file. It did **not** review the video frames, so no timestamps are claimed here. Tokens, cookies, passwords, public IPs and `<APP_DOMAIN>` must stay hidden in every frame.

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
