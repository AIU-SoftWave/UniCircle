# Issue #72 Live Verification — MCP `/mcp` over Caddy HTTPS on EC2

- **Issue:** `#72` — Add MCP Service to Compose & Expose `https://<domain>/mcp` on Port 443 via Caddy with a Valid Certificate
- **Executed At (UTC):** `2026-12-18T16:33:00Z` – `16:34:33Z`
- **Environment / Commit:** AWS Academy Learner Lab `us-east-1` · deployed `main @ 533e223` · `unicircle-app-ec2` (`t3.small`, Docker `25.0.14`, Compose `2.39.4`) · `unicircle-db-ec2` (`t3.micro`, private subnet, 10 GiB EBS at `/mnt/db-data`) · `APP_DOMAIN` redacted (`<APP_DOMAIN>`, temporary IP-derived `sslip.io` hostname) · Let's Encrypt TLS
- **Overall Status:** **`PASS` (live AWS)** for issue `#72` acceptance criteria

> **Redaction:** Public IPs and the exact hostname are replaced with `<APP_DOMAIN>`; no tokens, passwords, `.env` values, or private keys appear in this record.

## 1. Deployed services `[measured]`

App host (`unicircle-app-ec2`) runs `proxy`, `api`, `mcp`, and `agent` through `compose.yaml` + `infra/compose.app-ec2.yaml`; private DB host runs `db` with the EBS-backed volume.

```text
unicircle-agent-1   Up 32 seconds (healthy)       8091/tcp
unicircle-api-1     Up About a minute (healthy)   127.0.0.1:8080->8080/tcp
unicircle-mcp-1     Up 47 seconds (healthy)       8090/tcp
unicircle-proxy-1   Up 16 seconds (healthy)       0.0.0.0:80->80/tcp, [::]:80->80/tcp, 0.0.0.0:443->443/tcp, [::]:443->443/tcp, 0.0.0.0:443->443/udp
```

DB host:

```text
unicircle-db-1      postgres:16-alpine            10.0.2.242:5432->5432/tcp (private VPC IP only)
```

Internal readiness on app host: `{"status":"ready","database":"ok"}`.

## 2. Valid public TLS certificate `[measured]`

```text
$ openssl s_client -connect "$APP_DOMAIN:443" -servername "$APP_DOMAIN" | openssl x509 -noout -subject -issuer -dates
subject=CN = <APP_DOMAIN>
issuer=C = US, O = Let's Encrypt, CN = YE1
notBefore=Dec 18 15:35:21 2026 GMT
notAfter=Mar 18 15:35:20 2027 GMT
```

- Public CA: **Let's Encrypt** (no `-k` needed for client requests)
- `GET https://<APP_DOMAIN>/health` → **HTTP 200** `{"status":"ok"}`
- `GET https://<APP_DOMAIN>/health/ready` → **HTTP 404** (publicly blocked)
- `GET http://<APP_DOMAIN>/health` → **HTTP 308** → `https://<APP_DOMAIN>/health`

Raw browser screenshot captured with Mozilla Firefox MCP over the public Let's Encrypt HTTPS endpoint (no overlay):

![Live UniCircle sign-in page over Let's Encrypt HTTPS](evidence/m4/72/live-72-home.png)

Raw terminal screenshot of the live TLS certificate, unauthenticated `/mcp` `401`, invalid-token `401`, `/health` `200` and `/health/ready` `404` checks (cropped to the terminal window from a raw Wayland compositor capture; no overlay or compositing):

![Live UniCircle TLS certificate and MCP 401 verification terminal](evidence/m4/72/live-72-tls-mcp.png)

## 3. Unauthenticated `/mcp` request → `401` `[measured]`

```bash
curl -sS -i -X POST "https://$APP_DOMAIN/mcp" \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"live-72","version":"0.0.0"}}}'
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

## 4. Invalid token → `401` `[measured]`

```text
HTTP/2 401
{"error":{"code":"UNAUTHENTICATED","message":"The Bearer token is invalid, expired or revoked."}}
```

## 5. Container isolation `[measured]`

```text
/unicircle-mcp-1   PortBindings={} ReadonlyRootfs=true  Networks=unicircle_app_net
/unicircle-agent-1 PortBindings={} ReadonlyRootfs=true  Networks=unicircle_app_net
```

- `mcp` and `agent` publish no host ports, run with read-only root filesystems, and attach to `app_net` only.
- Only Caddy (`proxy`) publishes ports `80`/`443`; `api` remains bound to `127.0.0.1:8080`.

## Notes

- The Cloudflare account available in the browser had no active DNS zone, so this live run used a temporary IP-derived `sslip.io` hostname (not committed) to obtain a real Let's Encrypt certificate through Caddy HTTP-01. If a stable zone/domain is supplied later, update `APP_DOMAIN` in the untracked host env and re-verify.
