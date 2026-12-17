import { afterEach, describe, expect, it } from 'vitest';
import type { Client } from '@modelcontextprotocol/sdk/client/index.js';
import {
  connectClient,
  startStack,
  TEST_ACTIVITY,
  TEST_REGISTRATION_ID,
  TEST_TOKEN,
  type MockApi,
  type McpTestServer,
} from './helpers.js';

interface Harness {
  api: MockApi;
  mcp: McpTestServer;
  client: Client;
  close: () => Promise<void>;
}

const harnesses: Harness[] = [];

async function setup(options?: Parameters<typeof startStack>[0]): Promise<Harness> {
  const stack = await startStack(options);
  const client = await connectClient(stack.mcp.url);
  const harness: Harness = {
    api: stack.api,
    mcp: stack.mcp,
    client,
    close: async () => {
      await client.close();
      await stack.close();
    },
  };
  harnesses.push(harness);
  return harness;
}

afterEach(async () => {
  while (harnesses.length > 0) await harnesses.pop()!.close();
});

interface ToolErrorBody {
  error: { code: string; message: string; status: number; source: string };
}

function toolError(result: { content?: unknown }): ToolErrorBody {
  const content = (result.content ?? []) as { text: string }[];
  return JSON.parse(content[0]!.text) as ToolErrorBody;
}

describe('Upstream API errors are surfaced as clean MCP tool errors', () => {
  it('maps 403 INSUFFICIENT_TOKEN_SCOPE from a mutating call', async () => {
    const { api, client } = await setup();
    api.state.intercept = ({ method, path }) =>
      method === 'POST' && path === `/activities/${TEST_ACTIVITY.id}/registrations`
        ? {
            status: 403,
            body: {
              error: {
                code: 'INSUFFICIENT_TOKEN_SCOPE',
                message: 'This token is read-only.',
              },
            },
          }
        : undefined;

    const result = await client.callTool({
      name: 'register_for_activity',
      arguments: { activity_id: TEST_ACTIVITY.id },
    });
    expect(result.isError).toBe(true);
    const body = toolError(result);
    expect(body.error.code).toBe('INSUFFICIENT_TOKEN_SCOPE');
    expect(body.error.status).toBe(403);
    expect(body.error.source).toBe('unicircle_api');
  });

  it('maps 409 ACTIVITY_FULL from register_for_activity', async () => {
    const { api, client } = await setup();
    api.state.intercept = ({ method, path }) =>
      method === 'POST' && path === `/activities/${TEST_ACTIVITY.id}/registrations`
        ? { status: 409, body: { error: { code: 'ACTIVITY_FULL', message: 'This activity has no seats left.' } } }
        : undefined;

    const result = await client.callTool({
      name: 'register_for_activity',
      arguments: { activity_id: TEST_ACTIVITY.id },
    });
    expect(result.isError).toBe(true);
    expect(toolError(result).error).toMatchObject({ code: 'ACTIVITY_FULL', status: 409 });
  });

  it('maps 404 for an unknown activity', async () => {
    const { api, client } = await setup();
    api.state.intercept = ({ path }) =>
      path === `/activities/${TEST_ACTIVITY.id}`
        ? { status: 404, body: { error: { code: 'NOT_FOUND', message: 'Activity not found.' } } }
        : undefined;

    const result = await client.callTool({
      name: 'get_activity_availability',
      arguments: { activity_id: TEST_ACTIVITY.id },
    });
    expect(result.isError).toBe(true);
    expect(toolError(result).error).toMatchObject({ code: 'NOT_FOUND', status: 404 });
  });

  it('maps 403 cross-user cancellation', async () => {
    const { api, client } = await setup();
    api.state.intercept = ({ method, path }) =>
      method === 'DELETE' && path === `/registrations/${TEST_REGISTRATION_ID}`
        ? {
            status: 403,
            body: { error: { code: 'FORBIDDEN', message: 'You can only cancel your own registrations.' } },
          }
        : undefined;

    const result = await client.callTool({
      name: 'cancel_registration',
      arguments: { registration_id: TEST_REGISTRATION_ID },
    });
    expect(result.isError).toBe(true);
    expect(toolError(result).error).toMatchObject({ code: 'FORBIDDEN', status: 403 });
  });

  it('maps 401 from the API during a tool call', async () => {
    const { api, client } = await setup();
    api.state.intercept = ({ path }) =>
      path === '/activities'
        ? { status: 401, body: { error: { code: 'UNAUTHENTICATED', message: 'Sign in.' } } }
        : undefined;

    const result = await client.callTool({ name: 'search_activities', arguments: {} });
    expect(result.isError).toBe(true);
    expect(toolError(result).error).toMatchObject({ code: 'UNAUTHENTICATED', status: 401 });
  });

  it('maps an upstream timeout to UPSTREAM_TIMEOUT', async () => {
    const { client } = await setup({
      config: { requestTimeoutMs: 100 },
      api: {
        intercept: ({ path }) => (path === '/activities' ? { delayMs: 400 } : undefined),
      },
    });

    const result = await client.callTool({ name: 'search_activities', arguments: {} });
    expect(result.isError).toBe(true);
    expect(toolError(result).error).toMatchObject({ code: 'UPSTREAM_TIMEOUT', status: 503 });
  });

  it('returns 503 from the auth gate when the API is unreachable', async () => {
    const stack = await startStack();
    await stack.api.close();
    try {
      const response = await fetch(`${stack.mcp.url}/mcp`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', authorization: `Bearer ${TEST_TOKEN}` },
        body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'initialize', params: {} }),
      });
      expect(response.status).toBe(503);
      const body = (await response.json()) as { error: { code: string } };
      expect(body.error.code).toBe('UPSTREAM_UNAVAILABLE');
      expect(JSON.stringify(body)).not.toContain(TEST_TOKEN);
    } finally {
      await stack.mcp.close();
    }
  });
});
