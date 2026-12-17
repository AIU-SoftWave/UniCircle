/**
 * Redacted, structured audit logging for every MCP tool invocation
 * (`.agents/rules/mcp-security-standards.md` rule 5, ADR-005).
 *
 * The audit line intentionally contains NO bearer token, Authorization
 * header, e-mail address or other PII - only the synthetic caller UUID and
 * role returned by `GET /api/users/me`.
 */

export interface AuditEntry {
  event: 'mcp_tool_call';
  timestamp: string;
  caller_id: string;
  role: string;
  tool_name: string;
  status: 'success' | 'error';
  latency_ms: number;
}

export type AuditSink = (entry: AuditEntry) => void;

/** Default sink: one JSON object per line on stdout, which Docker captures. */
export const consoleAuditSink: AuditSink = (entry) => {
  process.stdout.write(`${JSON.stringify(entry)}\n`);
};
