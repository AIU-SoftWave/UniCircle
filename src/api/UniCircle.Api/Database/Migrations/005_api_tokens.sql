-- Per-user scoped MCP access tokens (ADR-004, ADR-005, Issue #70).
-- Only the SHA-256 hex digest of the plaintext uc_pat_ token is stored;
-- the non-secret token_prefix (first 12 chars) is kept for display in the UI.

CREATE TABLE api_tokens (
    id           uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id      uuid        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name         text        NOT NULL,
    token_prefix text        NOT NULL,
    token_hash   text        NOT NULL UNIQUE,
    scope        text        NOT NULL CHECK (scope IN ('read_only', 'read_write')),
    created_at   timestamptz NOT NULL DEFAULT now(),
    expires_at   timestamptz NOT NULL,
    last_used_at timestamptz,
    revoked_at   timestamptz
);

CREATE INDEX api_tokens_user_created_idx ON api_tokens (user_id, created_at DESC);
