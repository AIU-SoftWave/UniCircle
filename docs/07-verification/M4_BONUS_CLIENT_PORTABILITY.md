# Milestone 4 — Client Portability: Claude Custom Connector & Codex MCP Client

- **Issue:** `#74` — Portability: Claude Custom Connector & Codex MCP Client Using the Same Server
- **Executed At (UTC):** `2026-12-18T17:30:00Z` – `18:00:00Z`
- **Server:** live AWS deployment of `main @ 533e223` (same Remote MCP Server for all clients)
- **MCP endpoint:** `https://<APP_DOMAIN>/mcp` *(public Let's Encrypt HTTPS; temporary IP-derived `sslip.io` hostname used in this live session, redacted in committed files)*
- **Auth:** per-user opaque Bearer token (`uc_pat_…`, never committed; token values redacted)
- **Overall Status:** **`PASS`** for issue `#74` acceptance criteria

> **Redaction:** no bearer token, `UNICIRCLE_MCP_TOKEN`, `GEMINI_API_KEY`, or public IP/domain appears in this record or its evidence files. Tokens were held only in a local mode-`600` temp file/environment variable and were never written to the Codex config or Git.

---

## 1. Claude Custom Connector `[measured]`

- **Client:** Claude web in the logged-in Firefox session
- **Connector name:** `UniCircle Campus Hub`
- **Server URL:** `https://<APP_DOMAIN>/mcp`
- **Sign-in method:** `API key` → `Send as: Authorization: Bearer` *(Claude adds the `Bearer ` prefix; the raw key is stored in Claude's connector settings, not in the repo or logs)*
- **Connection result:** `Connected to UniCircle Campus Hub.`
- **Chat prompt:** `Use the UniCircle Campus Hub connector to search UniCircle activities and list the results.`
- **Tool approval:** Claude discovered the connector tools and requested approval for `Search activities`; `Allow once` was clicked.
- **Observed result:**
  - `Loaded tools, used UniCircle Campus Hub integration`
  - `The search returned 1 activity:` **M4 Bonus Demo Activity**
  - Claude reply described the activity fields and offered to narrow/register.

**Redacted log:** [`evidence/m4/74/claude-connector-transcript.txt`](evidence/m4/74/claude-connector-transcript.txt)

**Raw browser screenshot:** real logged-in Claude web chat showing `Loaded tools, used UniCircle Campus Hub integration` and the `search_activities` result (cropped to the chat content; no overlay or compositing):

![Claude custom connector calling UniCircle search_activities](evidence/m4/74/claude-connector-result.png)

---

## 2. Codex MCP Client `[measured]`

- **Client:** Codex CLI `0.179.0` (installed via `npm install -g @openai/codex`)
- **Login:** `codex login status` → `Logged in using ChatGPT`
- **Global config:** `~/.codex/config.toml` (outside Git, mode `600`) contains no token:

```toml
[mcp_servers.unicircle]
url = "https://<APP_DOMAIN>/mcp"
bearer_token_env_var = "UNICIRCLE_MCP_TOKEN"
```

- **`codex mcp list` verification:**

```text
Name       Url                                 Bearer Token Env Var  Status   Auth
unicircle  https://<APP_DOMAIN>/mcp  UNICIRCLE_MCP_TOKEN   enabled  Bearer token
```

- **Invocation:** exported `UNICIRCLE_MCP_TOKEN` in the shell only, then ran `codex exec --json --skip-git-repo-check -s read-only "<prompt>"` asking Codex to use the `unicircle` MCP server's `search_activities` tool.
- **Observed MCP tool call from Codex session JSONL:**

```text
mcp_tool_call server=unicircle tool=search_activities arguments={"status":"published"} status=completed
result.items[0]: title="M4 Bonus Demo Activity", venue="Synthetic Demo Hall",
                  status="published", remaining_seats=10
final answer: "- **M4 Bonus Demo Activity** — Synthetic Demo Hall"
```

**Redacted Codex session log:** [`evidence/m4/74/codex-mcp-call.jsonl`](evidence/m4/74/codex-mcp-call.jsonl)

**Raw terminal screenshot:** real Codex CLI terminal showing `mcp: unicircle/search_activities (completed)` and the returned activity (cropped to the terminal window from a raw Wayland compositor capture; no overlay or compositing):

![Codex CLI calling UniCircle search_activities over MCP](evidence/m4/74/codex-mcp-call.png)

---

## 3. Acceptance Checklist

- [x] Same server used by **Claude** custom connector and **Codex** MCP client: `https://<APP_DOMAIN>/mcp`
- [x] Redacted logs of both clients discovering/calling tools
- [x] Codex configured with `bearer_token_env_var`; token stays in shell environment only
- [x] No token, key, or `.env` value in `~/.codex/config.toml`, evidence files, or Git
- [x] Synthetic data only (`student1@example.test`, `M4 Bonus Demo Activity`)

## 4. Notes

- Claude custom connector was created and tested through the real logged-in Claude web session in Firefox.
- Codex CLI login was completed through the OpenAI device/browser OAuth flow using the existing logged-in ChatGPT account; the custom provider override was removed before the recorded test so Codex used its native ChatGPT auth.
- Exact public domain/IP are redacted to `<APP_DOMAIN>`/not included in the committed record consistent with the repository's redaction policy.
