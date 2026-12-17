/**
 * Express application for the UniCircle In-App AI Agent Service (ADR-007).
 *
 * Endpoints:
 *  - `GET  /health`         - unauthenticated internal liveness probe.
 *  - `POST /api/agent/chat` - requires `Authorization: Bearer <token>`,
 *                             validates request body with Zod, discovers tools
 *                             from `MCP_SERVER_URL` at runtime using the
 *                             caller's token, and runs the bounded LLM loop.
 */

import express, { type Express, type NextFunction, type Request, type RequestHandler, type Response } from 'express';
import { z } from 'zod';
import { runAgentTurn } from './agentLoop.js';
import { consoleAuditSink, type AuditSink } from './audit.js';
import type { AgentConfig } from './config.js';
import { createLlmClient, LlmClientError, LlmConfigError, type LlmClient } from './llmClient.js';
import { connectMcpSession, McpAuthError, McpUpstreamError, type McpSession } from './mcpClient.js';
import { createRateLimiter } from './rateLimit.js';

export interface AppDependencies {
  fetchImpl?: typeof fetch;
  auditSink?: AuditSink;
  now?: () => number;
  llmClient?: LlmClient;
  connectMcp?: (bearerHeader: string) => Promise<McpSession>;
}

const historyItemSchema = z
  .object({
    role: z.enum(['user', 'assistant']),
    content: z.string().min(1).max(4_000),
  })
  .strict();

const chatRequestSchema = z
  .object({
    message: z.string().trim().min(1, 'Message must not be empty.').max(2_000, 'Message must be at most 2000 characters.'),
    history: z.array(historyItemSchema).max(20).optional(),
  })
  .strict();

function errorEnvelope(
  code: string,
  message: string,
  details?: { field: string; message: string }[],
): { error: { code: string; message: string; details?: { field: string; message: string }[] } } {
  return details ? { error: { code, message, details } } : { error: { code, message } };
}

/** Extracts the token from `Authorization: Bearer <token>`, else null. */
export function extractBearerToken(req: Request): string | null {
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
      res.status(413).json(errorEnvelope('PAYLOAD_TOO_LARGE', 'The request body exceeds the 32KB limit.'));
      return;
    }
    next();
  };
}

export function createApp(config: AgentConfig, deps: AppDependencies = {}): Express {
  const app = express();
  app.disable('x-powered-by');
  app.set('trust proxy', 1);

  const auditSink = deps.auditSink ?? consoleAuditSink;
  const now = deps.now ?? Date.now;
  const llm =
    deps.llmClient ??
    createLlmClient({
      baseUrl: config.llmBaseUrl,
      apiKey: config.llmApiKey,
      model: config.llmModel,
      timeoutMs: config.requestTimeoutMs,
      fetchImpl: deps.fetchImpl,
    });

  const connectMcp =
    deps.connectMcp ??
    ((bearerHeader: string) =>
      connectMcpSession({
        mcpServerUrl: config.mcpServerUrl,
        bearerHeader,
        timeoutMs: config.requestTimeoutMs,
      }));

  app.get('/health', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });

  const rateLimit = createRateLimiter({
    limit: config.rateLimitPerMin,
    windowMs: 60_000,
    now,
  });

  app.post(
    '/api/agent/chat',
    rateLimit,
    requireJsonContentType(config.maxBodyBytes),
    express.json({ limit: config.maxBodyBytes }),
    async (req, res) => {
      const startedAt = now();
      const token = extractBearerToken(req);
      if (token === null) {
        auditSink({
          timestamp: new Date().toISOString(),
          event: 'agent_chat',
          steps: 0,
          tool_count: 0,
          status: 'unauthorized',
          latency_ms: Math.max(0, now() - startedAt),
        });
        res
          .status(401)
          .json(errorEnvelope('UNAUTHENTICATED', 'A per-user Bearer token is required (Authorization: Bearer <token>).'));
        return;
      }

      const parsed = chatRequestSchema.safeParse(req.body);
      if (!parsed.success) {
        const details = parsed.error.issues.map((issue) => ({
          field: issue.path.join('.') || 'body',
          message: issue.message,
        }));
        res.status(400).json(errorEnvelope('VALIDATION_ERROR', 'Invalid agent chat request.', details));
        return;
      }

      const bearerHeader = `Bearer ${token}`;
      const secretsToScrub = [token, config.llmApiKey].filter((s) => s.length > 0);

      try {
        const result = await runAgentTurn({
          message: parsed.data.message,
          history: parsed.data.history,
          maxSteps: config.maxAgentSteps,
          connectMcp: () => connectMcp(bearerHeader),
          llm,
          secretsToScrub,
          now,
        });

        auditSink({
          timestamp: new Date().toISOString(),
          event: 'agent_chat',
          steps: result.steps,
          tool_count: result.tool_calls.length,
          status: 'ok',
          latency_ms: Math.max(0, now() - startedAt),
        });

        res.status(200).json(result);
      } catch (error) {
        const latencyMs = Math.max(0, now() - startedAt);
        if (error instanceof McpAuthError) {
          auditSink({
            timestamp: new Date().toISOString(),
            event: 'agent_chat',
            steps: 0,
            tool_count: 0,
            status: 'unauthorized',
            latency_ms: latencyMs,
          });
          res
            .status(401)
            .json(errorEnvelope('UNAUTHENTICATED', 'The Bearer token is invalid, expired, or revoked.'));
          return;
        }

        auditSink({
          timestamp: new Date().toISOString(),
          event: 'agent_chat',
          steps: 0,
          tool_count: 0,
          status: 'error',
          latency_ms: latencyMs,
        });

        if (error instanceof LlmConfigError) {
          res.status(503).json(errorEnvelope('LLM_NOT_CONFIGURED', error.message));
          return;
        }
        if (error instanceof LlmClientError) {
          res.status(error.status).json(errorEnvelope(error.code, error.message));
          return;
        }
        if (error instanceof McpUpstreamError) {
          res.status(503).json(errorEnvelope(error.code, error.message));
          return;
        }
        res.status(500).json(errorEnvelope('INTERNAL_ERROR', 'An unexpected error occurred while running the agent.'));
      }
    },
  );

  app.use((_req, res) => {
    res.status(404).json(errorEnvelope('NOT_FOUND', 'The requested resource was not found.'));
  });

  app.use((error: unknown, _req: Request, res: Response, next: NextFunction) => {
    if (res.headersSent) {
      next(error);
      return;
    }
    const type = (error as { type?: string } | null)?.type;
    if (type === 'entity.too.large') {
      res.status(413).json(errorEnvelope('PAYLOAD_TOO_LARGE', 'The request body exceeds the 32KB limit.'));
      return;
    }
    if (type === 'entity.parse.failed' || type === 'charset.unsupported' || type === 'encoding.unsupported') {
      res.status(400).json(errorEnvelope('PARSE_ERROR', 'The request body could not be parsed as JSON.'));
      return;
    }
    res.status(500).json(errorEnvelope('INTERNAL_ERROR', 'An unexpected error occurred.'));
  });

  return app;
}
