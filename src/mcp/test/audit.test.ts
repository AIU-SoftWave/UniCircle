import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import type { Client } from '@modelcontextprotocol/sdk/client/index.js';
import {
  connectClient,
  startStack,
  TEST_ACTIVITY,
  TEST_TOKEN,
  TEST_USER,
  type MockApi,
  type McpTestServer,
} from './helpers.js';

interface Stack {
  api: MockApi;
  mcp: McpTestServer;
  close: () => Promise<void>;
}

describe('Redacted structured audit logging', () => {
  let stack: Stack;
  let client: Client;

  beforeEach(async () => {
    stack = await startStack();
    client = await connectClient(stack.mcp.url);
  });

  afterEach(async () => {
    await client.close();
    await stack.close();
  });

  it('logs one structured line per successful tool call', async () => {
    await client.callTool({ name: 'search_activities', arguments: { limit: 5 } });

    expect(stack.mcp.audits).toHaveLength(1);
    const entry = stack.mcp.audits[0]!;
    expect(Object.keys(entry).sort()).toEqual(
      ['caller_id', 'event', 'latency_ms', 'role', 'status', 'timestamp', 'tool_name'].sort(),
    );
    expect(entry).toMatchObject({
      event: 'mcp_tool_call',
      caller_id: TEST_USER.id,
      role: TEST_USER.role,
      tool_name: 'search_activities',
      status: 'success',
    });
    expect(Number.isInteger(entry.latency_ms)).toBe(true);
    expect(entry.latency_ms).toBeGreaterThanOrEqual(0);
    expect(new Date(entry.timestamp).toString()).not.toBe('Invalid Date');
  });

  it('marks failed tool calls as error', async () => {
    stack.api.state.intercept = ({ method, path }) =>
      method === 'POST' && path === `/activities/${TEST_ACTIVITY.id}/registrations`
        ? { status: 409, body: { error: { code: 'DUPLICATE_REGISTRATION', message: 'Already registered.' } } }
        : undefined;

    await client.callTool({ name: 'register_for_activity', arguments: { activity_id: TEST_ACTIVITY.id } });

    expect(stack.mcp.audits).toHaveLength(1);
    expect(stack.mcp.audits[0]!.status).toBe('error');
    expect(stack.mcp.audits[0]!.tool_name).toBe('register_for_activity');
  });

  it('never emits the bearer token or PII in audit lines', async () => {
    await client.callTool({ name: 'get_activity_availability', arguments: { activity_id: TEST_ACTIVITY.id } });
    await client.callTool({ name: 'list_my_registrations', arguments: {} });

    const serialized = JSON.stringify(stack.mcp.audits);
    expect(serialized).not.toContain(TEST_TOKEN);
    expect(serialized).not.toContain('uc_pat_');
    expect(serialized).not.toContain('user1@example.test');
    expect(serialized).not.toContain('Bearer');
  });
});
