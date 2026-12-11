# Software Requirements Specification (SRS) — UniCircle (Student Activity Hub)

- **Course:** AIU CSE363 Cloud Computing
- **Version:** `0.1-draft`
- **Owner:** Area 6 (`@Sondous-Adel`) & Area 1 (`@AbooSalh`)
- **Date:** `2026-12-11`
- **Linked Issue:** `#18`
- **Upstream References:** `docs/01-brd/BRD.md`, `docs/04-adr/`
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
using Docker Compose. Following the official CSE363 core design, the
application and database containers run together on a single EC2
instance in the public subnet. The database container port is never
published to the host (it is reachable only over the Compose network),
and the security group has no inbound rule for the database port. The
private subnet is created and documented as the placement for
internal-tier resources. Placing the database on a second EC2 instance
in the private subnet is an optional extension.

All application accounts, activities, uploaded files, and test
records use synthetic data only. No real student personal
information is permitted.

![UniCircle System Architecture](../05-diagrams/architecture-initial.png)

------

## 2. Functional Requirements (`FR-01`..`FR-N`)

| Req ID | Title | Description | Actor(s) | Priority | Linked Workflow |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **FR-01** | Activity Posting | The system shall allow an authorized Organizer to create and publish a new activity by providing its required details. | Organizer | Must | Workflow 1 |
| **FR-02** | Activity Capacity Management | The system shall allow an Organizer to define and manage the maximum number of students who can register for an activity. | Organizer | Must | Workflow 1 |
| **FR-03** | Versioned Poster and Rulebook Upload | The system shall allow an Organizer to upload activity posters and rulebooks and maintain separate versions when these files are updated. | Organizer | Must | Workflow 1 |
| **FR-04** | Student Activity Discovery | The system shall allow authenticated Students to browse published activities, view their details, and filter them by student family or schedule.| Student | Must | Workflow 2 |
| **FR-05** | Health Endpoints | The system shall expose a lightweight `/health` liveness endpoint that reports whether the API process is running without calling the database, and a `/health/ready` readiness endpoint that additionally verifies database connectivity. | System / Proxy | Must | Operations |
| **FR-06** | Student Registration | The system shall allow a Student to register for an activity only when available capacity remains, atomically enforce the seat limit, and prevent duplicate registrations. | Student | Must | Workflow 2 |
| **FR-07** | Registration Cancellation | The system shall allow a Student to cancel an existing registration for an activity. | Student | Must | Workflow 2 |
| **FR-08** | Synthetic CV Upload | The system shall allow a Student to upload a synthetic CV file and associate it with the Student's account. | Student | Must | Workflow 2 |
| **FR-09** | Short-Lived S3 Presigned URLs | The system shall provide authorized users with short-lived Amazon S3 presigned URLs for secure file uploads and downloads. Expired or unauthorized access shall be rejected. | Student / Organizer / System | Must | Workflow 1 / 2 |
| **FR-10** | Attendee Roster Export | The system shall allow an authorized Organizer / Admin to generate an attendee roster as a CSV file, store it in private Amazon S3, and obtain a short-lived presigned download URL. | Organizer / Admin | Must | Workflow 1 |
| **FR-11** | Activity Update and Archiving | The system shall allow an authorized Organizer / Admin to update or archive activities belonging to student families they manage. | Organizer / Admin | Must | Workflow 1 |




---

## 3. Non-Functional Requirements (Mapped to CSE363 `R1`–`R8`)


| NFR ID | CSE363 Req | Category | Specification & Target |
| :--- | :---: | :--- | :--- |
| **NFR-01** | `R1` | EC2 Compute & Application Delivery | The application shall run on a Linux EC2 instance (`us-east-1`/`us-west-2`) with a reachable endpoint during the demonstration window. The AMI, instance type, Region/AZ and bootstrap steps shall be documented, and security groups shall allow only necessary inbound ports with administrative access restricted to authorized sources. |
| **NFR-02** | `R2` | VPC & Network Isolation | The system shall be deployed inside a custom VPC with a public subnet and a private subnet that has no route to the Internet Gateway (no NAT Gateway). The database shall not be publicly accessible: its container port shall not be published and no security-group rule shall allow inbound database traffic. At least one allowed and two blocked network paths shall be verified. |
| **NFR-03** | `R3` | IAM & Access Control | The EC2 workload shall use the pre-provisioned `LabInstanceProfile` without static AWS access keys. An IAM permission matrix shall be documented, one allowed and one denied action shall be demonstrated, and no credentials or secrets shall be committed. |
| **NFR-04** | `R4` | EBS Persistence & Recovery | Relational database files shall persist on a dedicated EBS volume mounted at `/mnt/db-data`, surviving container recreation and EC2 stop/start. An EBS snapshot shall be restored to a new volume and verified. |
| **NFR-05** | `R5` | S3 Object Storage & Protected Sharing | Binary assets shall be stored in a private, versioned, server-side-encrypted S3 bucket with Block Public Access enabled, and at least one prior version of a changed object shall be demonstrated. Application access shall use `LabInstanceProfile` credentials and short-lived presigned URLs, without static AWS keys. |
| **NFR-06** | `R6` | Docker Multi-Container Solution | The application shall be built from student-authored Dockerfile(s) with a `.dockerignore`, and `compose.yaml` shall run at least two cooperating services over Compose networking with `.env.example`, persistent storage, a restart policy and health checks. Two image/runtime improvements shall be implemented with one measured comparison. |
| **NFR-07** | `R7` | AWS CLI & Repeatable Operations | AWS CLI v2 automation shall demonstrate at least three operations across at least two AWS services, including at least one reusable, commented script with safe error handling and no embedded credentials, with verification evidence. |
| **NFR-08** | `R8` | Operations, Reliability & Cost Awareness | The application shall expose `/health` and provide accessible logs, EC2 status and Docker health evidence, and demonstrate diagnosis and recovery from a simulated failure. The project shall provide an estimated-cost table and a verified teardown procedure, avoid NAT Gateway and unassociated Elastic IP charges, and keep estimated project spend within the $10 budget. |

> Requirement numbering and titles follow the official CSE363 project specification (Section 5, `R1`–`R8`; Section 8, `T1`–`T8`). HTTPS via a reverse proxy is an optional extension for the Core project and is required for the M4 MCP bonus (port 443 with a valid certificate).

---

## 4. Data & Storage Model (EBS vs. S3)

### 4.1 Structured Entities (Persisted on EBS-Backed Database)

The following is the proposed logical relational schema. Structured
records and attachment metadata are persisted in the EBS-backed
database, while binary file contents are stored in private Amazon S3.

| Entity | Key Attributes | Relationships |
| :--- | :--- | :--- |
| **users** | `id (PK)`, `email (UNIQUE, synthetic)`, `role`, `created_at`, `updated_at` | A user can organize activities, register as a student, and upload attachments according to their role. |
| **student_families** | `id (PK)`, `name`, `category`, `created_at`, `updated_at` | One student family can have multiple activities. |
| **activities** | `id (PK)`, `student_family_id (FK)`, `organizer_id (FK → users.id)`, `title`, `starts_at`, `ends_at`, `venue`, `seat_capacity`, `status`, `created_at`, `updated_at` | Each activity belongs to one student family and one organizer. An activity can have multiple registrations and attachments. |
| **registrations** | `id (PK)`, `activity_id (FK → activities.id)`, `student_id (FK → users.id)`, `status`, `registered_at`, `cancelled_at` | Each registration belongs to one student and one activity. A unique constraint on `(activity_id, student_id)` prevents duplicate registration records. |
| **attachments** | `id (PK)`, `uploaded_by (FK → users.id)`, `activity_id (FK, nullable)`, `registration_id (FK, nullable)`, `file_type`, `s3_object_key`, `s3_version_id`, `upload_status`, `original_filename`, `content_type`, `size_bytes`, `created_at` | Each attachment records its uploader and may be associated with an activity or registration. The binary file is stored in S3. |

**Allowed values and constraints (proposed):**

- `users.role`: `student` | `organizer` | `admin`.
- `activities.status`: `draft` | `published` | `archived`. Constraints:
  `seat_capacity > 0` and `ends_at > starts_at`.
- `registrations.status`: `registered` | `cancelled`.
- `attachments.file_type`: `poster` | `rulebook` | `cv` | `roster`;
  `attachments.upload_status`: `pending` | `confirmed`.
- **Re-registration after cancellation:** the unique constraint on
  `(activity_id, student_id)` keeps one row per student and activity.
  Registering again after cancelling reactivates the existing row
  (`status` back to `registered`, `registered_at` updated,
  `cancelled_at` cleared) inside the same capacity-checked transaction.

### 4.2 Object Storage Layout (Amazon S3)

The proposed object storage configuration uses a single private
Amazon S3 bucket for binary files.

- **Bucket Naming Convention:** Use a deployment-specific name
  following the proposed pattern
  `unicircle-<environment>-<account-id>-<region>`.
  No personal or real student information shall appear in the
  bucket name or object keys.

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
  be enabled. The application shall access S3 using the
  EC2 `LabInstanceProfile`, without static AWS access keys.

- **Access Control:** The backend shall verify user permissions
  before issuing short-lived HTTPS presigned URLs for uploads
  or downloads. The S3 bucket shall not be publicly accessible.

- **CORS:** Because browsers upload directly to S3, the bucket shall
  have a CORS rule that allows only the application origin
  (`https://<APP_DOMAIN>`), the `POST` and `GET` methods, and the
  headers required by presigned POST uploads. No wildcard (`*`)
  origin shall be used.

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
     records `s3_version_id`, and marks the attachment `confirmed`.
     Attachments that are never confirmed stay `pending` and are
     not returned to users.

  The exact maximum file size and presigned URL lifetime
  remain configurable and require team confirmation.

---

## 5. Interface & API Contracts


The following table defines the proposed stack-agnostic REST API
contracts for the UniCircle core workflows.

All API endpoints require an authenticated synthetic user except
`GET /health` and `GET /health/ready`. The backend shall validate user
roles and resource ownership before allowing protected operations.

The health endpoints sit outside `/api/` and are used by Docker Compose
health checks inside the host. The reverse proxy shall route `/health`
publicly for reachability checks and shall not expose `/health/ready`
to the internet.

| Method | Path | Auth Required | Purpose | Success / Error Codes |
| :--- | :--- | :---: | :--- | :--- |
| `GET` | `/health` | No | Liveness: report that the API process is running (no database call). | `200` |
| `GET` | `/health/ready` | No (internal only) | Readiness: report whether the API can reach the database. | `200`, `503` |
| `POST` | `/api/activities` | Yes - Organizer/Admin | Create and publish an activity with its family, title, schedule, venue, and seat capacity. | `201`, `400`, `401`, `403` |
| `GET` | `/api/activities?family_id=&from=&to=` | Yes | Browse published activities, optionally filtered by student family (`family_id`) and a start-date range (`from`, `to`, ISO 8601). | `200`, `400`, `401`, `403` |
| `GET` | `/api/activities/{activityId}` | Yes | Retrieve activity details and current registration capacity. | `200`, `401`, `403`, `404` |
| `PATCH` | `/api/activities/{activityId}` | Yes - Organizer/Admin | Update or archive an activity owned by the organizer. | `200`, `400`, `401`, `403`, `404` |
| `POST` | `/api/activities/{activityId}/registrations` | Yes - Student | Register the authenticated student while atomically checking capacity and preventing duplicates. | `201`, `401`, `403`, `404`, `409` |
| `GET` | `/api/users/me/registrations` | Yes - Student | List the authenticated student's registrations (with `registration_id`, activity and status). | `200`, `401` |
| `DELETE` | `/api/registrations/{registrationId}` | Yes - Student | Cancel an existing registration owned by the authenticated student. | `204`, `401`, `403`, `404` |
| `POST` | `/api/activities/{activityId}/attachments/upload-url` | Yes - Organizer/Admin | Request a short-lived S3 presigned POST for a poster or versioned rulebook. | `201`, `400`, `401`, `403`, `404`, `413`, `415` |
| `POST` | `/api/activities/{activityId}/attachments/{attachmentId}/confirm` | Yes - Organizer/Admin | Confirm a completed upload: verify size/type with `HeadObject` and record `s3_version_id`. | `200`, `401`, `403`, `404`, `409`, `413`, `415` |
| `GET` | `/api/activities/{activityId}/attachments` | Yes | List confirmed attachments (current poster and rulebook versions) for an activity. | `200`, `401`, `403`, `404` |
| `POST` | `/api/users/me/cv/upload-url` | Yes - Student | Request a short-lived S3 upload URL for a synthetic CV. | `201`, `400`, `401`, `403`, `413`, `415` |
| `POST` | `/api/users/me/cv/confirm` | Yes - Student | Confirm a completed CV upload. | `200`, `401`, `404`, `409`, `413`, `415` |
| `GET` | `/api/users/me/cv/download-url` | Yes - Student | Request a short-lived download URL for the student's own CV. | `200`, `401`, `404` |
| `GET` | `/api/activities/{activityId}/attachments/{attachmentId}/download-url` | Yes | Request an authorized short-lived download URL for an activity poster or rulebook. | `200`, `401`, `403`, `404` |
| `POST` | `/api/activities/{activityId}/roster-exports` | Yes - Organizer/Admin | Generate an attendee CSV in private S3 and return a short-lived download URL. | `201`, `401`, `403`, `404` |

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

A full activity or duplicate registration shall return `409 Conflict`.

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
`s3_version_id`, and marks the attachment `confirmed`. The backend
remains responsible for authorization and attachment metadata.

### 5.2 Authentication and Authorization

- All `/api/...` endpoints require an authenticated synthetic user.
- Students may discover activities, register, cancel their own
  registrations, and upload their own synthetic CVs.
- Family Organizers / Admins may manage activities belonging to
  their managed student families and export attendee rosters.
- The backend shall enforce role-based access control and resource
  ownership on every protected operation.
- The exact authentication header and token/session mechanism
  shall be finalized by the team.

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
- `409` — Registration conflict or activity capacity reached.
- `413` — Uploaded file exceeds the permitted size.
- `415` — Unsupported file type.
- `500` — Internal server error.
- `503` — Service unavailable.


---

## 6. Optional Bonus: MCP Tool Contracts (Deferred to `ADR-005`)

> **Status:** Deferred until Core (`M3`) is stable and `ADR-005` is approved.

Mandatory architectural constraints for any M4 MCP tools:
1. **Per-User Bearer Token Auth:** Every tool call carries a per-user Bearer token validated against the backend identity/role model.
2. **Backend HTTP API Only:** MCP server communicates solely with the HTTP API endpoints in Section 5—**zero direct database connections**.
3. **Untrusted Input/Output Handling:** Strict schema validation on inputs; treat external/tool outputs as untrusted data to defend against prompt injection.

| Tool Name (TBD in `ADR-005`) | Mapped HTTP Endpoint | Required Role | Mutating? |
| :--- | :--- | :--- | :---: |
| *[TBD]* | *[TBD]* | *[TBD]* | *[Yes/No]* |

---

## 7. Requirements Traceability Matrix


| Req ID | CSE363 Core / Bonus | ADR Reference | Implementation Module / PR | Verification Test (`T1`–`T8`) |
| :--- | :---: | :--- | :--- | :---: |
| `FR-01` | `R1` | TBD | TBD | `T1` |
| `FR-02` | `R1` | TBD | TBD | `T1` |
| `FR-03` | `R1`, `R5` | `ADR-002` (Proposed) | TBD | `T1`, `T4` |
| `FR-04` | `R1` | TBD | TBD | `T1` |
| `FR-05` | `R6`, `R8` | `ADR-000` (Proposed) | TBD | `T2`, `T8` |
| `FR-06` | `R1` | TBD | TBD | `T1` |
| `FR-07` | `R1` | TBD | TBD | `T1` |
| `FR-08` | `R1`, `R5` | `ADR-002` (Proposed) | TBD | `T1`, `T4` |
| `FR-09` | `R3`, `R5` | `ADR-002` (Proposed) | TBD | `T4` |
| `FR-10` | `R1`, `R5` | `ADR-002` (Proposed) | TBD | `T1`, `T4` |
| `FR-11` | `R1` | TBD | TBD | `T1` |
| `NFR-01` | `R1` | `ADR-001` (Proposed) | TBD | `T1`, `T6` |
| `NFR-02` | `R2` | TBD | TBD | `T6` |
| `NFR-03` | `R3` | TBD | TBD | `T6` |
| `NFR-04` | `R4` | `ADR-002` (Proposed) | TBD | `T3`, `T5` |
| `NFR-05` | `R5` | `ADR-002` (Proposed) | TBD | `T4` |
| `NFR-06` | `R6` | `ADR-000` (Proposed) | TBD | `T2`, `T3`, `T8` |
| `NFR-07` | `R7` | TBD | TBD | `T7` |
| `NFR-08` | `R8` | TBD | TBD | `T8` |
| `Bonus` | `M4` | `ADR-005` (Deferred) | TBD | `M4 Bonus Test` |
