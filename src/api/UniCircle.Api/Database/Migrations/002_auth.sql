-- Authentication columns from ADR-004 (Issue #47) and SRS §4.1.
-- password_hash is NULL until a password is set; such accounts cannot sign in.
-- security_stamp changes when credentials change, which ends existing cookie sessions.
-- The api_tokens table (per-user MCP bearer tokens) is added with Issue #70.

ALTER TABLE users
    ADD COLUMN password_hash       text,
    ADD COLUMN failed_login_count  integer NOT NULL DEFAULT 0 CHECK (failed_login_count >= 0),
    ADD COLUMN lockout_until       timestamptz,
    ADD COLUMN security_stamp      text NOT NULL DEFAULT gen_random_uuid()::text;

-- Sign-in matches e-mail addresses case-insensitively, so they must also be unique that way.
CREATE UNIQUE INDEX users_email_lower_key ON users (lower(email));
