import { useCallback, useEffect, useState, type FormEvent } from 'react';
import {
  createToken,
  listTokens,
  revokeToken,
  rotateToken,
  type ApiTokenInfo,
  type TokenScope,
} from '../api/tokens';
import { PageHeader, StatusAlert } from '../components/StatusAlert';
import { formatApiError, formatDateTime } from '../utils/format';

function getTokenStatus(token: ApiTokenInfo): { label: string; badgeClass: string; active: boolean } {
  if (token.revoked_at) {
    return { label: 'Revoked', badgeClass: 'badge-danger', active: false };
  }
  if (new Date(token.expires_at).getTime() <= Date.now()) {
    return { label: 'Expired', badgeClass: 'badge-neutral', active: false };
  }
  return { label: 'Active', badgeClass: 'badge-ok', active: true };
}

/**
 * Personal MCP Access Token management page (ADR-004, ADR-005, Issue #70).
 * Plaintext tokens are held strictly in component memory and cleared on dismiss/unmount;
 * they are never written to localStorage or sessionStorage.
 */
export function TokensPage() {
  const [tokens, setTokens] = useState<ApiTokenInfo[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<{ title?: string; message: string; details: string[] } | null>(
    null,
  );
  const [notice, setNotice] = useState<{ title?: string; message: string } | null>(null);

  // Create form state
  const [name, setName] = useState('');
  const [scope, setScope] = useState<TokenScope>('read_only');
  const [expiresInDays, setExpiresInDays] = useState(30);
  const [submitting, setSubmitting] = useState(false);

  // One-time plaintext token shown immediately after create or rotate (component state only).
  const [revealedToken, setRevealedToken] = useState<string | null>(null);
  const [revealedLabel, setRevealedLabel] = useState<string>('');
  const [copied, setCopied] = useState(false);

  const [busyId, setBusyId] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await listTokens();
      setTokens(res.items);
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  // Clear any revealed plaintext token on unmount.
  useEffect(() => {
    return () => {
      setRevealedToken(null);
    };
  }, []);

  async function handleCreate(e: FormEvent) {
    e.preventDefault();
    setSubmitting(true);
    setError(null);
    setNotice(null);
    setCopied(false);
    try {
      const created = await createToken({
        name: name.trim(),
        scope,
        expires_in_days: expiresInDays,
      });
      setRevealedToken(created.token);
      setRevealedLabel(created.token_info.name);
      setName('');
      setScope('read_only');
      setExpiresInDays(30);
      await load();
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setSubmitting(false);
    }
  }

  async function handleRotate(token: ApiTokenInfo) {
    setBusyId(token.id);
    setError(null);
    setNotice(null);
    setCopied(false);
    try {
      const rotated = await rotateToken(token.id);
      setRevealedToken(rotated.token);
      setRevealedLabel(`${rotated.token_info.name} (rotated)`);
      setNotice({
        title: 'Token rotated',
        message: 'The previous token has been revoked and replaced with a new one.',
      });
      await load();
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setBusyId(null);
    }
  }

  async function handleRevoke(token: ApiTokenInfo) {
    setBusyId(token.id);
    setError(null);
    setNotice(null);
    try {
      await revokeToken(token.id);
      setNotice({
        title: 'Token revoked',
        message: `Access token "${token.name}" can no longer be used.`,
      });
      await load();
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setBusyId(null);
    }
  }

  async function handleCopy() {
    if (!revealedToken) return;
    try {
      await navigator.clipboard.writeText(revealedToken);
      setCopied(true);
    } catch {
      setError({
        title: 'Copy failed',
        message: 'Clipboard access was blocked. Copy the token manually from the box above.',
        details: [],
      });
    }
  }

  function dismissRevealed() {
    setRevealedToken(null);
    setRevealedLabel('');
    setCopied(false);
  }

  return (
    <div className="stack-lg">
      <PageHeader
        title="MCP Access Tokens"
        subtitle="Create, rotate, and revoke personal bearer tokens for Claude Code, Codex, or AI agent clients."
      />

      {revealedToken && (
        <div className="alert alert-success" role="status">
          <strong>Copy your new token now ({revealedLabel})</strong>
          <p>
            This plaintext token is shown only once and is never stored on the server or in browser
            storage. Store it in your MCP client environment configuration.
          </p>
          <div className="token-secret-row">
            <code className="token-secret-value">{revealedToken}</code>
            <div className="button-row">
              <button type="button" className="btn btn-primary btn-sm" onClick={handleCopy}>
                {copied ? 'Copied!' : 'Copy token'}
              </button>
              <button type="button" className="btn btn-secondary btn-sm" onClick={dismissRevealed}>
                Dismiss
              </button>
            </div>
          </div>
        </div>
      )}

      {notice && <StatusAlert kind="success" title={notice.title} message={notice.message} />}
      {error && (
        <StatusAlert
          kind="error"
          title={error.title}
          message={error.message}
          details={error.details}
        />
      )}

      <form className="card stack" onSubmit={handleCreate}>
        <h2>Create New Token</h2>
        <div className="grid-2">
          <label className="field">
            <span>Token name</span>
            <input
              type="text"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="e.g. Claude Code — laptop"
              minLength={1}
              maxLength={80}
              required
            />
          </label>

          <label className="field">
            <span>Scope</span>
            <select value={scope} onChange={(e) => setScope(e.target.value as TokenScope)}>
              <option value="read_only">read_only — Search activities &amp; view registrations</option>
              <option value="read_write">
                read_write — Also register &amp; cancel registrations
              </option>
            </select>
          </label>

          <label className="field">
            <span>Expires in (days, 1–30)</span>
            <input
              type="number"
              min={1}
              max={30}
              value={expiresInDays}
              onChange={(e) => setExpiresInDays(Number(e.target.value))}
              required
            />
          </label>
        </div>

        <div className="button-row">
          <button
            type="submit"
            className="btn btn-primary"
            disabled={submitting || name.trim().length === 0}
          >
            {submitting ? 'Creating…' : 'Create Token'}
          </button>
        </div>
      </form>

      <section className="stack">
        <h2>Your Tokens</h2>
        {loading ? (
          <p className="muted">Loading tokens…</p>
        ) : tokens.length === 0 ? (
          <div className="card empty-state">
            <p className="muted">You have not created any MCP access tokens yet.</p>
          </div>
        ) : (
          <ul className="card item-list">
            {tokens.map((token) => {
              const status = getTokenStatus(token);
              const isBusy = busyId === token.id;
              return (
                <li key={token.id} className="item-row">
                  <div className="stack-xs">
                    <div className="card-meta">
                      <span className="item-title">{token.name}</span>
                      <code>{token.token_prefix}…</code>
                      <span
                        className={`badge ${token.scope === 'read_write' ? 'badge-role-organizer' : 'badge-neutral'}`}
                      >
                        {token.scope}
                      </span>
                      <span className={`badge ${status.badgeClass}`}>{status.label}</span>
                    </div>
                    <div className="muted small">
                      Created {formatDateTime(token.created_at)} · Expires{' '}
                      {formatDateTime(token.expires_at)}
                    </div>
                    <div className="muted small">
                      {token.last_used_at
                        ? `Last used ${formatDateTime(token.last_used_at)}`
                        : 'Never used'}
                      {token.revoked_at ? ` · Revoked ${formatDateTime(token.revoked_at)}` : ''}
                    </div>
                  </div>

                  {status.active && (
                    <div className="button-row">
                      <button
                        type="button"
                        className="btn btn-secondary btn-sm"
                        disabled={isBusy}
                        onClick={() => handleRotate(token)}
                      >
                        {isBusy ? 'Working…' : 'Rotate'}
                      </button>
                      <button
                        type="button"
                        className="btn btn-danger btn-sm"
                        disabled={isBusy}
                        onClick={() => handleRevoke(token)}
                      >
                        {isBusy ? 'Working…' : 'Revoke'}
                      </button>
                    </div>
                  )}
                </li>
              );
            })}
          </ul>
        )}
      </section>
    </div>
  );
}
