-- UniCircle initial schema (vertical slice, Issue #23).
-- Follows docs/02-srs/SRS.md §4.1. Attachments are added with the S3 work.

CREATE TABLE users (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    email       text NOT NULL UNIQUE,
    role        text NOT NULL CHECK (role IN ('student', 'organizer', 'admin')),
    created_at  timestamptz NOT NULL DEFAULT now(),
    updated_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE student_families (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organizer_id  uuid NOT NULL REFERENCES users (id),
    name          text NOT NULL UNIQUE,
    category      text NOT NULL CHECK (category IN
                    ('sports', 'job_fair', 'hackathon', 'technical_club', 'cultural_club')),
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE activities (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    student_family_id  uuid NOT NULL REFERENCES student_families (id),
    organizer_id       uuid NOT NULL REFERENCES users (id),
    title              text NOT NULL,
    starts_at          timestamptz NOT NULL,
    ends_at            timestamptz NOT NULL,
    venue              text NOT NULL,
    seat_capacity      integer NOT NULL CHECK (seat_capacity > 0),
    status             text NOT NULL DEFAULT 'published'
                         CHECK (status IN ('draft', 'published', 'archived')),
    created_at         timestamptz NOT NULL DEFAULT now(),
    updated_at         timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT activities_time_order CHECK (ends_at > starts_at)
);

CREATE INDEX activities_family_starts_idx ON activities (student_family_id, starts_at);
CREATE INDEX activities_status_starts_idx ON activities (status, starts_at);

CREATE TABLE registrations (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    activity_id    uuid NOT NULL REFERENCES activities (id),
    student_id     uuid NOT NULL REFERENCES users (id),
    status         text NOT NULL CHECK (status IN ('registered', 'cancelled')),
    registered_at  timestamptz NOT NULL DEFAULT now(),
    cancelled_at   timestamptz,
    CONSTRAINT registrations_activity_student_key UNIQUE (activity_id, student_id)
);
