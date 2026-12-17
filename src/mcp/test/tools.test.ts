import { afterEach, beforeEach, describe, expect, it } from 'vitest';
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

interface Stack {
  api: MockApi;
  mcp: McpTestServer;
  close: () => Promise<void>;
}

interface TextContent {
  type: string;
  text: string;
}

function firstJson(result: { content?: unknown }): unknown {
  const content = (result.content ?? []) as TextContent[];
  return JSON.parse(content[0]!.text);
}

describe('MCP tool surface', () => {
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

  it('lists exactly the five Student Core tools with typed strict schemas', async () => {
    const { tools } = await client.listTools();
    expect(tools.map((tool) => tool.name).sort()).toEqual([
      'cancel_registration',
      'get_activity_availability',
      'list_my_registrations',
      'register_for_activity',
      'search_activities',
    ]);

    for (const tool of tools) {
      expect(tool.description, tool.name).toBeTruthy();
      expect(tool.inputSchema.type, tool.name).toBe('object');
      expect(tool.inputSchema.additionalProperties, tool.name).toBe(false);
    }

    const search = tools.find((tool) => tool.name === 'search_activities')!;
    expect(Object.keys(search.inputSchema.properties ?? {}).sort()).toEqual(
      ['category', 'family_id', 'from', 'limit', 'offset', 'q', 'status', 'to'].sort(),
    );
    const availability = tools.find((tool) => tool.name === 'get_activity_availability')!;
    expect(availability.inputSchema.required).toEqual(['activity_id']);

    const listMine = tools.find((tool) => tool.name === 'list_my_registrations')!;
    expect(listMine.inputSchema.properties).toEqual({});
    expect(listMine.inputSchema.required ?? []).toEqual([]);
  });

  it('search_activities forwards filters to GET /api/activities', async () => {
    const result = await client.callTool({
      name: 'search_activities',
      arguments: { family_id: TEST_ACTIVITY.student_family_id, limit: 10 },
    });
    expect(result.isError).toBeFalsy();
    const page = firstJson(result) as { items: { id: string }[]; total: number };
    expect(page.items.map((item) => item.id)).toEqual([TEST_ACTIVITY.id]);
    expect(page.total).toBe(1);

    const call = stack.api.calls.find((item) => item.path === '/activities')!;
    expect(call.method).toBe('GET');
    expect(call.query).toMatchObject({ family_id: TEST_ACTIVITY.student_family_id, limit: '10' });
    expect(call.authorization).toBe(`Bearer ${TEST_TOKEN}`);
  });

  it('get_activity_availability returns the compact availability summary', async () => {
    const result = await client.callTool({
      name: 'get_activity_availability',
      arguments: { activity_id: TEST_ACTIVITY.id },
    });
    expect(result.isError).toBeFalsy();
    expect(firstJson(result)).toEqual({
      id: TEST_ACTIVITY.id,
      title: TEST_ACTIVITY.title,
      status: 'published',
      capacity: 100,
      registered_count: 3,
      spots_remaining: 97,
      starts_at: TEST_ACTIVITY.starts_at,
      ends_at: TEST_ACTIVITY.ends_at,
      location: TEST_ACTIVITY.venue,
    });
    const call = stack.api.calls.find((item) => item.path === `/activities/${TEST_ACTIVITY.id}`)!;
    expect(call.authorization).toBe(`Bearer ${TEST_TOKEN}`);
  });

  it('list_my_registrations calls GET /api/users/me/registrations', async () => {
    const result = await client.callTool({ name: 'list_my_registrations', arguments: {} });
    expect(result.isError).toBeFalsy();
    const page = firstJson(result) as { items: { registration_id: string }[]; total: number };
    expect(page.total).toBe(1);
    expect(page.items[0]!.registration_id).toBe(TEST_REGISTRATION_ID);
    expect(stack.api.calls.some((item) => item.path === '/users/me/registrations')).toBe(true);
  });

  it('register_for_activity calls POST /api/activities/{id}/registrations', async () => {
    const result = await client.callTool({
      name: 'register_for_activity',
      arguments: { activity_id: TEST_ACTIVITY.id },
    });
    expect(result.isError).toBeFalsy();
    expect(firstJson(result)).toEqual({
      registration_id: TEST_REGISTRATION_ID,
      activity_id: TEST_ACTIVITY.id,
      status: 'registered',
    });
    const call = stack.api.calls.find(
      (item) => item.method === 'POST' && item.path === `/activities/${TEST_ACTIVITY.id}/registrations`,
    )!;
    expect(call.authorization).toBe(`Bearer ${TEST_TOKEN}`);
    expect(call.body).toEqual({});
  });

  it('cancel_registration calls DELETE /api/registrations/{id}', async () => {
    const result = await client.callTool({
      name: 'cancel_registration',
      arguments: { registration_id: TEST_REGISTRATION_ID },
    });
    expect(result.isError).toBeFalsy();
    expect(firstJson(result)).toEqual({ registration_id: TEST_REGISTRATION_ID, status: 'cancelled' });
    const call = stack.api.calls.find(
      (item) => item.method === 'DELETE' && item.path === `/registrations/${TEST_REGISTRATION_ID}`,
    )!;
    expect(call.authorization).toBe(`Bearer ${TEST_TOKEN}`);
  });

  it('uses the per-request caller token, never a shared credential', async () => {
    const secondToken = 'uc_pat_second_synthetic_user_token';
    stack.api.state.users[secondToken] = { id: '22222222-2222-4222-8222-222222222222', role: 'student' };
    const secondClient = await connectClient(stack.mcp.url, secondToken);
    try {
      const result = await secondClient.callTool({ name: 'list_my_registrations', arguments: {} });
      expect(result.isError).toBeFalsy();
      const registrationCall = stack.api.calls.filter((item) => item.path === '/users/me/registrations').at(-1)!;
      expect(registrationCall.authorization).toBe(`Bearer ${secondToken}`);
    } finally {
      await secondClient.close();
    }
  });
});

describe('MCP tool input validation (rejected before the API is called)', () => {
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

  function businessCalls(): number {
    return stack.api.calls.filter((call) => call.path !== '/users/me').length;
  }

  async function expectRejected(name: string, args: Record<string, unknown>): Promise<void> {
    const result = await client.callTool({ name, arguments: args });
    expect(result.isError).toBe(true);
    const content = (result.content ?? []) as TextContent[];
    expect(content[0]!.text).toMatch(/Invalid arguments/);
    expect(businessCalls()).toBe(0);
  }

  it('rejects a non-UUID activity_id', async () => {
    await expectRejected('get_activity_availability', { activity_id: 'not-a-uuid' });
  });

  it('rejects unexpected extra fields (additionalProperties: false)', async () => {
    await expectRejected('get_activity_availability', { activity_id: TEST_ACTIVITY.id, admin: true });
  });

  it('rejects an overlong free-text query (> 100 chars)', async () => {
    await expectRejected('search_activities', { q: 'x'.repeat(101) });
  });

  it('rejects a limit outside 1-50', async () => {
    await expectRejected('search_activities', { limit: 51 });
  });

  it('rejects an unknown status enum value', async () => {
    await expectRejected('search_activities', { status: 'deleted' });
  });

  it('rejects arguments for the zero-argument list tool', async () => {
    await expectRejected('list_my_registrations', { limit: 5 });
  });

  it('rejects a missing required activity_id', async () => {
    await expectRejected('register_for_activity', {});
  });
});
