/**
 * Minimal `fetch`-based OpenAI-compatible Chat Completions client (ADR-007).
 *
 * Works with Gemini, Groq, OpenRouter, OpenAI, local Ollama, and deterministic
 * mock HTTP servers in CI. Never logs or leaks `LLM_API_KEY`.
 */

import type { OpenAiToolDefinition } from './mcpClient.js';

export const MAX_LLM_RESPONSE_BYTES = 262_144;

export class LlmConfigError extends Error {
  constructor(message = 'LLM_API_KEY is not configured on the agent service.') {
    super(message);
    this.name = 'LlmConfigError';
  }
}

export class LlmClientError extends Error {
  readonly status: number;
  readonly code: string;
  constructor(status: number, code: string, message: string) {
    super(message);
    this.name = 'LlmClientError';
    this.status = status;
    this.code = code;
  }
}

export interface LlmToolCall {
  id: string;
  type: 'function';
  function: {
    name: string;
    arguments: string;
  };
  extra_content?: Record<string, unknown>;
}

export type LlmMessage =
  | { role: 'system'; content: string }
  | { role: 'user'; content: string }
  | { role: 'assistant'; content: string | null; tool_calls?: LlmToolCall[] }
  | { role: 'tool'; tool_call_id: string; content: string };

export interface LlmCompletionRequest {
  messages: LlmMessage[];
  tools: OpenAiToolDefinition[];
}

export interface LlmCompletionResult {
  content: string | null;
  tool_calls: LlmToolCall[];
}

export interface LlmClient {
  chatCompletion(request: LlmCompletionRequest): Promise<LlmCompletionResult>;
}

export interface LlmClientOptions {
  baseUrl: string;
  apiKey: string;
  model: string;
  timeoutMs: number;
  fetchImpl?: typeof fetch;
}

const PLACEHOLDER_KEYS = new Set(['', 'replace_with_local_key_if_needed', 'changeme', 'your_api_key']);

function parseToolCalls(raw: unknown): LlmToolCall[] {
  if (!Array.isArray(raw)) return [];
  const calls: LlmToolCall[] = [];
  for (const item of raw) {
    if (!item || typeof item !== 'object') continue;
    const rec = item as {
      id?: unknown;
      type?: unknown;
      function?: { name?: unknown; arguments?: unknown };
      extra_content?: unknown;
    };
    if (
      typeof rec.id === 'string' &&
      rec.id.length > 0 &&
      rec.function &&
      typeof rec.function.name === 'string' &&
      rec.function.name.length > 0
    ) {
      const call: LlmToolCall = {
        id: rec.id,
        type: 'function',
        function: {
          name: rec.function.name,
          arguments: typeof rec.function.arguments === 'string' ? rec.function.arguments : '{}',
        },
      };
      if (rec.extra_content !== null && typeof rec.extra_content === 'object' && !Array.isArray(rec.extra_content)) {
        call.extra_content = rec.extra_content as Record<string, unknown>;
      }
      calls.push(call);
    }
  }
  return calls;
}

export function createLlmClient(options: LlmClientOptions): LlmClient {
  const fetchImpl = options.fetchImpl ?? fetch;
  const endpoint = `${options.baseUrl.replace(/\/+$/, '')}/chat/completions`;

  return {
    async chatCompletion(request: LlmCompletionRequest): Promise<LlmCompletionResult> {
      const apiKey = options.apiKey.trim();
      if (PLACEHOLDER_KEYS.has(apiKey)) {
        throw new LlmConfigError('LLM_API_KEY is not configured. Set a valid key in the agent environment.');
      }

      const payload: Record<string, unknown> = {
        model: options.model,
        messages: request.messages,
      };
      if (request.tools.length > 0) {
        payload.tools = request.tools;
        payload.tool_choice = 'auto';
      }

      let response: Response;
      try {
        response = await fetchImpl(endpoint, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Accept: 'application/json',
            Authorization: `Bearer ${apiKey}`,
          },
          body: JSON.stringify(payload),
          signal: AbortSignal.timeout(options.timeoutMs),
        });
      } catch (error) {
        const isTimeout =
          error instanceof Error && (error.name === 'TimeoutError' || error.name === 'AbortError');
        throw new LlmClientError(
          isTimeout ? 504 : 503,
          isTimeout ? 'LLM_TIMEOUT' : 'LLM_UNAVAILABLE',
          isTimeout
            ? 'The LLM provider timed out before responding.'
            : 'Could not reach the configured LLM provider.',
        );
      }

      const text = await response.text();
      if (text.length > MAX_LLM_RESPONSE_BYTES) {
        throw new LlmClientError(502, 'LLM_RESPONSE_TOO_LARGE', 'The LLM provider returned an oversized response.');
      }

      if (!response.ok) {
        // Never echo upstream error bodies verbatim in case they reflect request headers or provider internals.
        const status = response.status === 429 ? 429 : 502;
        const code = response.status === 429 ? 'LLM_RATE_LIMITED' : 'LLM_UPSTREAM_ERROR';
        const message =
          response.status === 429
            ? 'The LLM provider rate-limited this request. Try again shortly.'
            : `The LLM provider returned HTTP ${response.status}.`;
        throw new LlmClientError(status, code, message);
      }

      let parsed: unknown;
      try {
        parsed = JSON.parse(text);
      } catch {
        throw new LlmClientError(502, 'LLM_INVALID_JSON', 'The LLM provider returned invalid JSON.');
      }

      const choices = (parsed as { choices?: unknown })?.choices;
      if (!Array.isArray(choices) || choices.length === 0) {
        throw new LlmClientError(502, 'LLM_EMPTY_RESPONSE', 'The LLM provider returned no choices.');
      }

      const first = choices[0] as { message?: { content?: unknown; tool_calls?: unknown } };
      const message = first?.message;
      if (!message || typeof message !== 'object') {
        throw new LlmClientError(502, 'LLM_INVALID_RESPONSE', 'The LLM provider returned a malformed message.');
      }

      const content = typeof message.content === 'string' ? message.content : null;
      const toolCalls = parseToolCalls(message.tool_calls);

      return { content, tool_calls: toolCalls };
    },
  };
}
