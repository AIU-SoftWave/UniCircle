import { describe, expect, it } from 'vitest';
import { CONFIG_DEFAULTS, loadConfig } from '../src/config.js';

describe('loadConfig', () => {
  it('returns safe defaults when environment variables are omitted', () => {
    const cfg = loadConfig({});
    expect(cfg.port).toBe(CONFIG_DEFAULTS.AGENT_PORT);
    expect(cfg.mcpServerUrl).toBe(CONFIG_DEFAULTS.MCP_SERVER_URL);
    expect(cfg.llmBaseUrl).toBe(CONFIG_DEFAULTS.LLM_BASE_URL);
    expect(cfg.llmApiKey).toBe('');
    expect(cfg.llmModel).toBe(CONFIG_DEFAULTS.LLM_MODEL);
    expect(cfg.maxAgentSteps).toBe(CONFIG_DEFAULTS.MAX_AGENT_STEPS);
    expect(cfg.requestTimeoutMs).toBe(CONFIG_DEFAULTS.AGENT_REQUEST_TIMEOUT_MS);
    expect(cfg.rateLimitPerMin).toBe(CONFIG_DEFAULTS.AGENT_RATE_LIMIT_PER_MIN);
    expect(cfg.maxBodyBytes).toBe(CONFIG_DEFAULTS.AGENT_MAX_BODY_BYTES);
  });

  it('normalizes LLM_BASE_URL trailing slashes and parses overrides', () => {
    const cfg = loadConfig({
      AGENT_PORT: '9001',
      MCP_SERVER_URL: 'http://127.0.0.1:8090/mcp',
      LLM_BASE_URL: 'https://api.openai.com/v1///',
      LLM_API_KEY: 'test-key-value',
      LLM_MODEL: 'gpt-4o-mini',
      MAX_AGENT_STEPS: '10',
      AGENT_REQUEST_TIMEOUT_MS: '15000',
      AGENT_RATE_LIMIT_PER_MIN: '30',
    });

    expect(cfg.port).toBe(9001);
    expect(cfg.mcpServerUrl).toBe('http://127.0.0.1:8090/mcp');
    expect(cfg.llmBaseUrl).toBe('https://api.openai.com/v1');
    expect(cfg.llmApiKey).toBe('test-key-value');
    expect(cfg.llmModel).toBe('gpt-4o-mini');
    expect(cfg.maxAgentSteps).toBe(10);
    expect(cfg.requestTimeoutMs).toBe(15_000);
    expect(cfg.rateLimitPerMin).toBe(30);
  });

  it('hard-caps MAX_AGENT_STEPS to 1..10', () => {
    expect(() => loadConfig({ MAX_AGENT_STEPS: '0' })).toThrow(/MAX_AGENT_STEPS/);
    expect(() => loadConfig({ MAX_AGENT_STEPS: '11' })).toThrow(/MAX_AGENT_STEPS/);
    expect(() => loadConfig({ MAX_AGENT_STEPS: 'abc' })).toThrow(/MAX_AGENT_STEPS/);
  });

  it('rejects non-http(s) URLs', () => {
    expect(() => loadConfig({ MCP_SERVER_URL: 'ftp://mcp:8090/mcp' })).toThrow(/MCP_SERVER_URL/);
    expect(() => loadConfig({ LLM_BASE_URL: 'not-a-url' })).toThrow(/LLM_BASE_URL/);
  });
});
