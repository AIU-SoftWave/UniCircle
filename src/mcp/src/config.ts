/**
 * Runtime configuration for the UniCircle Remote MCP Server (ADR-005).
 *
 * Every setting comes from the environment so the same image runs locally,
 * in Docker Compose (`#72`) and in the CSE363 AWS deployment. Defaults match
 * `.env.example`; no secrets are ever stored here.
 */

export interface McpConfig {
  /** TCP port the MCP HTTP server listens on. */
  port: number;
  /** Base URL of the UniCircle Application HTTP API (must include the `/api` prefix). */
  apiBaseUrl: string;
  /** Timeout applied to every upstream API call, in milliseconds. */
  requestTimeoutMs: number;
  /** Maximum accepted JSON request body size for `/mcp`, in bytes. */
  maxBodyBytes: number;
  /** Allowed `/mcp` requests per client (IP) per one-minute window. */
  rateLimitPerMin: number;
}

export const CONFIG_DEFAULTS = {
  MCP_PORT: 8090,
  MCP_API_BASE_URL: 'http://api:8080/api',
  MCP_REQUEST_TIMEOUT_MS: 10_000,
  MCP_MAX_BODY_BYTES: 65_536,
  MCP_RATE_LIMIT_PER_MIN: 60,
} as const;

type Env = Record<string, string | undefined>;

type NumericSetting = 'MCP_PORT' | 'MCP_REQUEST_TIMEOUT_MS' | 'MCP_MAX_BODY_BYTES' | 'MCP_RATE_LIMIT_PER_MIN';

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

function apiBaseUrl(env: Env): string {
  const raw = (env.MCP_API_BASE_URL ?? CONFIG_DEFAULTS.MCP_API_BASE_URL).trim();
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    throw new Error('MCP_API_BASE_URL must be an absolute http(s) URL.');
  }
  if (url.protocol !== 'http:' && url.protocol !== 'https:') {
    throw new Error('MCP_API_BASE_URL must use http or https.');
  }
  // Normalize the trailing slash so endpoint paths join predictably.
  return raw.replace(/\/+$/, '');
}

export function loadConfig(env: Env = process.env): McpConfig {
  return {
    port: positiveInt(env, 'MCP_PORT', 1, 65_535),
    apiBaseUrl: apiBaseUrl(env),
    requestTimeoutMs: positiveInt(env, 'MCP_REQUEST_TIMEOUT_MS', 1_000, 120_000),
    maxBodyBytes: positiveInt(env, 'MCP_MAX_BODY_BYTES', 1_024, 10 * 1_024 * 1_024),
    rateLimitPerMin: positiveInt(env, 'MCP_RATE_LIMIT_PER_MIN', 1, 100_000),
  };
}
