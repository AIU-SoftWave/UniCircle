import { ApiError } from './client';
import type { ErrorEnvelope } from './types';

export interface AgentHistoryMessage {
  role: 'user' | 'assistant';
  content: string;
}

export interface AgentToolCallTrace {
  step: number;
  name: string;
  arguments: Record<string, unknown>;
  status: 'ok' | 'error';
  summary: string;
  latency_ms: number;
}

export interface AgentChatResponse {
  reply: string;
  discovered_tools: string[];
  tool_calls: AgentToolCallTrace[];
  steps: number;
}

async function parseAgentError(res: Response): Promise<ApiError> {
  try {
    const data = (await res.json()) as Partial<ErrorEnvelope>;
    if (data.error && typeof data.error.code === 'string' && typeof data.error.message === 'string') {
      return new ApiError(res.status, data.error);
    }
  } catch {
    // Non-JSON response; fall back to HTTP status text.
  }
  return new ApiError(res.status, {
    code: `HTTP_${res.status}`,
    message: res.statusText || `Agent request failed with HTTP ${res.status}.`,
  });
}

/**
 * Sends a chat turn to the In-App AI Agent (`POST /api/agent/chat`) using the
 * user's in-memory MCP Bearer token. Never persists or logs the token.
 */
export async function sendAgentMessage(
  token: string,
  message: string,
  history: AgentHistoryMessage[] = [],
): Promise<AgentChatResponse> {
  const res = await fetch('/api/agent/chat', {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify({
      message,
      ...(history.length > 0 ? { history } : {}),
    }),
  });

  if (!res.ok) {
    throw await parseAgentError(res);
  }

  return (await res.json()) as AgentChatResponse;
}
