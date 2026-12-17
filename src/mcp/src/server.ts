/**
 * Express application for the UniCircle Remote MCP Server (ADR-005).
 *
 * Endpoints:
 *  - `GET  /health` - unauthenticated liveness for the Docker healthcheck.
 *  - `POST /mcp`    - Streamable HTTP MCP endpoint. Every request must carry
 *                     `Authorization: Bearer <token>`; the token is verified
 *                     against `GET {MCP_API_BASE_URL}/users/me` before any
 *                     MCP handling, and is forwarded (never stored/logged)
 *                     to the Application API by the tools.
 *
 * A fresh `McpServer` + `StreamableHTTPServerTransport` is created for every
 * request (stateless mode), so concurrent callers can never share session
 * state or credentials.
 */

import express, { type Express, type NextFunction, type Request, type RequestHandler, type Response } from 'express';
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';
import type { McpConfig } from './config.js';
import {
  ApiHttpError,
  UniCircleApiClient,
  type CallerIdentity,
} from './apiClient.js';
import { createRateLimiter } from './rateLimit.js';
import { consoleAuditSink, type AuditSink } from './audit.js';
import { registerTools } from './tools.js';

export const SERVER_NAME = 'unicircle-mcp';
export const SERVER_VERSION = '0.1.0';

export interface AppDependencies {
  fetchImpl?: typeof fetch;
  auditSink?: AuditSink;
  now?: () => number;
}

interface McpLocals {
  caller: CallerIdentity;
  api: UniCircleApiClient;
}

function errorEnvelope(code: string, message: string): { error: { code: string; message: string } } {
  return { error: { code, message } };
}

/** Returns the token of a well-formed `Authorization: Bearer <token>` header, else null. */
export function bearerToken(req: Request): string | null {
  const header = req.headers.authorization;
  if (typeof header !== 'string') return null;
  const match = /^Bearer[ \t]+(\S+)$/i.exec(header.trim());
  return match?.[1] ?? null;
}

function requireJsonContentType(maxBodyBytes: number): RequestHandler {
  return (req, res, next) => {
    const contentType = req.headers['content-type'] ?? '';
    if (!contentType.toLowerCase().startsWith('application/json')) {
      res
        .status(415)
        .json(errorEnvelope('UNSUPPORTED_MEDIA_TYPE', 'Requests must use Content-Type: application/json.'));
      return;
    }
    const declared = Number(req.headers['content-length'] ?? 0);
    if (Number.isFinite(declared) && declared > maxBodyBytes) {
      res.status(413).json(errorEnvelope('PAYLOAD_TOO_LARGE', 'The request body exceeds the configured limit.'));
      return;
    }
    next();
  };
}

export function createApp(config: McpConfig, deps: AppDependencies = {}): Express {
  const app = express();
  app.disable('x-powered-by');
  // Only the reverse proxy can reach this port (no published host port in #72).
  app.set('trust proxy', 1);

  const fetchImpl = deps.fetchImpl ?? fetch;
  const auditSink = deps.auditSink ?? consoleAuditSink;
  const now = deps.now ?? Date.now;

  app.get('/health', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });

  const rateLimit = createRateLimiter({ limit: config.rateLimitPerMin, windowMs: 60_000, now });

  /** Verifies the caller's bearer token against the API before any MCP handling. */
  const authenticate: RequestHandler = async (req, res, next) => {
    const token = bearerToken(req);
    if (token === null) {
      res
        .status(401)
        .json(errorEnvelope('UNAUTHENTICATED', 'A per-user Bearer token is required (Authorization: Bearer <token>).'));
      return;
    }

    const api = new UniCircleApiClient({
      baseUrl: config.apiBaseUrl,
      token,
      timeoutMs: config.requestTimeoutMs,
      fetchImpl,
    });

    let caller: CallerIdentity;
    try {
      caller = await api.getMe();
    } catch (error) {
      if (error instanceof ApiHttpError && (error.status === 401 || error.status === 403)) {
        res
          .status(401)
          .json(errorEnvelope('UNAUTHENTICATED', 'The Bearer token is invalid, expired or revoked.'));
        return;
      }
      res
        .status(503)
        .json(errorEnvelope('UPSTREAM_UNAVAILABLE', 'The UniCircle API could not verify the token. Try again later.'));
      return;
    }

    const locals = res.locals as McpLocals;
    locals.caller = caller;
    locals.api = api;
    next();
  };

  /** Hard request deadline; upstream calls already time out earlier via AbortSignal. */
  const requestDeadline: RequestHandler = (_req, res, next) => {
    res.setTimeout(config.requestTimeoutMs * 2, () => {
      if (!res.headersSent) {
        res.status(504).json(errorEnvelope('REQUEST_TIMEOUT', 'The request took too long.'));
      }
      res.end();
    });
    next();
  };

  app.use('/mcp', rateLimit, requestDeadline, authenticate);

  app.post('/mcp', requireJsonContentType(config.maxBodyBytes), express.json({ limit: config.maxBodyBytes }), async (req, res) => {
    const { caller, api } = res.locals as McpLocals;

    const server = new McpServer({ name: SERVER_NAME, version: SERVER_VERSION });
    const transport = new StreamableHTTPServerTransport({ sessionIdGenerator: undefined });

    registerTools(server, { api, caller, audit: auditSink, now });

    res.on('close', () => {
      void transport.close();
      void server.close();
    });

    await server.connect(transport);
    await transport.handleRequest(req, res, req.body);
  });

  const methodNotAllowed = (_req: Request, res: Response): void => {
    res.setHeader('Allow', 'POST');
    res
      .status(405)
      .json(errorEnvelope('METHOD_NOT_ALLOWED', 'This stateless MCP endpoint accepts POST requests only.'));
  };
  app.get('/mcp', methodNotAllowed);
  app.delete('/mcp', methodNotAllowed);

  app.use((_req, res) => {
    res.status(404).json(errorEnvelope('NOT_FOUND', 'The requested resource was not found.'));
  });

  // Never echo parser/upstream details: they may contain request content.
  app.use((error: unknown, _req: Request, res: Response, next: NextFunction) => {
    if (res.headersSent) {
      next(error);
      return;
    }
    const type = (error as { type?: string } | null)?.type;
    if (type === 'entity.too.large') {
      res.status(413).json(errorEnvelope('PAYLOAD_TOO_LARGE', 'The request body exceeds the configured limit.'));
      return;
    }
    if (type === 'entity.parse.failed' || type === 'charset.unsupported' || type === 'encoding.unsupported') {
      res.status(400).json(errorEnvelope('PARSE_ERROR', 'The request body could not be parsed.'));
      return;
    }
    res.status(500).json(errorEnvelope('INTERNAL_ERROR', 'An unexpected error occurred.'));
  });

  return app;
}
