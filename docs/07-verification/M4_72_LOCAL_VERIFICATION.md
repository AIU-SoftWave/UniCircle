# Issue #72 Local Verification — MCP `/mcp` over Caddy HTTPS

- **Issue:** `#72` — Add MCP Service to Compose & Expose `https://<domain>/mcp` on Port 443 via Caddy with a Valid Certificate
- **Scope of this record:** **Local Docker Compose only** — no AWS resources were created or modified.
- **Executed At (UTC):** `2026-12-18T15:44:21Z` – `15:46:05Z`
- **Environment / Commit:** Local Docker Engine `29.1.3` · Docker Compose `2.40.3` · `main @ 533e223` · 5 services (`db`, `api`, `mcp`, `agent`, `proxy`) · local `APP_DOMAIN=localhost` · local Caddy internal CA
- **Overall Status:** **`PASS` (local only)**. The live AWS EC2 HTTPS endpoint and public Let's Encrypt certificate remain **pending** for a later Learner Lab session; issue `#72` must stay open until that live evidence is captured.

> **Isolation note:** Host port `8080` was already occupied by another local container, so the API host mapping was set to `127.0.0.1:18080->8080` via the untracked local `.env` (`APP_PORT=18080`). Container definitions, networks, Caddy routes, and service hardening are unchanged from `main`.

## Evidence

![Local MCP endpoint verification in Firefox](evidence/m4/72/local-72-mcp-401.png)

### 1. Compose services healthy `[measured]`

```text
$ docker compose ps
NAME                IMAGE                 SERVICE   STATUS                    PORTS
unicircle-agent-1   unicircle-agent:0.1   agent     Up 27 seconds (healthy)   8091/tcp
unicircle-api-1     unicircle-api:0.1     api       Up 39 seconds (healthy)   127.0.0.1:18080->8080/tcp
unicircle-db-1      postgres:16-alpine    db        Up 59 seconds (healthy)   5432/tcp
unicircle-mcp-1     unicircle-mcp:0.1     mcp       Up 33 seconds (healthy)   8090/tcp
unicircle-proxy-1   unicircle-proxy:0.1   proxy     Up 22 seconds (healthy)   0.0.0.0:80->80/tcp, [::]:80->80/tcp, 0.0.0.0:443->443/tcp, [::]:443->443/tcp
```

### 2. Unauthenticated `/mcp` request `[measured]`

```bash
curl -skS -i -X POST https://localhost/mcp \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"local-72","version":"0.0.0"}}}'
```

```text
HTTP/2 401
content-type: application/json; charset=utf-8
ratelimit-limit: 60
ratelimit-remaining: 59
strict-transport-security: max-age=31536000; includeSubDomains
via: 1.1 Caddy

{"error":{"code":"UNAUTHENTICATED","message":"A per-user Bearer token is required (Authorization: Bearer <token>)."}}
```

The same result (`HTTP 401` + `UNAUTHENTICATED`) was captured in Firefox via `mozilla/firefox-mcp` against `https://localhost` in the screenshot above.

### 3. Health and readiness behavior `[measured]`

```text
GET https://localhost/health        -> HTTP 200
GET https://localhost/health/ready  -> HTTP 404 (publicly blocked)
```

### 4. Local TLS certificate `[measured]`

```text
$ openssl s_client -connect localhost:443 -servername localhost
subject=
issuer=CN = Caddy Local Authority - ECC Intermediate
notBefore=Dec 18 15:43:59 2026 GMT
notAfter=Dec 19 03:43:59 2026 GMT
```

The certificate is **Caddy's local development CA**, not a public CA certificate. The public Let's Encrypt certificate on EC2 port `443` is the remaining live-AWS acceptance item.

### 5. Container isolation `[measured]`

```text
/unicircle-mcp-1   PortBindings={} ReadonlyRootfs=true  Networks=unicircle_app_net
/unicircle-agent-1 PortBindings={} ReadonlyRootfs=true  Networks=unicircle_app_net
/unicircle-db-1    PortBindings={} ReadonlyRootfs=false Networks=unicircle_data_net
```

- `mcp` and `agent` publish **no host ports**, are attached to `app_net` only, and run with read-only root filesystems.
- Only `proxy` publishes `80/443` publicly; `api` remains loopback-only.

## Remaining live-AWS acceptance items

- [ ] Deploy the same stack on the `unicircle-app-ec2` host via `ec2-bootstrap.sh --branch main --role app`.
- [ ] Sync Cloudflare DNS-only A record to the refreshed ephemeral `APP_PUBLIC_IP`.
- [ ] Capture public CA certificate details (`openssl s_client`) for `<APP_DOMAIN>:443`.
- [ ] Capture `curl -i https://<APP_DOMAIN>/mcp` with no token → `401 UNAUTHENTICATED` (redacted).
