/**
 * Test harness: a local mock of the UniCircle Application API plus a real MCP
 * server (Express app on an ephemeral port) and a real Streamable HTTP MCP
 * client. Nothing here touches a database or the internet.
 */

import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import express from 'express';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import { createApp, type AppDependencies } from '../src/server.js';
import type { McpConfig } from '../src/config.js';
import type { AuditEntry } from '../src/audit.js';

/** Synthetic bearer token used across the MCP tests (never a real credential). */
export const TEST_TOKEN = 'uc_pat_vitest_synthetic_token_0123456789abcdef';

export const TEST_USER = {
  id: '11111111-1111-4111-8111-111111111111',
  role: 'student',
} as const;

export interface TestActivity {
  id: string;
  student_family_id: string;
  title: string;
  starts_at: string;
  ends_at: string;
  venue: string;
  seat_capacity: number;
  registered_count: number;
  remaining_seats: number;
  status: string;
}

export const TEST_ACTIVITY: TestActivity = {
  id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  student_family_id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
  title: 'Synthetic Hackathon Event',
  starts_at: '2026-12-20T09:00:00Z',
  ends_at: '2026-12-20T17:00:00Z',
  venue: 'Campus Hall A',
  seat_capacity: 100,
  registered_count: 3,
  remaining_seats: 97,
  status: 'published',
};

export const TEST_REGISTRATION_ID = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';

export interface RecordedApiCall {
  method: string;
  path: string;
  query: Record<string, string>;
  authorization: string | undefined;
  body: unknown;
}

export type Interceptor = (call: { method: string; path: string }) =>
  | { status: number; body: unknown }
  | { delayMs: number }
  | undefined;

export interface MockApiState {
  /** token -> user returned by GET /api/users/me */
  users: Record<string, { id: string; role: string }>;
  activities: TestActivity[];
  intercept?: Interceptor;
}

export interface MockApi {
  baseUrl: string;
  calls: RecordedApiCall[];
  state: MockApiState;
  close: () => Promise<void>;
}

export async function startMockApi(stateOverrides: Partial<MockApiState> = {}): Promise<MockApi> {
  const state: MockApiState = {
    users: { [TEST_TOKEN]: { ...TEST_USER } },
    activities: [{ ...TEST_ACTIVITY }],
    ...stateOverrides,
  };
  const calls: RecordedApiCall[] = [];

  const app = express();
  app.use(express.json());

  app.use('/api', (req, res, next) => {
    calls.push({
      method: req.method,
      path: req.path,
      query: Object.fromEntries(new URL(req.originalUrl, 'http://mock').searchParams),
      authorization: req.headers.authorization,
      body: req.body,
    });
    void next();
  });

  app.use('/api', async (req, res, next) => {
    const action = state.intercept?.({ method: req.method, path: req.path });
    if (action === undefined) {
      next();
      return;
    }
    if ('delayMs' in action) {
      await new Promise((resolve) => setTimeout(resolve, action.delayMs));
      next();
      return;
    }
    res.status(action.status).json(action.body);
  });

  const requireUser = (req: express.Request, res: express.Response): { id: string; role: string } | null => {
    const token = (req.headers.authorization ?? '').replace(/^Bearer\s+/i, '');
    const user = state.users[token];
    if (!user) {
      res.status(401).json({ error: { code: 'UNAUTHENTICATED', message: 'Sign in to use this endpoint.' } });
      return null;
    }
    return user;
  };

  app.get('/api/users/me', (req, res) => {
    const user = requireUser(req, res);
    if (!user) return;
    res.json({
      id: user.id,
      // Deliberately included by the real API; the MCP server must never log it.
      email: 'user1@example.test',
      role: user.role,
      created_at: '2026-01-01T00:00:00Z',
    });
  });

  app.get('/api/activities', (req, res) => {
    if (!requireUser(req, res)) return;
    const limit = Number(req.query.limit ?? 20);
    const offset = Number(req.query.offset ?? 0);
    const items = state.activities.filter((activity) =>
      req.query.family_id === undefined ? true : activity.student_family_id === req.query.family_id,
    );
    res.json({ items, limit, offset, total: items.length });
  });

  app.get('/api/activities/:activityId', (req, res) => {
    if (!requireUser(req, res)) return;
    const activity = state.activities.find((item) => item.id === req.params.activityId);
    if (!activity) {
      res.status(404).json({ error: { code: 'NOT_FOUND', message: 'The requested resource was not found.' } });
      return;
    }
    res.json(activity);
  });

  app.get('/api/users/me/registrations', (req, res) => {
    if (!requireUser(req, res)) return;
    res.json({
      items: [
        {
          registration_id: TEST_REGISTRATION_ID,
          status: 'registered',
          registered_at: '2026-12-10T10:00:00Z',
          cancelled_at: null,
          activity: { ...TEST_ACTIVITY },
        },
      ],
      limit: 20,
      offset: 0,
      total: 1,
    });
  });

  app.post('/api/activities/:activityId/registrations', (req, res) => {
    if (!requireUser(req, res)) return;
    res.status(201).json({
      registration_id: TEST_REGISTRATION_ID,
      activity_id: req.params.activityId,
      status: 'registered',
    });
  });

  app.delete('/api/registrations/:registrationId', (req, res) => {
    if (!requireUser(req, res)) return;
    res.status(204).end();
  });

  const server: Server = createServer(app);
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address() as AddressInfo;

  return {
    baseUrl: `http://127.0.0.1:${port}/api`,
    calls,
    state,
    close: () => new Promise<void>((resolve, reject) => server.close((error) => (error ? reject(error) : resolve()))),
  };
}

export interface McpTestServer {
  url: string;
  audits: AuditEntry[];
  config: McpConfig;
  close: () => Promise<void>;
}

export async function startMcpServer(
  apiBaseUrl: string,
  options: { config?: Partial<McpConfig>; deps?: AppDependencies } = {},
): Promise<McpTestServer> {
  const audits: AuditEntry[] = [];
  const config: McpConfig = {
    port: 0,
    apiBaseUrl,
    requestTimeoutMs: 2_000,
    maxBodyBytes: 65_536,
    rateLimitPerMin: 60,
    ...options.config,
  };
  const app = createApp(config, {
    auditSink: (entry) => audits.push(entry),
    ...options.deps,
  });

  const server = createServer(app);
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address() as AddressInfo;

  return {
    url: `http://127.0.0.1:${port}`,
    audits,
    config,
    close: () => new Promise<void>((resolve, reject) => server.close((error) => (error ? reject(error) : resolve()))),
  };
}

export async function connectClient(baseUrl: string, token: string = TEST_TOKEN): Promise<Client> {
  const transport = new StreamableHTTPClientTransport(new URL(`${baseUrl}/mcp`), {
    requestInit: { headers: { authorization: `Bearer ${token}` } },
  });
  const client = new Client({ name: 'vitest-mcp-client', version: '0.0.0' });
  await client.connect(transport);
  return client;
}

/** Convenience wrapper for a full isolated stack. */
export async function startStack(options: {
  config?: Partial<McpConfig>;
  api?: Partial<MockApiState>;
  deps?: AppDependencies;
} = {}): Promise<{ api: MockApi; mcp: McpTestServer; close: () => Promise<void> }> {
  const api = await startMockApi(options.api);
  const mcp = await startMcpServer(api.baseUrl, { config: options.config, deps: options.deps });
  return {
    api,
    mcp,
    close: async () => {
      await mcp.close();
      await api.close();
    },
  };
}
