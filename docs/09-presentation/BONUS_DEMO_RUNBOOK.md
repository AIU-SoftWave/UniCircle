# Bonus Live Demo & AWS Session Runbook (15 minutes)

- **Issue(s):** `#72` (live MCP deploy), `#74` (Claude/Codex clients), `#75` (live security evidence), `#77` (demo video)
- **Scope:** copy-pasteable steps for the live AWS Academy Learner Lab session. Every command comes from `README.md`, `infra/README.md` or a script under `infra/`; no flag is invented here.
- **Secrets rule:** the domain, IPs, account ID, bucket, tokens and passwords stay in untracked files (`infra/config.env`, `infra/state.env`, `~/.unicircle.env`, `~/.aws/credentials`). Never paste a real token into a shell recorded on camera; use an environment variable and blur it.

**One-time prep (before the 15 minutes):** Learner Lab started · AWS credentials copied into `~/.aws/credentials` · `infra/config.env` and `infra/state.env` present (`chmod 600`) · `OPERATOR_CIDR` set to the venue IP · `DEPLOY_MODE="2-ec2"` · `UPDATE_DNS="true"` · an `LLM_API_KEY` available for the in-app agent · Claude and Codex accounts signed in.

---

## 0. Clock plan

| Minute | Step |
| :---: | :--- |
| 0–5 | Start EC2, refresh DNS, deploy the app stack with the LLM key |
| 5–7 | Capture live TLS + `401` evidence (`#72`, `#75`) |
| 7–10 | Claude custom connector and Codex MCP client (`#74`) |
| 10–14 | Record the 4-scene demo video (`#77`) |
| 14–15 | Revoke demo tokens, stop instances, save state |

---

## 1. Start the lab hosts, sync DNS, deploy the app stack

```bash
# 1.1 Load the operator values for this session.
source infra/config.env
source infra/state.env

# 1.2 Boot DB first, then app; refreshes APP_PUBLIC_IP, sg-app SSH /32 and (UPDATE_DNS=true) Cloudflare DNS.
./infra/ec2/manage_instances.sh start

# 1.3 Reload the refreshed values into this shell.
source infra/config.env
source infra/state.env

# 1.4 Explicit DNS sync if step 1.2 did not run it (safe to repeat; --wait polls resolution).
./infra/dns/update_dns.sh --wait
```

Deploy (or redeploy) the app stack with the agent's LLM key. The key lives only in the untracked `~/.unicircle.env` on `unicircle-app-ec2` (mode `600`), never in the repository:

```bash
# 1.5 Open a shell on the app host.
ssh -i "$KEY_PATH" -o IdentitiesOnly=yes "ec2-user@$APP_PUBLIC_IP"

# 1.6 On the app host: add/update the demo-only values in the untracked env file.
#     Use an editor (vi ~/.unicircle.env) so the key never appears in shell history.
#     LLM_API_KEY=<your key>
#     SEED_SAMPLE_DATA=true            # demo host only: synthetic student1/organizer1 accounts
#     SEED_USER_PASSWORD=<demo password, 12+ chars>
chmod 600 ~/.unicircle.env

# 1.7 Deploy compose.yaml + infra/compose.app-ec2.yaml through the bootstrap (fast-forwards ~/unicircle).
bash ~/ec2-bootstrap.sh --branch main --role app \
  --db-ip "$DB_PRIVATE_IP" --env-file ~/.unicircle.env

# 1.8 Confirm the five services are healthy (on the app host).
sudo docker compose -f ~/unicircle/compose.yaml -f ~/unicircle/infra/compose.app-ec2.yaml \
  --env-file ~/.unicircle.env ps
```

Back on the workstation, confirm the public entry point:

```bash
curl -fsS "https://$APP_DOMAIN/health"                                  # {"status":"ok"}
curl -sS -o /dev/null -w '%{http_code}\n' "https://$APP_DOMAIN/health/ready"  # 404 (blocked)
```

> If the local resolver is stale, append `--resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP"` to `curl` (README Troubleshooting).
> After the demo, set `SEED_SAMPLE_DATA=false` back on the host env file and redeploy.

---

## 2. Capture live TLS + `401` evidence (`#72`, `#75` live slot)

Paste the real output into the `[PENDING LIVE EC2]` section of [`M4_BONUS_SECURITY_EVIDENCE.md`](../07-verification/M4_BONUS_SECURITY_EVIDENCE.md).

```bash
# 2.1 Valid public certificate for the domain (do NOT use -k here).
openssl s_client -connect "$APP_DOMAIN:443" -servername "$APP_DOMAIN" </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -issuer -dates

# 2.2 Unauthenticated MCP request over the real HTTPS endpoint: expect 401 UNAUTHENTICATED.
curl -sS -i -X POST "https://$APP_DOMAIN/mcp" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"live-check","version":"0.0.0"}}}'

# 2.3 Invalid token: also expect 401 UNAUTHENTICATED.
curl -sS -i -X POST "https://$APP_DOMAIN/mcp" \
  -H "Authorization: Bearer ${UNICIRCLE_MCP_TOKEN:-<invalid-token>}" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"live-check","version":"0.0.0"}}}'
```

Record: certificate subject/issuer/dates, `HTTP/1.1 401` or `HTTP/2 401`, and the JSON error envelope.

---

## 3. Connect Claude and Codex (`#74`)

### 3.1 Create a demo token (cookie session, shown once)

Open `https://$APP_DOMAIN`, sign in as `student1@example.test`, go to the access-token section and create a `read_write` token named `demo-codex-claude`. Copy it immediately into an environment variable; the UI never shows it again.

```bash
export UNICIRCLE_MCP_TOKEN='<paste the token here>'
```

> Use a separate token per client if possible (`demo-claude`, `demo-codex`) so each can be revoked independently after the demo.

### 3.2 Claude custom connector

1. Claude → **Settings → Connectors → Add custom connector**.
2. Name: `UniCircle`.
3. URL: `https://$APP_DOMAIN/mcp` (the exact deployed URL, including `/mcp`; port `443` is implied and must not be written).
4. Authentication: request header `Authorization` = `Bearer <token>` (fixed credential, not OAuth).
5. Enable the connector in a conversation, then ask: *"List the UniCircle activities and show my registrations."*
6. Screenshot the tool list and one tool result with the token field covered.

> Free Claude accounts allow one custom connector. To edit it, remove and re-add it.

### 3.3 Codex MCP client

```bash
# 3.3.1 The token stays only in the environment variable.
export UNICIRCLE_MCP_TOKEN='<paste the token here>'

# 3.3.2 Add (or merge) the server entry in ~/.codex/config.toml.
mkdir -p ~/.codex
cat >> ~/.codex/config.toml <<'EOF'

[mcp_servers.unicircle]
url = "https://<APP_DOMAIN>/mcp"
bearer_token_env_var = "UNICIRCLE_MCP_TOKEN"
EOF

# 3.3.3 Start Codex and confirm the connection + tools.
codex
# inside Codex:
/mcp
# then ask: "Use the UniCircle tools to search activities and list my registrations."
```

Replace `<APP_DOMAIN>` with the value from `infra/config.env` (never a raw IP). Do not write the token into `config.toml`.

---

## 4. Record the Bonus demo video (`#77`) — 4 scenes

Target 3–5 minutes, 1080p, notifications off, browser zoom 110–125 %, terminal font ≥ 16 pt. **Every token, cookie and password must be hidden** (blur, crop or keep them in an unshown env var).

| Scene | What to do on camera | What must be visible | What must be hidden |
| :---: | :--- | :--- | :--- |
| **1** | In-app AI agent multi-step task: sign in as `student1@example.test`, open the Assistant, ask *"Find the M4 Security Verification Activity, register me for it, then list my registrations."* | The agent's chained **tool calls** (search → availability → register → list) and the resulting registration in the UI | Any bearer token in devtools/network panel; other students' data |
| **2** | Claude with the UniCircle connector enabled; ask a task that uses a read tool and a write tool | Connector name, tool discovery, tool call + result | The `Authorization` header value in the connector settings |
| **3** | Codex: `/mcp` shows `unicircle` connected with its tools; run one tool-backed prompt | `/mcp` output and the tool result | `UNICIRCLE_MCP_TOKEN` and the contents of `~/.codex/config.toml` beyond the snippet |
| **4** | Rejection: `curl` the MCP endpoint with no token, then with a wrong token; optionally attempt a write with a `read_only` token | `401 UNAUTHENTICATED` twice, then `403 INSUFFICIENT_TOKEN_SCOPE` | The wrong-token value (blur it) |

Closing line for the video: state that the MCP server calls only the Application HTTP API, never the database, and that each user has their own scoped token.

---

## 5. Wrap-up (2 minutes)

```bash
# 5.1 Revoke the demo tokens in the UI (or DELETE /api/auth/tokens/<id> with the cookie session).
# 5.2 Remove the temporary Claude connector and the Codex entry if they are not kept.

# 5.3 Stop both hosts to conserve Learner Lab credits.
./infra/ec2/manage_instances.sh stop
./infra/ec2/manage_instances.sh status

# 5.4 Save the refreshed resource state outside the repo.
cp infra/state.env ~/.config/unicircle/state.env
```

`stop` clears `APP_PUBLIC_IP` in `state.env` because the public IPv4 is ephemeral; that is expected. Do not run `./infra/teardown.sh` between demo sessions; it destroys the deployment.

---

## 6. Fallbacks

| Problem | One action |
| :--- | :--- |
| DNS is stale in the local resolver | Use `curl --resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP"` or a phone hotspot; TTL is 60 s. |
| Certificate is slow | Recheck `https://$APP_DOMAIN/health` every minute; Caddy retries the ACME order. |
| Claude connector fails | Check the URL has `/mcp`, port `443`, a valid cert and the `Bearer` header; remove and re-add the connector. |
| Codex cannot see the server | Confirm `UNICIRCLE_MCP_TOKEN` is exported in the same shell that started Codex, then `/mcp`. |
| Agent cannot call the LLM | Confirm `LLM_API_KEY` is in `~/.unicircle.env` and the `agent` container was recreated. |
| Lab session dropped | Stop recording and use the local evidence in `docs/07-verification/M4_BONUS_SECURITY_EVIDENCE.md`; the live slots stay `PENDING`. |
