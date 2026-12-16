-- Allow confirmed roster exports when S3 HeadObject returns no VersionId
-- (versioned buckets still populate s3_version_id, Issue #51).
ALTER TABLE attachments DROP CONSTRAINT attachments_confirmed_fields_check;
ALTER TABLE attachments ADD CONSTRAINT attachments_confirmed_fields_check CHECK (
    status = 'pending'
    OR (confirmed_at IS NOT NULL AND (s3_version_id IS NOT NULL OR kind = 'roster'))
);
