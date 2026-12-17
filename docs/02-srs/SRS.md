# Software Requirements Specification (SRS) — UniCircle (Student Activity Hub)

- **Course:** AIU CSE363 Cloud Computing
- **Version:** `0.1-draft`
- **Owner:** Area 6 (`@Sondous-Adel`) & Area 1 (`@AbooSalh`)
- **Date:** `2026-12-12`
- **Linked Issue:** `#18`
- **Upstream References:** `docs/00-proposal/PROPOSAL.md`, `docs/01-brd/BRD.md`, `docs/04-adr/`

---

## 1. System Overview
UniCircle (Student Activity Hub) is a centralized, HTTPS-accessible
cloud web application hosted on AWS Academy Learner Lab. It provides
a platform for university students to discover activities, register
or cancel participation, and access authorized documents. Family
Organizers and Admins can create and manage activities, control seat
capacity, upload versioned posters and rulebooks, and export attendee
rosters.

The system consists of the following logical components:

- **Web UI:** Provides interfaces for Students and Family Organizers
  to interact with the platform over HTTPS.

- **Backend API:** Handles user requests, validates input and
  permissions, enforces registration and capacity rules, manages
  activity data, and provides secure file access.

- **Relational Database:** Stores structured application data,
  including users, student families, activities, registrations,
  and attachment metadata. Database data is persisted on an
  EBS-backed storage volume.

- **Object Storage:** Amazon S3 stores binary files such as activity
  posters, versioned rulebooks, synthetic CVs, and attendee CSV
  exports. The bucket remains private, and authorized file access
  uses short-lived presigned URLs.

- **Reverse Proxy:** Acts as the public HTTPS entry point and routes
  incoming web and API requests to the application.

- **Optional MCP Server:** Reserved for the M4 bonus milestone.
  It communicates with the Backend API through HTTP endpoints and
  does not access the database directly.

The application is planned as a containerized multi-tier deployment
using Docker Compose. The official CSE363 core design runs the
application and database containers together on one EC2 instance in
the public subnet; the database container port is never published to
the host (it is reachable only over the Compose network), and no
security-group rule allows public or Internet ingress to the database
port. The team's approved deployment plan
(`docs/00-proposal/PROPOSAL.md` §4.1) uses the optional two-EC2
extension as the primary demonstration topology: the reverse proxy and
application run on the public App EC2, and the database runs on a
private DB EC2 whose `sg-db` accepts the database port only from
`sg-app`. The single-EC2 core remains the documented fallback. In both
variants the private subnet has no route to the Internet Gateway, no
NAT Gateway is used, and the private subnet is created and documented
as the placement for internal-tier resources. The architecture figure
below shows the approved two-EC2 primary topology.

All application accounts, activities, uploaded files, and test
records use synthetic data only. No real student personal
information is permitted.

![UniCircle System Architecture](../05-diagrams/architecture-initial.png)

------

## 2. Functional Requirements (`FR-01`..`FR-11`)

| Req ID | Title | Description | Actor(s) | Priority | Linked Workflow |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **FR-01** | Activity Posting | The system shall allow an authorized Organizer to create and publish a new activity by providing its required details. | Organizer | Must | Workflow 1 |
| **FR-02** | Activity Capacity Management | The system shall allow an Organizer to define and manage the maximum number of students who can register for an activity. | Organizer | Must | Workflow 1 |
| **FR-03** | Versioned Poster and Rulebook Upload | The system shall allow an Organizer to upload activity posters and rulebooks and maintain separate versions when these files are updated. | Organizer | Must | Workflow 1 |
| **FR-04** | Student Activity Discovery | The system shall allow authenticated Students to browse published activities, view their details, and filter them by student family or schedule. | Student | Must | Workflow 2 |
| **FR-05** | Health Endpoints | The system shall expose a lightweight `/health` liveness endpoint that reports whether the API process is running without calling the database, and a `/health/ready` readiness endpoint that additionally verifies database connectivity. | System / Proxy | Must | Operations |
| **FR-06** | Student Registration | The system shall allow a Student to register for an activity only when available capacity remains, atomically enforce the seat limit, and prevent duplicate registrations. | Student | Must | Workflow 2 |
| **FR-07** | Registration Cancellation | The system shall allow a Student to cancel an existing registration for an activity. | Student | Must | Workflow 2 |
| **FR-08** | Synthetic CV Upload | The system shall allow a Student to upload a synthetic CV file, associate it with the Student's account, and optionally link it to an existing registration. | Student | Must | Workflow 2 |
| **FR-09** | Short-Lived S3 Presigned URLs | The system shall provide authorized users with short-lived Amazon S3 presigned URLs for secure file uploads and downloads. Expired or unauthorized access shall be rejected. | Student / Organizer / System | Must | Workflow 1 / 2 |
| **FR-10** | Attendee Roster Export | The system shall allow an authorized Organizer / Admin to generate an attendee roster as a CSV file, store it in private Amazon S3, and obtain a short-lived presigned download URL. | Organizer / Admin | Must | Workflow 1 |
| **FR-11** | Activity Update and Archiving | The system shall allow an authorized Organizer / Admin to update or archive activities belonging to student families they manage. | Organizer / Admin | Must | Workflow 1 |

---

## 3. Non-Functional Requirements (Mapped to CSE363 `R1`–`R8`)

| NFR ID | CSE363 Req | Category | Specification & Target |
| :--- | :---: | :--- | :--- |
| **NFR-01** | `R1` | EC2 Compute & Application Delivery | The application shall run on a Linux EC2 instance (`us-east-1`/`us-west-2`) with a reachable HTTPS endpoint during the demonstration window. The AMI, instance type, Region/AZ, selection rationale and bootstrap steps shall be documented. Security groups shall allow only the necessary inbound ports (80/443 publicly; 22 only from the authorized operator range) and restrict egress to required destinations; administrative access shall be restricted to authorized sources. |
| **NFR-02** | `R2` | VPC & Network Isolation | The system shall be deployed inside a custom VPC with a public subnet and a private subnet that has no route to the Internet Gateway (no NAT Gateway). CIDR ranges, route tables, the Internet Gateway and the traffic path shall be documented. The database shall not be publicly accessible: no security-group rule shall allow public or Internet ingress to the database port. In the two-EC2 variant, `sg-db` shall accept the database port only from `sg-app`; in the single-EC2 core the container port shall not be published. At least one allowed and two blocked network paths shall be verified. |
| **NFR-03** | `R3` | IAM & Access Control | The EC2 workload shall use the pre-provisioned `LabInstanceProfile` with IMDSv2 and without static AWS access keys. An IAM permission matrix shall be documented, and one allowed action and, where access testing is permitted, one denied action shall be demonstrated. If role/policy testing is restricted, the available `LabRole` policy and an equivalent denied-action test or instructor-approved alternative shall be documented. No credentials or secrets shall be committed. |
| **NFR-04** | `R4` | EBS Persistence & Recovery | Relational database files shall persist on a dedicated encrypted EBS volume attached in the same Availability Zone, formatted and mounted at `/mnt/db-data`, and bind-mounted into the database container, surviving container recreation and EC2 stop/start. The difference between container storage, Docker volumes and EBS shall be documented. An EBS snapshot shall be restored to a new volume and verified when permitted; if restore is restricted, the blocker and an instructor-approved recovery validation plan shall be documented. |
| **NFR-05** | `R5` | S3 Object Storage & Protected Sharing | Binary assets shall be stored in a private, versioned, server-side-encrypted S3 bucket with Block Public Access enabled and a bucket policy denying non-TLS requests. Upload, retrieval and at least one prior version of a changed object shall be demonstrated. Application access shall use `LabInstanceProfile` credentials and short-lived presigned URLs, without static AWS keys. |
| **NFR-06** | `R6` | Docker Multi-Container Solution | The application shall be built from student-authored Dockerfile(s) with a `.dockerignore`, and `compose.yaml` shall run at least two cooperating services over Compose networking with `.env.example`, persistent storage, a restart policy and health checks. The team shall demonstrate image build, container start, logs, troubleshooting, restart/recreation and a clean deployment from the documented repository. Two image/runtime improvements shall be implemented with one measured comparison. |
| **NFR-07** | `R7` | AWS CLI & Repeatable Operations | AWS CLI v2 automation shall demonstrate at least three operations across at least two AWS services, including at least one reusable, commented script with documented inputs, expected results, safe error handling and no embedded credentials, with verification evidence. The team shall explain one advantage and one limitation of the CLI compared with the AWS Management Console. |
| **NFR-08** | `R8` | Operations, Reliability & Cost Awareness | The application shall expose `/health`, provide accessible logs, EC2 status and Docker health evidence, and demonstrate diagnosis and recovery from a simulated failure, restoring the stack and verifying health within 5 minutes after a lab stop/start or simulated container failure. The project shall provide an estimated-cost table with assumptions and pricing region, avoid NAT Gateway and unassociated Elastic IP charges, and provide a verified teardown procedure leaving zero orphaned paid resources; estimated project spend shall remain within the $10 budget. |

**Cross-cutting measurable targets (proposed):** API p95 response time
`<= 500 ms` for the demonstration workload; a single remaining seat with
`N` concurrent registration requests yields exactly one `201` and
`N-1` `409` responses; maximum upload sizes are 5 MB for posters and
10 MB for rulebooks/CVs; presigned upload URLs expire after 5 minutes
and download URLs after 15 minutes. Final values remain configurable
and require team confirmation.

> Requirement numbering and titles follow the official CSE363 project
> specification (Section 5, `R1`–`R8`; Section 8, `T1`–`T8`). HTTPS via
> the Caddy reverse proxy is part of the approved deployment plan
> (`PROPOSAL.md` §4.1, `ADR-000`) and is required for the M4 MCP bonus;
> the `/health` and presigned-URL contracts assume HTTPS origins.

---

## 4. Data & Storage Model (EBS vs. S3)

### 4.1 Structured Entities (Persisted on EBS-Backed Database)

The following is the proposed logical relational schema. Structured
records and attachment metadata are persisted in the EBS-backed
database, while binary file contents are stored in private Amazon S3.

| Entity | Key Attributes | Relationships |
| :--- | :--- | :--- |
| **users** | `id (PK)`, `email (UNIQUE, synthetic)`, `role`, `created_at`, `updated_at` | A user can organize activities, register as a student, and upload attachments according to their role. Credential columns per `ADR-004`: `password_hash`, `failed_login_count`, `lockout_until`, `security_stamp`. |
| **student_families** | `id (PK)`, `organizer_id (FK → users.id)`, `name`, `category`, `created_at`, `updated_at` | One lead organizer manages multiple student families; one student family has multiple activities. A `family_managers` join table is a future extension if co-organizers are needed. |
| **activities** | `id (PK)`, `student_family_id (FK → student_families.id)`, `organizer_id (FK → users.id)`, `title`, `starts_at`, `ends_at`, `venue`, `seat_capacity`, `status`, `created_at`, `updated_at` | Each activity belongs to one student family and one organizer. An activity can have multiple registrations and attachments. |
| **registrations** | `id (PK)`, `activity_id (FK → activities.id)`, `student_id (FK → users.id)`, `status`, `registered_at`, `cancelled_at` | Each registration belongs to one student and one activity. A unique constraint on `(activity_id, student_id)` prevents duplicate registration records. |
| **api_tokens** | `id (PK)`, `user_id (FK → users.id)`, `name`, `scope`, `token_hash (UNIQUE)`, `created_at`, `expires_at`, `last_used_at`, `revoked_at` | Per-user personal bearer tokens for the M4 MCP server (`ADR-004`, `ADR-005`). Only the SHA-256 hash is stored; `scope` is `read_only` or `read_write`; a user can hold several tokens and revoke each one separately. |
| **attachments** | `id (PK)`, `uploaded_by (FK → users.id)`, `activity_id (FK, nullable)`, `registration_id (FK, nullable)`, `file_type`, `s3_object_key`, `s3_version_id`, `upload_status`, `original_filename`, `content_type`, `size_bytes`, `created_at`, `confirmed_at` | Each attachment records its uploader and may be associated with an activity or registration (a CV may optionally link to a registration). The binary file is stored in S3. |

**Allowed values and constraints (proposed):**

- `users.role`: `student` | `organizer` | `admin`. Admin scope is global;
  an organizer manages only student families where they are the lead
  organizer (`student_families.organizer_id`).
- `student_families.category`: `sports` | `job_fair` | `hackathon` |
  `technical_club` | `cultural_club`.
- `activities.status`: `draft` | `published` | `archived`; only
  `published` activities are discoverable, and `archived` is terminal.
  Constraints: `seat_capacity > 0` and `ends_at > starts_at`.
- **Capacity reduction:** reducing `seat_capacity` below the confirmed
  `registered_count` shall be rejected (`409`) or require an explicit
  overbook approval workflow.
- `registrations.status`: `registered` | `cancelled`.
- `attachments.file_type`: `poster` | `rulebook` | `cv` | `roster`;
  `attachments.upload_status`: `pending` | `confirmed`.
- **Current attachment version:** the current poster/rulebook version is
  the latest `confirmed` attachment row for the stable
  `s3_object_key`; `confirmed_at` supports deterministic ordering.
- **Pending cleanup:** attachments left `pending` for more than 24 hours
  may be removed by a scheduled cleanup job; noncurrent S3 versions
  follow a lifecycle policy (proposed: expire after 30 days).
- **Re-registration after cancellation:** the unique constraint on
  `(activity_id, student_id)` keeps one row per student and activity.
  Registering again after cancelling reactivates the existing row
  (`status` back to `registered`, `registered_at` updated,
  `cancelled_at` cleared) inside the same capacity-checked transaction.
  The first registration returns `201`; reactivation returns `200` with
  the existing `registration_id`.

### 4.2 Object Storage Layout (Amazon S3)

The proposed object storage configuration uses a single private
Amazon S3 bucket for binary files.

- **Bucket Naming Convention:** Use a deployment-specific name
  following the proposed pattern
  `unicircle-<environment>-<random-suffix>-<region>`.
  No account ID, personal information or real student information
  shall appear in the bucket name or object keys.

- **Key Prefix Structure:**
  - `activities/<activity-id>/posters/poster` (versioned, stable key)
  - `activities/<activity-id>/rulebooks/rulebook.pdf` (versioned, stable key)
  - `users/<user-id>/cvs/<uuid>.pdf`
  - `activities/<activity-id>/rosters/<uuid>.csv`

- **Versioning Behavior:** S3 Versioning creates a new version only
  when the same object key is overwritten. Posters and rulebooks
  therefore use one stable key per activity, so each re-upload creates
  a new `VersionId` (`v1 → v2`) instead of a separate object. The
  poster key has no file extension; its PNG/JPEG type is stored in
  the object's `Content-Type`. Each upload is recorded as a new
  `attachments` row with its `s3_version_id`. CVs and roster exports
  are not versioned documents and use a unique `<uuid>` per file.

- **Stored Objects:** Activity posters, versioned rulebooks,
  synthetic CV files, and generated attendee roster CSV exports.

- **Security:** S3 Block Public Access shall be enabled.
  Bucket versioning and default server-side encryption shall
  be enabled, and a bucket policy shall deny non-TLS requests
  (`aws:SecureTransport = false`). The application shall access
  S3 using the EC2 `LabInstanceProfile`, without static AWS keys.

- **Access Control:** The backend shall verify user permissions
  before issuing short-lived HTTPS presigned URLs for uploads
  or downloads. The S3 bucket shall not be publicly accessible.

- **CORS:** Because browsers upload directly to S3, the bucket shall
  have a CORS rule that allows only the application origin
  (`https://${APP_DOMAIN}`), the `POST` and `GET` methods, and the
  headers required by presigned POST uploads. No wildcard (`*`)
  origin shall be used. `${APP_DOMAIN}` shall be a stable DNS name,
  or the CORS `AllowedOrigins` value shall be refreshed as part of
  the 4-hour lab IP-refresh runbook before browser uploads are tested.

- **Validation Rules:** The proposed file-type allowlist is
  PNG/JPEG for posters, PDF for rulebooks and CVs, and CSV
  for generated attendee exports. Because the file bytes go
  directly from the browser to S3, validation happens in two steps:
  1. **Before upload:** the backend rejects a disallowed declared
     type (`415`) or size (`413`) and issues an S3 **presigned POST**
     whose policy enforces the exact `Content-Type` and a
     `content-length-range` up to the maximum size, so S3 itself
     refuses a different or larger file.
  2. **After upload:** the client calls the confirm endpoint; the
     backend runs `HeadObject` to check the stored size and type,
     records `s3_version_id` and `confirmed_at`, and marks the
     attachment `confirmed`. Declared `Content-Type` is not proof of
     file content; magic-byte validation is a proposed hardening step.
     Attachments that are never confirmed stay `pending`, are not
     returned to users, and are eligible for the cleanup policy above.

  The proposed maximum file sizes are 5 MB for posters and 10 MB for
  rulebooks/CVs; presigned upload URLs expire after 5 minutes and
  download URLs after 15 minutes. Final values remain configurable
  and require team confirmation.

---

## 5. Interface & API Contracts

The following table defines the proposed stack-agnostic REST API
contracts for the UniCircle core workflows.

All API endpoints require an authenticated synthetic user except
`POST /api/auth/login`, `GET /health`, and `GET /health/ready`. The
backend shall validate user roles and resource ownership before
allowing protected operations.

The health endpoints sit outside `/api/`. The application container
healthcheck uses `/health` (liveness) and is not wired to `/health/ready`,
so a database restart cannot trigger an application restart loop.
`/health/ready` is used for readiness checks; the reverse proxy shall
route `/health` publicly for reachability checks and shall not expose
`/health/ready` to the internet.

| Method | Path | Auth Required | Purpose | Success / Error Codes |
| :--- | :--- | :---: | :--- | :--- |
| `GET` | `/health` | No | Liveness: report that the API process is running (no database call). | `200` |
| `GET` | `/health/ready` | No (internal only) | Readiness: report whether the API can reach the database. | `200`, `503` |
| `POST` | `/api/auth/login` | No | Authenticate a synthetic user with email and password and issue the browser session cookie (`ADR-004`). Rate-limited; temporary lockout after repeated failures. | `200`, `401`, `429` |
| `POST` | `/api/auth/logout` | Yes | End the current cookie session, or revoke the presenting bearer token. | `204`, `401` |
| `POST` | `/api/auth/tokens` | Yes - cookie session only | Create a personal bearer token for the MCP server; the plaintext value is returned only once. | `201`, `400`, `401`, `403` |
| `GET` | `/api/auth/tokens` | Yes - cookie session only | List the caller's tokens (metadata only, never token values). | `200`, `401`, `403` |
| `DELETE` | `/api/auth/tokens/{tokenId}` | Yes - cookie session only | Revoke one of the caller's tokens. | `204`, `401`, `403`, `404` |
| `GET` | `/api/auth/csrf` | Yes - cookie session | Return a fresh CSRF token for the `X-CSRF-TOKEN` header (the login response also returns one). | `200`, `401` |
| `GET` | `/api/users/me` | Yes | Return the authenticated user's profile and role. | `200`, `401` |
| `GET` | `/api/student-families` | Yes | List student families for discovery and filtering. | `200`, `401` |
| `POST` | `/api/activities` | Yes - Organizer/Admin | Create and publish an activity with its family, title, schedule, venue, and seat capacity. | `201`, `400`, `401`, `403` |
| `GET` | `/api/activities?family_id=&from=&to=&limit=&offset=` | Yes | Browse published activities, optionally filtered by student family (`family_id`) and a start-date range (`from`, `to`, ISO 8601), with optional pagination. | `200`, `400`, `401`, `403` |
| `GET` | `/api/activities/{activityId}` | Yes | Retrieve activity details and current registration capacity. | `200`, `401`, `403`, `404` |
| `PATCH` | `/api/activities/{activityId}` | Yes - Organizer/Admin | Update or archive an activity owned by the organizer. | `200`, `400`, `401`, `403`, `404` |
| `POST` | `/api/activities/{activityId}/registrations` | Yes - Student | Register the authenticated student while atomically checking capacity and preventing duplicates; reactivation after cancellation returns `200`. | `200`, `201`, `400`, `401`, `403`, `404`, `409` |
| `GET` | `/api/users/me/registrations` | Yes - Student | List the authenticated student's registrations (with `registration_id`, activity and status). | `200`, `401` |
| `DELETE` | `/api/registrations/{registrationId}` | Yes - Student | Cancel an existing registration owned by the authenticated student. | `204`, `401`, `403`, `404` |
| `POST` | `/api/activities/{activityId}/attachments/upload-url` | Yes - Organizer/Admin | Request a short-lived S3 presigned POST for a poster or versioned rulebook. | `201`, `400`, `401`, `403`, `404`, `413`, `415` |
| `POST` | `/api/activities/{activityId}/attachments/{attachmentId}/confirm` | Yes - Organizer/Admin | Confirm a completed upload: verify size/type with `HeadObject` and record `s3_version_id` and `confirmed_at`. | `200`, `401`, `403`, `404`, `409`, `413`, `415` |
| `GET` | `/api/activities/{activityId}/attachments` | Yes | List confirmed attachments (current poster and rulebook versions) for an activity. | `200`, `401`, `403`, `404` |
| `POST` | `/api/users/me/cv/upload-url` | Yes - Student | Request a short-lived S3 upload URL for a synthetic CV; the request may include an optional `registration_id`. | `201`, `400`, `401`, `403`, `413`, `415` |
| `POST` | `/api/users/me/cv/{attachmentId}/confirm` | Yes - Student | Confirm a completed CV upload for the returned `attachment_id`. | `200`, `401`, `404`, `409`, `413`, `415` |
| `GET` | `/api/users/me/cv/download-url` | Yes - Student | Request a short-lived download URL for the student's own CV. | `200`, `401`, `404` |
| `GET` | `/api/activities/{activityId}/attachments/{attachmentId}/download-url` | Yes | Request an authorized short-lived download URL for an activity poster or rulebook. | `200`, `401`, `403`, `404` |
| `POST` | `/api/activities/{activityId}/roster-exports` | Yes - Organizer/Admin | Generate an attendee CSV in private S3 and return a short-lived download URL. | `201`, `401`, `403`, `404` |

List endpoints are paginated with proposed defaults of `limit=20` and
`offset=0`; the exact maximum page size remains configurable. All
protected endpoints shall accept both mechanisms from `ADR-004`: the
browser session cookie for the Web UI and per-user bearer tokens
(`Authorization: Bearer <token>`) for the M4 MCP server.

### 5.1 Example Request and Response Contracts

**Create Activity**

`POST /api/activities`

Request:
```json
{
  "student_family_id": "family-001",
  "title": "Synthetic Hackathon Event",
  "starts_at": "2026-12-20T09:00:00Z",
  "ends_at": "2026-12-20T17:00:00Z",
  "venue": "Campus Hall A",
  "seat_capacity": 100
}
```

Successful response (`201`):
```json
{
  "id": "activity-001",
  "student_family_id": "family-001",
  "title": "Synthetic Hackathon Event",
  "starts_at": "2026-12-20T09:00:00Z",
  "ends_at": "2026-12-20T17:00:00Z",
  "venue": "Campus Hall A",
  "seat_capacity": 100,
  "registered_count": 0,
  "status": "published"
}
```

**Student Registration**

`POST /api/activities/{activityId}/registrations`

Request:
```json
{}
```

Successful response (`201`):
```json
{
  "registration_id": "registration-001",
  "activity_id": "activity-001",
  "status": "registered"
}
```

A first registration returns `201`. Re-registration after cancellation
reactivates the existing row and returns `200` with the same
`registration_id`. A full activity or an active duplicate returns
`409 Conflict` with `ACTIVITY_FULL` or `DUPLICATE_REGISTRATION`.

**Request S3 Upload URL**

`POST /api/activities/{activityId}/attachments/upload-url`

Request:
```json
{
  "kind": "rulebook",
  "file_name": "rulebook-v2.pdf",
  "content_type": "application/pdf",
  "size_bytes": 204800
}
```

Successful response (`201`):
```json
{
  "attachment_id": "attachment-001",
  "object_key": "activities/activity-001/rulebooks/rulebook.pdf",
  "upload_url": "<short-lived-presigned-post-url>",
  "fields": { "<policy-and-signature-form-fields>": "..." },
  "expires_at": "<expiry-timestamp>"
}
```

The client uploads the file directly to S3 as a form `POST` to
`upload_url` with the returned `fields`. S3 rejects the upload if the
type or size does not match the signed policy. The client then calls
`POST /api/activities/{activityId}/attachments/{attachmentId}/confirm`;
the backend verifies the object with `HeadObject`, stores its
`s3_version_id` and `confirmed_at`, and marks the attachment
`confirmed`. The backend remains responsible for authorization and
attachment metadata.

CV upload follows the same presigned-POST + confirm flow. Its
`upload-url` request may include an optional `registration_id`, and
its confirm request uses the returned `attachment_id` in the path so
multiple pending CV uploads cannot be confused.

### 5.2 Authentication and Authorization

All `/api/...` endpoints require an authenticated synthetic user. The
permission matrix is:

| Role | Scope |
| :--- | :--- |
| Student | Browse published activities; manage own registrations; upload/download own CV. |
| Organizer | Manage activities in student families where they are the lead organizer (`student_families.organizer_id`); export rosters for those activities. |
| Admin | Manage all student families and activities; export any roster. |

The backend shall enforce role-based access control and resource
ownership on every protected operation.

The authentication and authorization mechanism is defined in
[`ADR-004`](../04-adr/ADR-004-auth.md) (`Accepted`; cookie session,
RBAC and ownership implemented in `#47`, bearer tokens in `#70`):

- **Passwords:** salted PBKDF2-HMAC-SHA512 hashes via ASP.NET Core
  Identity `PasswordHasher` (210,000 iterations); plaintext passwords
  are never stored or logged.
- **Browser session (Web UI):** `POST /api/auth/login` issues an
  `HttpOnly`, `Secure`, `SameSite=Strict` cookie (8-hour sliding
  expiry, re-validated against the database every 5 minutes so role
  changes and lockouts take effect). Mutating cookie requests carry an
  antiforgery header. Tokens are never stored in `localStorage`.
- **Per-user bearer tokens (M4 MCP):** opaque random tokens sent as
  `Authorization: Bearer <token>`. They are created, listed and revoked
  through `/api/auth/tokens` with a cookie session only, so a token
  cannot create new tokens. Only the SHA-256 hash is stored, expiry is
  at most 30 days, and each token can be revoked on its own. Each
  `api_tokens` row carries a `scope` (`read_only` | `read_write`,
  `ADR-005`) so `read_only` tokens are rejected with
  `403 INSUFFICIENT_TOKEN_SCOPE` on mutating endpoints. A token acts
  with its owner's current role within its scope, so the MCP server
  never needs a shared admin key.
- **Authorization:** role policies (Student, Organizer/Admin) plus
  resource-based ownership checks on `student_families.organizer_id`,
  `registrations.student_id` and `attachments.uploaded_by` on every
  protected operation; Admin bypasses ownership checks. Missing,
  expired or revoked credentials return `401`; a valid user acting
  outside their role or ownership receives `403`.
- **Login protection:** rate limiting on `POST /api/auth/login` and a
  15-minute lockout after 5 consecutive failures.

### 5.3 Standard Error Response

API errors shall use a consistent JSON structure:

```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "The supplied request is invalid."
  }
}
```

The API shall use appropriate HTTP status codes, including:

- `400` — Invalid request or validation failure.
- `401` — Authentication required or invalid.
- `403` — Authenticated user is not authorized.
- `404` — Requested resource does not exist.
- `409` — Registration conflict or activity capacity reached. The
  `error.code` shall distinguish `ACTIVITY_FULL` from
  `DUPLICATE_REGISTRATION` so clients can react correctly.
- `413` — Uploaded file exceeds the permitted size.
- `415` — Unsupported file type.
- `429` — Too many requests (login rate limit, `ADR-004`).
- `500` — Internal server error.
- `503` — Service unavailable.

---

## 6. Optional Bonus: MCP Tool Contracts (`ADR-005`)

> **Status:** Approved in [`ADR-005`](../04-adr/ADR-005-remote-mcp-server.md) (`Accepted`, 2026-12-17); implementation and verification tracked under M4 Bonus.

Mandatory architectural constraints for all M4 MCP tools:
1. **Per-User Scoped Bearer Token Auth:** Every `/mcp` request carries a per-user Bearer token (`uc_pat_<random>`, `ADR-004`) forwarded to the Backend HTTP API; missing/invalid/expired/revoked tokens return `401`. Tokens carry an explicit `scope` (`read_only` | `read_write`, `ADR-005`); `read_only` tokens calling mutating endpoints return `403 INSUFFICIENT_TOKEN_SCOPE`.
2. **Backend HTTP API Only:** The dedicated `mcp` container (`src/mcp`, `app_net` only) communicates solely with the HTTP API endpoints in Section 5—**zero direct database connections**, zero DB drivers, and no `data_net` attachment.
3. **Untrusted Input/Output Handling & Audit Logging:** Strict server-side `zod` schema validation on all inputs (UUIDs, bounded lengths, `additionalProperties: false`), bounded timeouts/payload caps, rate limiting, untrusted-output framing to defend against prompt injection, and redacted audit logs (`timestamp`, synthetic `caller_id`, `tool_name`, `status`, `latency_ms`—never tokens).

| Tool Name | Mapped HTTP Endpoint | Required Role & Token Scope | Mutating? |
| :--- | :--- | :--- | :---: |
| `search_activities` | `GET /api/activities` | Student / Organizer / Admin (`read_only` or `read_write`) | No |
| `get_activity_availability` | `GET /api/activities/{activityId}` | Student / Organizer / Admin (`read_only` or `read_write`) | No |
| `list_my_registrations` | `GET /api/users/me/registrations` | Student (`read_only` or `read_write`) | No |
| `register_for_activity` | `POST /api/activities/{activityId}/registrations` | Student (`read_write` only) | Yes |
| `cancel_registration` | `DELETE /api/registrations/{registrationId}` | Student owner (`read_write` only) | Yes |

---

## 7. Requirements Traceability Matrix

| Req ID | CSE363 Core / Bonus | ADR Reference | Implementation Code / Infra Paths | Automated Tests & Verification (`T1`–`T8`) |
| :--- | :---: | :--- | :--- | :--- |
| `FR-01` | `R1` | `ADR-000`, `ADR-004` | `src/api/UniCircle.Api/Activities/ActivityEndpoints.cs`, `src/api/UniCircle.Api/Activities/ActivityStore.cs`, `src/api/UniCircle.Api/Activities/ActivityValidation.cs`, `src/web/src/pages/CreateActivityPage.tsx` | `ActivityEndpointTests.Create_activity_enforces_family_ownership_and_allows_admin`, `ActivityValidationTests`; `T1` **`PASS`** ([`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md), [`M3_ORGANIZER_BROWSER_WORKFLOW.md`](../07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md)) |
| `FR-02` | `R1` | `ADR-000`, `ADR-004` | `src/api/UniCircle.Api/Activities/ActivityEndpoints.cs`, `src/api/UniCircle.Api/Activities/ActivityValidation.cs`, `src/web/src/pages/CreateActivityPage.tsx`, `src/web/src/pages/ManageActivityPage.tsx` | `ActivityEndpointTests.Patch_activity_rejects_capacity_below_registered_count`, `ActivityValidationTests`; `T1` **`PASS`** ([`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md), [`M3_ORGANIZER_BROWSER_WORKFLOW.md`](../07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md)) |
| `FR-03` | `R1`, `R5` | `ADR-000`, `ADR-002`, `ADR-004` | `src/api/UniCircle.Api/Attachments/AttachmentEndpoints.cs`, `src/api/UniCircle.Api/Attachments/AttachmentStore.cs`, `src/api/UniCircle.Api/Attachments/AttachmentValidation.cs`, `src/api/UniCircle.Api/Storage/S3ObjectStorage.cs`, `src/web/src/pages/ManageActivityPage.tsx` | `AttachmentEndpointTests.Activity_upload_confirm_list_and_download_flow_hides_pending_attachments`, `AttachmentEndpointTests.Reuploading_rulebook_uses_stable_key_and_records_new_s3_version`, `AttachmentRulesTests`; `T4` **`PASS`** ([`M3_T4_STORAGE_PROTECTION.md`](../07-verification/M3_T4_STORAGE_PROTECTION.md)), `T1` **`PASS`** ([`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md), [`M3_ORGANIZER_BROWSER_WORKFLOW.md`](../07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md)) |
| `FR-04` | `R1` | `ADR-000`, `ADR-004` | `src/api/UniCircle.Api/Activities/ActivityEndpoints.cs`, `src/api/UniCircle.Api/Activities/ActivityStore.cs`, `src/web/src/pages/ActivitiesPage.tsx`, `src/web/src/pages/ActivityDetailPage.tsx` | `ActivityEndpointTests.List_activities_shows_only_published_to_students_and_supports_filters`, `ActivityEndpointTests.Get_activity_returns_capacity_and_hides_unknown_or_archived_from_students`; `T1` **`PASS`** ([`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md)) |
| `FR-05` | `R6`, `R8` | `ADR-000` | `src/api/UniCircle.Api/Program.cs`, `infra/caddy/Caddyfile`, `compose.yaml` | `AuthEndpointTests.Health_is_anonymous`; `T2` **`PASS`** ([`M3_T2_CONTAINER_COOPERATION.md`](../07-verification/M3_T2_CONTAINER_COOPERATION.md)), `T8` **`PASS`** ([`M3_T8_FAILURE_RECOVERY.md`](../07-verification/M3_T8_FAILURE_RECOVERY.md)), [`M3_FINAL_DEPLOYMENT.md`](../07-verification/M3_FINAL_DEPLOYMENT.md) |
| `FR-06` | `R1` | `ADR-000`, `ADR-004` | `src/api/UniCircle.Api/Registrations/RegistrationEndpoints.cs`, `src/api/UniCircle.Api/Registrations/RegistrationValidation.cs`, `src/web/src/pages/ActivityDetailPage.tsx`, `src/web/src/pages/MyRegistrationsPage.tsx` | `RegistrationEndpointTests.Concurrent_registrations_never_exceed_seat_capacity`, `RegistrationEndpointTests.Duplicate_registration_returns_409_DUPLICATE_REGISTRATION`, `RegistrationEndpointTests.Full_activity_returns_409_ACTIVITY_FULL`, `RegistrationEndpointTests.Reactivation_after_cancel_returns_200_with_same_registration_id`; `T1` **`PASS`** ([`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md)) |
| `FR-07` | `R1` | `ADR-000`, `ADR-004` | `src/api/UniCircle.Api/Registrations/RegistrationEndpoints.cs`, `src/web/src/pages/MyRegistrationsPage.tsx` | `RegistrationEndpointTests.Register_then_cancel_and_list_own_registrations`, `RegistrationEndpointTests.Cross_user_cancel_is_forbidden_and_unknown_registration_is_404`; `T1` **`PASS`** ([`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md)) |
| `FR-08` | `R1`, `R5` | `ADR-000`, `ADR-002`, `ADR-004` | `src/api/UniCircle.Api/Attachments/AttachmentEndpoints.cs`, `src/api/UniCircle.Api/Attachments/AttachmentStore.cs`, `src/api/UniCircle.Api/Storage/S3ObjectStorage.cs`, `src/web/src/pages/MyCvPage.tsx` | `AttachmentEndpointTests.Cv_upload_confirm_and_download_flow`, `AttachmentEndpointTests.Cv_upload_only_accepts_the_callers_own_registration`, `AttachmentEndpointTests.Cv_cross_user_access_is_denied`; `T4` **`PASS`** ([`M3_T4_STORAGE_PROTECTION.md`](../07-verification/M3_T4_STORAGE_PROTECTION.md)), `T1` **`PASS`** ([`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md)) |
| `FR-09` | `R3`, `R5` | `ADR-002`, `ADR-004` | `src/api/UniCircle.Api/Storage/S3ObjectStorage.cs`, `src/api/UniCircle.Api/Storage/IObjectStorage.cs`, `src/api/UniCircle.Api/Attachments/AttachmentEndpoints.cs`, `infra/storage/provision_storage.sh`, `infra/terraform/modules/storage/main.tf` | `AttachmentEndpointTests.Confirm_rejects_mismatched_type_and_size`, `AttachmentEndpointTests.Disallowed_content_type_returns_415`, `AttachmentEndpointTests.Oversized_uploads_return_413`; `T4` **`PASS`** ([`M3_T4_STORAGE_PROTECTION.md`](../07-verification/M3_T4_STORAGE_PROTECTION.md)) |
| `FR-10` | `R1`, `R5` | `ADR-000`, `ADR-002`, `ADR-004` | `src/api/UniCircle.Api/Rosters/RosterEndpoints.cs`, `src/api/UniCircle.Api/Rosters/RosterCsvBuilder.cs`, `src/api/UniCircle.Api/Rosters/RosterStore.cs`, `src/web/src/pages/ManageActivityPage.tsx` | `RosterEndpointTests.Owner_organizer_exports_csv_excluding_cancelled_and_escaping_formulas`, `RosterEndpointTests.Admin_can_export_any_activity_including_draft_and_handles_null_version_id`, `RosterCsvBuilderTests`; `T4` **`PASS`** ([`M3_ROSTER_EXPORT_S3_VERSIONING.md`](../07-verification/M3_ROSTER_EXPORT_S3_VERSIONING.md), [`M3_ORGANIZER_BROWSER_WORKFLOW.md`](../07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md)) |
| `FR-11` | `R1` | `ADR-000`, `ADR-004` | `src/api/UniCircle.Api/Activities/ActivityEndpoints.cs`, `src/api/UniCircle.Api/Activities/ActivityStore.cs`, `src/web/src/pages/ManageActivityPage.tsx`, `src/web/src/pages/OrganizerDashboardPage.tsx` | `ActivityEndpointTests.Patch_activity_updates_fields_and_archives_for_owner_and_admin`, `ActivityEndpointTests.Patch_activity_rejects_other_organizer_with_403_and_unknown_with_404`; `T1` **`PASS`** ([`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md), [`M3_ORGANIZER_BROWSER_WORKFLOW.md`](../07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md)) |
| `NFR-01` | `R1` | `ADR-000`, `ADR-001`, `ADR-006` | `infra/ec2/provision_ec2.sh`, `infra/ec2/manage_instances.sh`, `infra/dns/update_dns.sh`, `infra/scripts/ec2-bootstrap.sh`, `infra/caddy/Caddyfile`, `infra/terraform/modules/compute/main.tf` | `T1` **`PASS`** ([`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md)), `T6` **`PASS`** ([`M3_T6_SECURITY_BOUNDARY_IAM.md`](../07-verification/M3_T6_SECURITY_BOUNDARY_IAM.md)), [`M3_FINAL_DEPLOYMENT.md`](../07-verification/M3_FINAL_DEPLOYMENT.md), [`M3_FRESH_CLONE_REDEPLOY.md`](../07-verification/M3_FRESH_CLONE_REDEPLOY.md) |
| `NFR-02` | `R2` | `ADR-001`, `ADR-003` | `infra/vpc/provision_vpc.sh`, `infra/terraform/modules/network/main.tf`, `infra/compose.db-ec2.yaml`, `docs/03-architecture/VPC_NETWORKING.md`, `docs/05-diagrams/architecture-final-m3.png` | `T6` **`PASS`** ([`M3_T6_SECURITY_BOUNDARY_IAM.md`](../07-verification/M3_T6_SECURITY_BOUNDARY_IAM.md) — 2 allowed + 3 blocked paths verified live) |
| `NFR-03` | `R3` | `ADR-001`, `ADR-004` | `infra/ec2/provision_ec2.sh`, `src/api/UniCircle.Api/Auth/AuthSetup.cs`, `src/api/UniCircle.Api/Auth/AuthEndpoints.cs`, `src/api/UniCircle.Api/Auth/FamilyOwnership.cs`, `docs/03-architecture/IAM_MATRIX.md` | `AuthEndpointTests`, `FamilyOwnershipTests`, `LoginRulesTests`, `PasswordServiceTests`, `SessionValidatorTests`; `T6` **`PASS`** ([`M3_T6_SECURITY_BOUNDARY_IAM.md`](../07-verification/M3_T6_SECURITY_BOUNDARY_IAM.md) — `LabRole` S3 allowed, `iam:CreateUser` denied, IMDSv2 `401`/`200`) |
| `NFR-04` | `R4` | `ADR-002` | `infra/storage/provision_storage.sh`, `infra/storage/mount_data_volume.sh`, `infra/ops/ebs_snapshot_restore.sh`, `infra/compose.ebs.yaml`, `infra/terraform/modules/storage/main.tf`, `docs/03-architecture/STORAGE.md` | `T3` **`PASS`** ([`M3_T3_PERSISTENCE.md`](../07-verification/M3_T3_PERSISTENCE.md)), `T5` **`PASS`** ([`M3_T5_EBS_SNAPSHOT_RESTORE.md`](../07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md)) |
| `NFR-05` | `R5` | `ADR-002` | `infra/storage/provision_storage.sh`, `infra/terraform/modules/storage/main.tf`, `src/api/UniCircle.Api/Storage/S3ObjectStorage.cs`, `docs/03-architecture/STORAGE.md` | `T4` **`PASS`** ([`M3_T4_STORAGE_PROTECTION.md`](../07-verification/M3_T4_STORAGE_PROTECTION.md), [`M3_ROSTER_EXPORT_S3_VERSIONING.md`](../07-verification/M3_ROSTER_EXPORT_S3_VERSIONING.md)) |
| `NFR-06` | `R6` | `ADR-000` | `compose.yaml`, `infra/compose.app-ec2.yaml`, `infra/compose.db-ec2.yaml`, `infra/compose.ebs.yaml`, `src/api/Dockerfile`, `src/web/Dockerfile`, `infra/caddy/Dockerfile` | `T2` **`PASS`** ([`M3_T2_CONTAINER_COOPERATION.md`](../07-verification/M3_T2_CONTAINER_COOPERATION.md), [`M3_DOCKER_IMAGE_IMPROVEMENTS.md`](../07-verification/M3_DOCKER_IMAGE_IMPROVEMENTS.md)), `T3` **`PASS`** ([`M3_T3_PERSISTENCE.md`](../07-verification/M3_T3_PERSISTENCE.md)), `T8` **`PASS`** ([`M3_T8_FAILURE_RECOVERY.md`](../07-verification/M3_T8_FAILURE_RECOVERY.md)) |
| `NFR-07` | `R7` | `ADR-003` | `infra/vpc/provision_vpc.sh`, `infra/ec2/provision_ec2.sh`, `infra/ec2/manage_instances.sh`, `infra/storage/provision_storage.sh`, `infra/ops/t7_cli_demo.sh`, `infra/ops/verify_no_orphans.sh`, `infra/teardown.sh` | `T7` **`PASS`** ([`M3_T7_AWS_CLI_AUTOMATION.md`](../07-verification/M3_T7_AWS_CLI_AUTOMATION.md) — 7 ops across EC2/EBS/S3, ShellCheck-clean, error handling verified) |
| `NFR-08` | `R8` | `ADR-001`, `ADR-003` | `src/api/UniCircle.Api/Program.cs`, `infra/teardown.sh`, `infra/storage/teardown_storage.sh`, `infra/ops/verify_no_orphans.sh`, `docs/06-operations/COST_ESTIMATE.md` | `T2` **`PASS`** ([`M3_T2_CONTAINER_COOPERATION.md`](../07-verification/M3_T2_CONTAINER_COOPERATION.md)), `T7` **`PASS`** ([`M3_T7_AWS_CLI_AUTOMATION.md`](../07-verification/M3_T7_AWS_CLI_AUTOMATION.md)), `T8` **`PASS`** ([`M3_T8_FAILURE_RECOVERY.md`](../07-verification/M3_T8_FAILURE_RECOVERY.md)), teardown **`PASS`** ([`COST_ESTIMATE.md` §6.5](../06-operations/COST_ESTIMATE.md#65-ordered-cleanup-checklist-and-executed-teardown-evidence)) |
| `Bonus` | `M4` | [`ADR-005`](../04-adr/ADR-005-remote-mcp-server.md) *(Accepted)*, `ADR-004` *(bearer tokens & scopes tracked in `#70`)* | *MCP server & agent implementation tracked under M4* | `Bonus 1–4` *(tracked in M4)* |

`T1` is the end-to-end reachability/workflow test for every functional
requirement. `T2` additionally covers the container-to-container path
for requirements that exercise the API↔database or API↔S3 boundary.
`T7` covers the AWS CLI automation and teardown verification for `NFR-07`/`NFR-08`, while
`T8` covers operational failure diagnosis and recovery. All automated
xUnit tests above live under `src/api/UniCircle.Api.Tests/`, and the
consolidated `T1`–`T8` pass/fail matrix lives in
[`docs/07-verification/TEST_RECORD_TEMPLATE.md`](../07-verification/TEST_RECORD_TEMPLATE.md).
