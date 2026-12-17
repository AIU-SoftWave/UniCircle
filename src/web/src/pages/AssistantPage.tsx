import { useEffect, useState, type FormEvent } from 'react';
import {
  sendAgentMessage,
  type AgentHistoryMessage,
  type AgentToolCallTrace,
} from '../api/agent';
import { createToken, revokeToken, type ApiTokenInfo, type TokenScope } from '../api/tokens';
import { PageHeader, StatusAlert } from '../components/StatusAlert';
import { formatApiError } from '../utils/format';

interface ChatMessage {
  id: string;
  role: 'user' | 'assistant';
  content: string;
  tool_calls?: AgentToolCallTrace[];
  discovered_tools?: string[];
  steps?: number;
}

const SUGGESTED_PROMPTS = [
  'Find open robotics or cloud workshops, check available spots, and register me.',
  'List my current registrations and show me other published activities with open seats.',
  'Search published activities and check seat availability for the first match.',
] as const;

/**
 * In-App AI Assistant page (ADR-007, Issue #73).
 *
 * Security invariant: The personal MCP Bearer token is held strictly in React
 * component memory and cleared on unmount or revoke — NEVER written to
 * localStorage, sessionStorage, chat history, or console logs.
 */
export function AssistantPage() {
  // Active in-memory bearer token (never persisted to web storage).
  const [activeToken, setActiveToken] = useState<string | null>(null);
  const [sessionTokenInfo, setSessionTokenInfo] = useState<ApiTokenInfo | null>(null);
  const [tokenSource, setTokenSource] = useState<'session' | 'pasted' | null>(null);

  // Token setup controls
  const [scope, setScope] = useState<TokenScope>('read_write');
  const [pastedInput, setPastedInput] = useState('');
  const [tokenBusy, setTokenBusy] = useState(false);

  // Chat state
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [discoveredTools, setDiscoveredTools] = useState<string[]>([]);
  const [prompt, setPrompt] = useState('');
  const [sending, setSending] = useState(false);

  const [error, setError] = useState<{ title?: string; message: string; details: string[] } | null>(
    null,
  );
  const [notice, setNotice] = useState<{ title?: string; message: string } | null>(null);

  // Clear in-memory token on unmount.
  useEffect(() => {
    return () => {
      setActiveToken(null);
      setPastedInput('');
    };
  }, []);

  async function handleStartSessionToken() {
    setTokenBusy(true);
    setError(null);
    setNotice(null);
    try {
      const created = await createToken({
        name: `In-App Assistant (${scope})`,
        scope,
        expires_in_days: 1,
      });
      setActiveToken(created.token);
      setSessionTokenInfo(created.token_info);
      setTokenSource('session');
      setPastedInput('');
      setNotice({
        title: 'Session token active (in memory only)',
        message: `Minted a temporary ${created.token_info.scope} token (${created.token_info.token_prefix}…). It is stored only in memory and will clear when you leave this page.`,
      });
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setTokenBusy(false);
    }
  }

  function handleUsePastedToken(e: FormEvent) {
    e.preventDefault();
    const trimmed = pastedInput.trim();
    if (!trimmed) return;
    setError(null);
    setActiveToken(trimmed);
    setSessionTokenInfo(null);
    setTokenSource('pasted');
    setPastedInput('');
    setNotice({
      title: 'Personal token loaded (in memory only)',
      message: 'Your pasted MCP token is held only in component memory and will clear when you leave this page.',
    });
  }

  async function handleRevokeAndClear() {
    setTokenBusy(true);
    setError(null);
    setNotice(null);
    try {
      if (sessionTokenInfo) {
        await revokeToken(sessionTokenInfo.id);
      }
      setActiveToken(null);
      setSessionTokenInfo(null);
      setTokenSource(null);
      setNotice({
        title: sessionTokenInfo ? 'Token revoked and cleared' : 'Token cleared',
        message: sessionTokenInfo
          ? 'The session token was revoked on the server and removed from memory.'
          : 'The token was removed from memory.',
      });
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setTokenBusy(false);
    }
  }

  async function submitMessage(text: string) {
    const trimmed = text.trim();
    if (!trimmed || !activeToken || sending) return;

    setError(null);
    setSending(true);

    const history: AgentHistoryMessage[] = messages.slice(-16).map((m) => ({
      role: m.role,
      content: m.content,
    }));

    const userMsg: ChatMessage = {
      id: `user-${Date.now()}`,
      role: 'user',
      content: trimmed,
    };

    setMessages((prev) => [...prev, userMsg]);
    setPrompt('');

    try {
      const response = await sendAgentMessage(activeToken, trimmed, history);
      setDiscoveredTools(response.discovered_tools);
      const assistantMsg: ChatMessage = {
        id: `assistant-${Date.now()}`,
        role: 'assistant',
        content: response.reply,
        tool_calls: response.tool_calls,
        discovered_tools: response.discovered_tools,
        steps: response.steps,
      };
      setMessages((prev) => [...prev, assistantMsg]);
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setSending(false);
    }
  }

  function handleChatSubmit(e: FormEvent) {
    e.preventDefault();
    void submitMessage(prompt);
  }

  return (
    <div className="stack-lg">
      <PageHeader
        title="AI Assistant"
        subtitle="Multi-step UniCircle assistant powered by runtime MCP tool discovery and your personal scoped token."
      />

      {notice && <StatusAlert kind="success" title={notice.title} message={notice.message} />}
      {error && (
        <StatusAlert
          kind="error"
          title={error.title}
          message={error.message}
          details={error.details}
        />
      )}

      <section className="card stack" aria-label="MCP Token Setup">
        <div className="card-meta">
          <h2>Session Token (In-Memory Only)</h2>
          <span className={`badge ${activeToken ? 'badge-ok' : 'badge-neutral'}`}>
            {activeToken ? 'Connected' : 'Not configured'}
          </span>
          {sessionTokenInfo && (
            <span
              className={`badge ${
                sessionTokenInfo.scope === 'read_write' ? 'badge-role-organizer' : 'badge-neutral'
              }`}
            >
              {sessionTokenInfo.scope}
            </span>
          )}
        </div>

        <p className="muted small">
          Every assistant request forwards your personal MCP Bearer token to the Remote MCP server.
          Tokens stay strictly in React memory (never saved to <code>localStorage</code> or{' '}
          <code>sessionStorage</code>).
        </p>

        {activeToken ? (
          <div className="button-row">
            <span className="muted small">
              {tokenSource === 'session' && sessionTokenInfo
                ? `Active session token: ${sessionTokenInfo.token_prefix}…`
                : 'Active pasted personal token (masked)'}
            </span>
            <button
              type="button"
              className="btn btn-danger btn-sm"
              onClick={handleRevokeAndClear}
              disabled={tokenBusy || sending}
            >
              {tokenBusy
                ? 'Working…'
                : sessionTokenInfo
                  ? 'Revoke & Clear'
                  : 'Clear Token'}
            </button>
          </div>
        ) : (
          <div className="grid-2">
            <div className="stack-xs">
              <strong>Option 1: Mint a temporary session token</strong>
              <label className="field">
                <span>Token scope</span>
                <select
                  value={scope}
                  onChange={(e) => setScope(e.target.value as TokenScope)}
                  disabled={tokenBusy}
                >
                  <option value="read_only">read_only — Search &amp; view registrations</option>
                  <option value="read_write">read_write — Also register &amp; cancel</option>
                </select>
              </label>
              <div>
                <button
                  type="button"
                  className="btn btn-primary btn-sm"
                  onClick={handleStartSessionToken}
                  disabled={tokenBusy}
                >
                  {tokenBusy ? 'Starting…' : 'Start Session Token'}
                </button>
              </div>
            </div>

            <form className="stack-xs" onSubmit={handleUsePastedToken}>
              <strong>Option 2: Paste an existing MCP token</strong>
              <label className="field">
                <span>Personal MCP token</span>
                <input
                  type="password"
                  value={pastedInput}
                  onChange={(e) => setPastedInput(e.target.value)}
                  placeholder="uc_pat_…"
                  autoComplete="off"
                  spellCheck={false}
                />
              </label>
              <div>
                <button
                  type="submit"
                  className="btn btn-secondary btn-sm"
                  disabled={pastedInput.trim().length === 0}
                >
                  Use Pasted Token
                </button>
              </div>
            </form>
          </div>
        )}
      </section>

      <section className="card stack" aria-label="AI Assistant Chat">
        <div className="assistant-header">
          <h2>Conversation</h2>
          {discoveredTools.length > 0 && (
            <div className="card-meta" aria-label="Discovered MCP tools">
              <span className="muted small">Discovered MCP tools:</span>
              {discoveredTools.map((toolName) => (
                <span key={toolName} className="badge badge-neutral">
                  {toolName}
                </span>
              ))}
            </div>
          )}
        </div>

        <div className="stack-xs">
          <span className="muted small">Suggested multi-step prompts:</span>
          <div className="button-row">
            {SUGGESTED_PROMPTS.map((suggestion) => (
              <button
                key={suggestion}
                type="button"
                className="btn btn-secondary btn-sm"
                disabled={!activeToken || sending}
                onClick={() => void submitMessage(suggestion)}
              >
                {suggestion}
              </button>
            ))}
          </div>
        </div>

        <div className="chat-thread" aria-live="polite">
          {messages.length === 0 ? (
            <p className="muted">
              {activeToken
                ? 'Ask a question or pick a suggested multi-step prompt above. Tool calls discovered from the MCP server will appear beneath each reply.'
                : 'Start a session token or paste a personal MCP token above to begin chatting.'}
            </p>
          ) : (
            messages.map((msg) => (
              <article
                key={msg.id}
                className={`chat-message ${
                  msg.role === 'user' ? 'chat-message-user' : 'chat-message-assistant'
                }`}
              >
                <div className="chat-message-header">
                  <strong>{msg.role === 'user' ? 'You' : 'UniCircle Assistant'}</strong>
                  {msg.role === 'assistant' && typeof msg.steps === 'number' && (
                    <span className="muted small">
                      {msg.steps} {msg.steps === 1 ? 'step' : 'steps'}
                    </span>
                  )}
                </div>

                <p className="chat-message-body">{msg.content}</p>

                {msg.tool_calls && msg.tool_calls.length > 0 && (
                  <details className="tool-trace" open>
                    <summary className="tool-trace-summary">
                      Tool Calls ({msg.tool_calls.length})
                    </summary>
                    <ol className="tool-trace-list">
                      {msg.tool_calls.map((tc, idx) => (
                        <li key={`${msg.id}-tc-${idx}`} className="tool-trace-item">
                          <div className="card-meta">
                            <span className="badge badge-neutral">Step {tc.step}</span>
                            <code>{tc.name}</code>
                            <span
                              className={`badge ${
                                tc.status === 'ok' ? 'badge-ok' : 'badge-danger'
                              }`}
                            >
                              {tc.status}
                            </span>
                            <span className="muted small">{tc.latency_ms} ms</span>
                          </div>
                          <pre className="tool-trace-args">
                            {JSON.stringify(tc.arguments, null, 2)}
                          </pre>
                          <p className="muted small">{tc.summary}</p>
                        </li>
                      ))}
                    </ol>
                  </details>
                )}
              </article>
            ))
          )}
        </div>

        <form className="chat-form" onSubmit={handleChatSubmit}>
          <label className="field chat-input-field">
            <span className="sr-only">Message</span>
            <input
              type="text"
              value={prompt}
              onChange={(e) => setPrompt(e.target.value)}
              placeholder={
                activeToken
                  ? 'Ask the assistant to search activities, check spots, or register you…'
                  : 'Configure a session token above first…'
              }
              maxLength={2000}
              disabled={!activeToken || sending}
            />
          </label>
          <button
            type="submit"
            className="btn btn-primary"
            disabled={!activeToken || sending || prompt.trim().length === 0}
          >
            {sending ? 'Thinking…' : 'Send'}
          </button>
        </form>
      </section>
    </div>
  );
}
