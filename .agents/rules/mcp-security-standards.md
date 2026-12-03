---
name: mcp-security-standards
description: Enforces security boundaries for the Bonus Remote MCP Server and AI Agent integration.
applies_to:
  - "**/mcp/**"
  - "**/agent/**"
  - "docs/**"
---

# Rule: Remote MCP & AI Agent Security Standards

All Bonus Remote MCP Server implementations, tool definitions, and AI Agent clients MUST satisfy these strict security invariants:

1. **Application API Only — NEVER Direct Database Access:**
   - The Remote MCP Server MUST perform all reads and writes exclusively through the Application's HTTP API.
   - Direct database connections, DB credentials, DB drivers, or shared DB Docker network membership inside the MCP server are strictly forbidden.

2. **Per-User Authentication & Authorization:**
   - Every MCP session and tool invocation MUST carry and verify a per-user credential/token (passed through to the Application API or exchanged under user scope).
   - Never use a shared superuser/admin API key for end-user MCP calls.
   - Explicitly test and prove (in Bonus verification evidence) that unauthenticated requests and unauthorized cross-user requests are rejected (`401`/`403`).

3. **Strict Input Validation & Least-Privilege Tool Surface:**
   - Define narrow, purpose-built MCP tools with strict JSON Schema input validation (explicit types, max string lengths, numeric ranges, enums, `additionalProperties: false`).
   - Expose only the minimum tools needed; require explicit confirmation or elevated role checks for destructive operations.
   - Never expose arbitrary shell execution, raw SQL execution, or unrestricted URL fetching (`SSRF` risk) as MCP tools.

4. **Treat All Tool Outputs & Model Inputs as Untrusted:**
   - Treat model-supplied tool arguments as untrusted user input—validate and sanitize server-side before forwarding to the Application API.
   - Treat external API responses and tool outputs returned to the AI Agent as untrusted data (defend against indirect prompt injection by separating data from instructions and bounding payload sizes).

5. **Transport Security, Rate Limiting & Redacted Audit Logging:**
   - Protect Remote MCP endpoints with HTTPS/TLS where a domain/cert or tunnel/proxy is approved by ADR, or document the Learner Lab transport threat model explicitly in the ADR.
   - Enforce per-client request timeouts, payload size caps, and rate limiting.
   - Log every MCP tool invocation with timestamp, caller identity (synthetic/non-PII), tool name, status, and latency—NEVER log bearer tokens, passwords, or raw secrets.
