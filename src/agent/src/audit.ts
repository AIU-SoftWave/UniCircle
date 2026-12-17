/**
 * Redacted, structured audit logging and secret-scrubbing utilities for the
 * UniCircle In-App AI Agent Service (ADR-007, `.agents/rules/mcp-security-standards.md`).
 *
 * Audit lines intentionally omit Authorization headers, bearer tokens
 * (`uc_pat_*`), `LLM_API_KEY`, emails, and raw user prompts.
 */

export interface AgentAuditEntry {
  timestamp: string;
  event: 'agent_chat';
  steps: number;
  tool_count: number;
  status: 'ok' | 'error' | 'unauthorized';
  latency_ms: number;
}

export type AuditSink = (entry: AgentAuditEntry) => void;

export const consoleAuditSink: AuditSink = (entry) => {
  process.stdout.write(`${JSON.stringify(entry)}\n`);
};

const BEARER_PATTERN = /\bBearer[ \t]+\S+/gi;
const PAT_PATTERN = /\buc_pat_[A-Za-z0-9_-]+/g;

/**
 * Replaces any known secret strings, `Bearer <token>` segments, and `uc_pat_*`
 * tokens with `[REDACTED]`.
 */
export function scrubString(input: string, secrets: readonly string[] = []): string {
  let out = input.replace(BEARER_PATTERN, 'Bearer [REDACTED]').replace(PAT_PATTERN, '[REDACTED]');
  for (const secret of secrets) {
    if (secret && secret.length >= 6) {
      out = out.split(secret).join('[REDACTED]');
    }
  }
  return out;
}

/**
 * Recursively scrubs strings inside plain JSON-compatible structures so tool
 * call traces and replies never echo bearer tokens or `LLM_API_KEY`.
 */
export function scrubValue(value: unknown, secrets: readonly string[] = []): unknown {
  if (typeof value === 'string') {
    return scrubString(value, secrets);
  }
  if (Array.isArray(value)) {
    return value.map((item) => scrubValue(item, secrets));
  }
  if (value !== null && typeof value === 'object') {
    const clean: Record<string, unknown> = {};
    for (const [key, val] of Object.entries(value as Record<string, unknown>)) {
      const lower = key.toLowerCase();
      if (lower === 'authorization' || lower === 'api_key' || lower === 'apikey' || lower === 'token') {
        clean[key] = '[REDACTED]';
      } else {
        clean[key] = scrubValue(val, secrets);
      }
    }
    return clean;
  }
  return value;
}
