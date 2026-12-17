# UniCircle Remote MCP Server (`src/mcp`)

Streamable HTTP MCP server for the UniCircle M4 Bonus (Issue #71, `ADR-005`,
`.agents/rules/mcp-security-standards.md`). It is a thin, stateless gateway in
front of the **UniCircle Application HTTP API**: there is no database driver,
no database credential and no `data_net` membership anywhere in this package.

## Endpoints

| Method | Path | Auth | Purpose |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | None | Liveness for the Docker healthcheck: `200 {"status":"ok"}`. |
| `POST` | `/mcp` | `Authorization: Bearer <token>` | Streamable HTTP MCP endpoint (stateless, one transport per request). |
| `GET`/`DELETE` | `/mcp` | `Authorization: Bearer <token>` | `405` - this stateless deployment accepts `POST` only. |

Every `/mcp` request is authenticated against `GET {MCP_API_BASE_URL}/users/me`
with the caller's own token before any MCP handling. Missing, malformed,
invalid, expired or revoked tokens get `401 UNAUTHENTICATED`. The token is
forwarded to the API for tool calls and is **never** logged or stored.

## Tools (Student Core contract, SRS §6)

| Tool | API call | Mutating |
| :--- | :--- | :---: |
| `search_activities` | `GET /api/activities` | No |
| `get_activity_availability` | `GET /api/activities/{activity_id}` | No |
| `list_my_registrations` | `GET /api/users/me/registrations` | No |
| `register_for_activity` | `POST /api/activities/{activity_id}/registrations` | Yes |
| `cancel_registration` | `DELETE /api/registrations/{registration_id}` | Yes |

Filters mirror the API query parameters (`family_id`, `from`, `to`, `limit`,
`offset`) plus the ADR-005 search fields (`q`, `category`, `status`), forwarded
as query parameters.

Inputs are validated with strict `zod` schemas (`additionalProperties: false`,
UUID formats, length bounds, enums) before any HTTP call. API responses are
returned as bounded JSON, framed as untrusted data. The API is the
authorization boundary: role, ownership and token scope (`read_only` /
`read_write`) are enforced there, so `403`, `404` and `409` surface as clean
MCP tool errors.

Every tool invocation writes one redacted JSON audit line to stdout:

```json
{"event":"mcp_tool_call","timestamp":"2026-12-17T12:00:00.000Z","caller_id":"<user-uuid>","role":"student","tool_name":"search_activities","status":"success","latency_ms":12}
```

## Configuration

| Variable | Default | Meaning |
| :--- | :--- | :--- |
| `MCP_PORT` | `8090` | Listen port. |
| `MCP_API_BASE_URL` | `http://api:8080/api` | Application API base URL (including `/api`). |
| `MCP_REQUEST_TIMEOUT_MS` | `10000` | Timeout for every upstream API call. |
| `MCP_MAX_BODY_BYTES` | `65536` | Maximum `/mcp` JSON body size. |
| `MCP_RATE_LIMIT_PER_MIN` | `60` | `/mcp` requests per client IP per minute (`429` beyond). |

No secrets belong in these variables: per-user tokens arrive on each request.

## Local development

```sh
npm install
npm run dev      # tsx watch, needs a reachable UniCircle API
npm run build    # tsc -> dist/
npm start        # node dist/index.js
npm test         # vitest: unit + integration against a local mock API
```

The tests start a real MCP server and a real Streamable HTTP client against a
mock UniCircle API; they need neither Docker nor the internet.

## Container

```sh
docker build -t unicircle-mcp:test src/mcp
docker run --rm -p 8090:8090 -e MCP_API_BASE_URL=http://api:8080/api unicircle-mcp:test
```

Multi-stage `node:22.14-alpine`, runs as the non-root `node` user, exposes
`8090`. Compose/Caddy wiring and network placement (`app_net` only) are done in
Issue #72.
