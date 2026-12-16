-- Attachment metadata for private S3 objects (Issue #50, SRS §4.1/§4.2/§5).
-- The bytes live in S3; this table records ownership, the stable/unique object
-- key, the S3 VersionId of a confirmed upload, and the pending/confirmed state.

CREATE TABLE attachments (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    uploaded_by      uuid NOT NULL REFERENCES users (id),
    activity_id      uuid REFERENCES activities (id),
    registration_id  uuid REFERENCES registrations (id),
    kind             text NOT NULL CHECK (kind IN ('poster', 'rulebook', 'cv', 'roster')),
    s3_key           text NOT NULL,
    s3_version_id    text,
    content_type     text NOT NULL,
    size_bytes       bigint NOT NULL CHECK (size_bytes > 0),
    status           text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed')),
    original_filename text,
    created_at       timestamptz NOT NULL DEFAULT now(),
    confirmed_at     timestamptz,
    CONSTRAINT attachments_owner_ref_check CHECK (
        (kind IN ('poster', 'rulebook', 'roster') AND activity_id IS NOT NULL)
        OR (kind = 'cv' AND activity_id IS NULL)
    ),
    CONSTRAINT attachments_confirmed_fields_check CHECK (
        status = 'pending'
        OR (s3_version_id IS NOT NULL AND confirmed_at IS NOT NULL)
    )
);

-- Latest confirmed poster/rulebook rows for an activity, and the latest CV per user.
CREATE INDEX attachments_activity_state_idx
    ON attachments (activity_id, kind, status, confirmed_at DESC);
CREATE INDEX attachments_uploader_state_idx
    ON attachments (uploaded_by, kind, status, confirmed_at DESC);
