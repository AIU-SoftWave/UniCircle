/**
 * Runtime configuration for the UniCircle In-App AI Agent Service (ADR-007).
 *
 * Every setting comes from environment variables; no secrets are hardcoded.
 * `LLM_API_KEY` is optional at process startup (so `/health` stays up and
 * container smoke tests pass without a live key) and is required when invoking
 * the LLM endpoint.
 */

export interface AgentConfig {
  /** TCP port the agent HTTP server listens on. */
  port: number;
  /** Full Streamable HTTP URL of the UniCircle Remote MCP Server. */
  mcpServerUrl: string;
  /** OpenAI-compatible base URL (without `/chat/completions`). */
  llmBaseUrl: string;
  /** API key for the OpenAI-compatible LLM provider. Never logged. */
  llmApiKey: string;
  /** Model identifier passed to `/chat/completions`. */
  llmModel: string;
  /** Maximum tool-calling iterations per chat turn (hard-capped 1..10). */
  maxAgentSteps: number;
  /** Timeout applied to each upstream MCP / LLM request, in milliseconds. */
  requestTimeoutMs: number;
  /** Allowed `/api/agent/chat` requests per client per one-minute window. */
  rateLimitPerMin: number;
  /** Maximum accepted JSON request body size for `/api/agent/chat`, in bytes. */
  maxBodyBytes: number;
}

export const CONFIG_DEFAULTS = {
  AGENT_PORT: 8091,
  MCP_SERVER_URL: 'http://mcp:8090/mcp',
  LLM_BASE_URL: 'https://generativelanguage.googleapis.com/v1beta/openai',
  LLM_MODEL: 'gemini-2.5-flash',
  MAX_AGENT_STEPS: 6,
  AGENT_REQUEST_TIMEOUT_MS: 25_000,
  AGENT_RATE_LIMIT_PER_MIN: 20,
  AGENT_MAX_BODY_BYTES: 32_768,
} as const;

type Env = Record<string, string | undefined>;

type NumericSetting =
  | 'AGENT_PORT'
  | 'MAX_AGENT_STEPS'
  | 'AGENT_REQUEST_TIMEOUT_MS'
  | 'AGENT_RATE_LIMIT_PER_MIN'
  | 'AGENT_MAX_BODY_BYTES';

function positiveInt(env: Env, name: NumericSetting, min: number, max: number): number {
  const raw = env[name];
  if (raw === undefined || raw.trim() === '') return CONFIG_DEFAULTS[name];
  if (!/^\d+$/.test(raw.trim())) {
    throw new Error(`${name} must be a positive integer, got ${JSON.stringify(raw)}.`);
  }
  const value = Number.parseInt(raw, 10);
  if (value < min || value > max) {
    throw new Error(`${name} must be between ${min} and ${max}, got ${value}.`);
  }
  return value;
}

function httpUrl(env: Env, name: 'MCP_SERVER_URL' | 'LLM_BASE_URL', stripTrailingSlash: boolean): string {
  const raw = (env[name] ?? CONFIG_DEFAULTS[name]).trim();
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    throw new Error(`${name} must be an absolute http(s) URL.`);
  }
  if (url.protocol !== 'http:' && url.protocol !== 'https:') {
    throw new Error(`${name} must use http or https.`);
  }
  return stripTrailingSlash ? raw.replace(/\/+$/, '') : raw;
}

function nonEmptyString(env: Env, name: 'LLM_MODEL'): string {
  const raw = (env[name] ?? CONFIG_DEFAULTS[name]).trim();
  if (raw.length === 0) {
    throw new Error(`${name} must be a non-empty string.`);
  }
  return raw;
}

export function loadConfig(env: Env = process.env): AgentConfig {
  return {
    port: positiveInt(env, 'AGENT_PORT', 1, 65_535),
    mcpServerUrl: httpUrl(env, 'MCP_SERVER_URL', false),
    llmBaseUrl: httpUrl(env, 'LLM_BASE_URL', true),
    llmApiKey: (env.LLM_API_KEY ?? '').trim(),
    llmModel: nonEmptyString(env, 'LLM_MODEL'),
    maxAgentSteps: positiveInt(env, 'MAX_AGENT_STEPS', 1, 10),
    requestTimeoutMs: positiveInt(env, 'AGENT_REQUEST_TIMEOUT_MS', 1_000, 120_000),
    rateLimitPerMin: positiveInt(env, 'AGENT_RATE_LIMIT_PER_MIN', 1, 100_000),
    maxBodyBytes: positiveInt(env, 'AGENT_MAX_BODY_BYTES', 1_024, 1_048_576),
  };
}
