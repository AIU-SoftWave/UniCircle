import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { startStack, TEST_TOKEN, type MockApi, type McpTestServer } from './helpers.js';

interface Stack {
  api: MockApi;
  mcp: McpTestServer;
  close: () => Promise<void>;
}

const INITIALIZE = {
  jsonrpc: '2.0',
  id: 1,
  method: 'initialize',
  params: {
    protocolVersion: '2025-03-26',
    capabilities: {},
    clientInfo: { name: 'vitest-raw', version: '0.0.0' },
  },
};

describe('MCP HTTP server: health, auth gate, transport limits', () => {
  let stack: Stack;

  beforeEach(async () => {
    stack = await startStack();
  });

  afterEach(async () => {
    await stack.close();
  });

  function post(body: unknown, headers: Record<string, string> = {}): Promise<Response> {
    return fetch(`${stack.mcp.url}/mcp`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        accept: 'application/json, text/event-stream',
        ...headers,
      },
      body: typeof body === 'string' ? body : JSON.stringify(body),
    });
  }

  it('serves GET /health without auth', async () => {
    const response = await fetch(`${stack.mcp.url}/health`);
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ status: 'ok' });
  });

  it('rejects /mcp without an Authorization header', async () => {
    const response = await post(INITIALIZE);
    expect(response.status).toBe(401);
    expect(await response.json()).toEqual({
      error: { code: 'UNAUTHENTICATED', message: expect.any(String) },
    });
    expect(stack.api.calls).toHaveLength(0);
  });

  it('rejects /mcp with a non-Bearer Authorization header', async () => {
    const response = await post(INITIALIZE, { authorization: 'Basic dXNlcjpwYXNz' });
    expect(response.status).toBe(401);
    expect(stack.api.calls).toHaveLength(0);
  });

  it('rejects /mcp with an empty Bearer token', async () => {
    const response = await post(INITIALIZE, { authorization: 'Bearer   ' });
    expect(response.status).toBe(401);
    expect(stack.api.calls).toHaveLength(0);
  });

  it('rejects /mcp when the API does not recognize the token', async () => {
    const response = await post(INITIALIZE, { authorization: 'Bearer uc_pat_unknown_token' });
    expect(response.status).toBe(401);
    const body = (await response.json()) as { error: { code: string } };
    expect(body.error.code).toBe('UNAUTHENTICATED');
    // The token is forwarded to the API for verification, but never echoed back.
    expect(JSON.stringify(body)).not.toContain('uc_pat_unknown_token');
  });

  it('accepts a valid token and answers initialize', async () => {
    const response = await post(INITIALIZE, { authorization: `Bearer ${TEST_TOKEN}` });
    expect(response.status).toBe(200);
    const text = await response.text();
    expect(text).toContain('unicircle-mcp');
    expect(text).not.toContain(TEST_TOKEN);
    const me = stack.api.calls.find((call) => call.path === '/users/me');
    expect(me?.authorization).toBe(`Bearer ${TEST_TOKEN}`);
  });

  it('returns 405 for GET /mcp with a valid token (stateless: POST only)', async () => {
    const response = await fetch(`${stack.mcp.url}/mcp`, {
      headers: { authorization: `Bearer ${TEST_TOKEN}` },
    });
    expect(response.status).toBe(405);
    expect(response.headers.get('allow')).toBe('POST');
  });

  it('returns 415 for a non-JSON POST body', async () => {
    const response = await post('hello', {
      authorization: `Bearer ${TEST_TOKEN}`,
      'content-type': 'text/plain',
    });
    expect(response.status).toBe(415);
  });

  it('returns 413 when the JSON body exceeds MCP_MAX_BODY_BYTES', async () => {
    const huge = JSON.stringify({ ...INITIALIZE, padding: 'x'.repeat(70_000) });
    const response = await post(huge, { authorization: `Bearer ${TEST_TOKEN}` });
    expect(response.status).toBe(413);
    expect(stack.api.calls.filter((call) => call.path !== '/users/me')).toHaveLength(0);
  });

  it('returns 400 for malformed JSON with a valid token', async () => {
    const response = await post('{"jsonrpc": ', { authorization: `Bearer ${TEST_TOKEN}` });
    expect(response.status).toBe(400);
    const body = (await response.json()) as { error: { code: string } };
    expect(body.error.code).toBe('PARSE_ERROR');
  });

  it('returns 404 for unknown routes', async () => {
    const response = await fetch(`${stack.mcp.url}/nope`);
    expect(response.status).toBe(404);
  });
});

describe('MCP rate limiting', () => {
  it('returns 429 after MCP_RATE_LIMIT_PER_MIN is exceeded', async () => {
    const stack = await startStack({ config: { rateLimitPerMin: 2 } });
    try {
      const statuses: number[] = [];
      for (let i = 0; i < 3; i += 1) {
        const response = await fetch(`${stack.mcp.url}/mcp`, { method: 'POST' });
        statuses.push(response.status);
      }
      expect(statuses).toEqual([401, 401, 429]);
      const limited = await fetch(`${stack.mcp.url}/mcp`, { method: 'POST' });
      expect(limited.headers.get('retry-after')).toBeTruthy();
    } finally {
      await stack.close();
    }
  });

  it('refills after the one-minute window with the injected clock', async () => {
    let nowMs = 1_000_000;
    const stack = await startStack({ config: { rateLimitPerMin: 1 }, deps: { now: () => nowMs } });
    try {
      expect((await fetch(`${stack.mcp.url}/mcp`, { method: 'POST' })).status).toBe(401);
      expect((await fetch(`${stack.mcp.url}/mcp`, { method: 'POST' })).status).toBe(429);
      nowMs += 61_000;
      expect((await fetch(`${stack.mcp.url}/mcp`, { method: 'POST' })).status).toBe(401);
    } finally {
      await stack.close();
    }
  });
});
