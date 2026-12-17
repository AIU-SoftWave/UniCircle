/**
 * Per-request Streamable HTTP MCP client helper (ADR-007).
 *
 * Creates a fresh `@modelcontextprotocol/sdk` `Client` and
 * `StreamableHTTPClientTransport` carrying the caller's `Authorization: Bearer`
 * header, discovers tools at runtime via `listTools()`, executes tool calls
 * with bounded output size, and closes the transport in `finally` so
 * credentials are never shared across users or requests.
 */

import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import type { Tool } from '@modelcontextprotocol/sdk/types.js';

export const MAX_TOOL_OUTPUT_CHARS = 16_000;

export class McpAuthError extends Error {
  readonly status = 401;
  constructor(message = 'The Bearer token was rejected by the MCP server.') {
    super(message);
    this.name = 'McpAuthError';
  }
}

export class McpUpstreamError extends Error {
  readonly code: string;
  constructor(code: string, message: string) {
    super(message);
    this.name = 'McpUpstreamError';
    this.code = code;
  }
}

export interface DiscoveredMcpTool {
  name: string;
  description: string;
  inputSchema: Record<string, unknown>;
}

export interface McpToolExecutionResult {
  isError: boolean;
  text: string;
  truncated: boolean;
}

export interface McpSession {
  listTools(): Promise<DiscoveredMcpTool[]>;
  callTool(name: string, args: Record<string, unknown>): Promise<McpToolExecutionResult>;
  close(): Promise<void>;
}

export interface OpenAiToolDefinition {
  type: 'function';
  function: {
    name: string;
    description: string;
    parameters: Record<string, unknown>;
  };
}

/** Converts a runtime-discovered MCP tool into an OpenAI-compatible tool definition. */
export function mcpToolToOpenAiTool(tool: DiscoveredMcpTool): OpenAiToolDefinition {
  const schema =
    tool.inputSchema && typeof tool.inputSchema === 'object'
      ? tool.inputSchema
      : { type: 'object', properties: {} };

  return {
    type: 'function',
    function: {
      name: tool.name,
      description: tool.description || tool.name,
      parameters: schema,
    },
  };
}

function isHttp401Error(error: unknown): boolean {
  if (error === null || typeof error !== 'object') return false;
  const record = error as { code?: unknown; status?: unknown; statusCode?: unknown; message?: unknown };
  if (record.code === 401 || record.status === 401 || record.statusCode === 401) {
    return true;
  }
  if (typeof record.message === 'string') {
    return /\b401\b/.test(record.message) || /HTTP 401/i.test(record.message);
  }
  return false;
}

function extractTextContent(content: unknown): string {
  if (!Array.isArray(content)) {
    return JSON.stringify(content ?? null);
  }
  const parts: string[] = [];
  for (const item of content) {
    if (item && typeof item === 'object' && 'type' in item) {
      const typed = item as { type?: unknown; text?: unknown };
      if (typed.type === 'text' && typeof typed.text === 'string') {
        parts.push(typed.text);
      } else {
        parts.push(JSON.stringify(item));
      }
    } else {
      parts.push(JSON.stringify(item));
    }
  }
  return parts.join('\n');
}

export function truncateToolOutput(text: string, maxChars: number = MAX_TOOL_OUTPUT_CHARS): {
  text: string;
  truncated: boolean;
} {
  if (text.length <= maxChars) {
    return { text, truncated: false };
  }
  return {
    text: text.slice(0, maxChars),
    truncated: true,
  };
}

function normalizeMcpTool(tool: Tool): DiscoveredMcpTool {
  return {
    name: tool.name,
    description: tool.description ?? tool.title ?? tool.name,
    inputSchema: (tool.inputSchema ?? { type: 'object', properties: {} }) as Record<string, unknown>,
  };
}

export interface ConnectMcpOptions {
  mcpServerUrl: string;
  bearerHeader: string;
  timeoutMs: number;
}

/**
 * Opens an isolated per-request MCP client session using the caller's Bearer
 * header. Callers MUST invoke `session.close()` in a `finally` block.
 */
export async function connectMcpSession(options: ConnectMcpOptions): Promise<McpSession> {
  const transport = new StreamableHTTPClientTransport(new URL(options.mcpServerUrl), {
    requestInit: {
      headers: {
        Authorization: options.bearerHeader,
      },
    },
  });

  const client = new Client({
    name: 'unicircle-agent',
    version: '0.1.0',
  });

  try {
    await client.connect(transport, { timeout: options.timeoutMs });
  } catch (error) {
    await transport.close().catch(() => undefined);
    if (isHttp401Error(error)) {
      throw new McpAuthError();
    }
    throw new McpUpstreamError('MCP_CONNECTION_FAILED', 'Could not connect to the Remote MCP Server.');
  }

  return {
    async listTools(): Promise<DiscoveredMcpTool[]> {
      try {
        const result = await client.listTools(undefined, { timeout: options.timeoutMs });
        return result.tools.map(normalizeMcpTool);
      } catch (error) {
        if (isHttp401Error(error)) {
          throw new McpAuthError();
        }
        throw new McpUpstreamError('MCP_LIST_TOOLS_FAILED', 'Could not discover tools from the Remote MCP Server.');
      }
    },

    async callTool(name: string, args: Record<string, unknown>): Promise<McpToolExecutionResult> {
      try {
        const result = await client.callTool(
          { name, arguments: args },
          undefined,
          { timeout: options.timeoutMs },
        );
        const rawText = extractTextContent(result.content);
        const bounded = truncateToolOutput(rawText, MAX_TOOL_OUTPUT_CHARS);
        return {
          isError: Boolean(result.isError),
          text: bounded.text,
          truncated: bounded.truncated,
        };
      } catch (error) {
        if (isHttp401Error(error)) {
          throw new McpAuthError();
        }
        throw new McpUpstreamError('MCP_TOOL_CALL_FAILED', `Tool call '${name}' failed due to an MCP transport error.`);
      }
    },

    async close(): Promise<void> {
      await client.close().catch(() => undefined);
      await transport.close().catch(() => undefined);
    },
  };
}
