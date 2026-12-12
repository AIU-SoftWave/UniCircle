# Software Requirements Specification (SRS) — [Project Name TBD]

> **Template Instructions:** Copy to `docs/02-srs/SRS.md` for Milestone M2 (~2026-12-19). Populate concrete stack details only after the team's Week 12 ADRs (`docs/04-adr/`) are approved.

- **Course:** AIU CSE363 Cloud Computing
- **Version:** `0.1-template`
- **Owner:** Area 2 (*TBD via Issue #3*) & Area 1 (`@AbooSalh`)
- **Upstream References:** `docs/01-brd/BRD.md`, `docs/04-adr/`

---

## 1. System Overview

*[Summarize the system components (Web UI, Backend API, Database on EBS, Object Storage on S3, Reverse Proxy with HTTPS, and optional MCP server) and embed the approved architecture PNG from `docs/05-diagrams/`.]*

---

## 2. Functional Requirements (`FR-01`..`FR-N`)

| Req ID | Title | Description | Actor(s) | Priority | Linked Workflow |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **FR-01** | *[TBD]* | *[The system shall ...]* | *[TBD]* | Must | Workflow 1 |
| **FR-02** | *[TBD]* | *[The system shall ...]* | *[TBD]* | Must | Workflow 1 |
| **FR-03** | *[TBD]* | *[The system shall ...]* | *[TBD]* | Must | Workflow 2 |
| **FR-04** | *[File Attachment Upload/Download]* | *[The system shall upload validated files to S3 and serve them securely]* | *[TBD]* | Must | Workflow 1 / 2 |
| **FR-05** | *[Health Endpoint]* | *[The system shall expose a lightweight `/health` endpoint reporting service readiness]* | System / Proxy | Must | Operations |

---

## 3. Non-Functional Requirements (Mapped to CSE363 `R1`–`R8`)

| NFR ID | CSE363 Req | Category | Specification & Target |
| :--- | :---: | :--- | :--- |
| **NFR-01** | `R1` | EC2 Compute & Application Delivery | Linux EC2 (`us-east-1`/`us-west-2`) with a reachable endpoint, documented AMI/type/Region/AZ/bootstrap, and only necessary inbound ports |
| **NFR-02** | `R2` | VPC & Network Isolation | Custom VPC with public/private subnets, route tables, IGW, no NAT Gateway, and a private database path with verified blocked paths |
| **NFR-03** | `R3` | IAM & Access Control | `LabInstanceProfile` / `LabRole` with an IAM permission matrix, allowed/denied evidence, and zero committed secrets |
| **NFR-04** | `R4` | EBS Persistence & Recovery | Dedicated EBS volume mounted at `/mnt/db-data`, persistence across container/EC2 restarts, and verified snapshot/restore |
| **NFR-05** | `R5` | S3 Object Storage & Protected Sharing | Private versioned bucket, SSE, Block Public Access, presigned URLs, and `LabInstanceProfile` access |
| **NFR-06** | `R6` | Docker Multi-Container Solution | Student Dockerfile(s), `compose.yaml` with 2+ services, health checks, restart policy, and image/runtime improvements |
| **NFR-07** | `R7` | AWS CLI & Repeatable Operations | AWS CLI v2 automation with 3+ operations across 2+ services, a reusable script, safe error handling, and zero credentials |
| **NFR-08** | `R8` | Operations, Reliability & Cost Awareness | Health/logs/metrics evidence, failure diagnosis/recovery, a cost table, hidden-charge analysis, and tested teardown |

---

## 4. Data & Storage Model (EBS vs. S3)

### 4.1 Structured Entities (Persisted on EBS-Backed Database)
*[Define logical entities, primary/foreign keys, and key constraints once finalized in `ADR-002`.]*

| Entity | Key Attributes | Relationships |
| :--- | :--- | :--- |
| **[Entity 1]** | `id`, *[attributes]*, `created_at`, `updated_at` | *[TBD]* |
| **[Entity 2]** | `id`, *[attributes]*, `s3_object_key`, `status` | *[TBD]* |

### 4.2 Object Storage Layout (Amazon S3)
- **Bucket Naming Convention:** *[TBD — no real PII in keys]*
- **Key Prefix Structure:** `e.g., attachments/<entity-id>/<uuid>.<ext>`
- **Validation Rules:** Allowed MIME types, max file size, private-by-default bucket policy, access via backend or short-lived pre-signed URLs.

---

## 5. Interface & API Contracts

*[Specify stack-agnostic HTTP API endpoints, authentication headers, request/response JSON shapes, and standard error responses once finalized.]*

| Method | Path | Auth Required | Purpose | Success / Error Codes |
| :--- | :--- | :---: | :--- | :--- |
| `GET` | `/health` | No | Liveness (no database call) | `200` |
| `GET` | `/health/ready` | No (internal only) | Readiness (database connectivity) | `200`, `503` |
| `POST` | `/api/...` | Yes | *[TBD]* | `201`, `400`, `401`, `403` |
| `GET` | `/api/...` | Yes | *[TBD]* | `200`, `401`, `404` |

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
| `FR-01` | `R1` | `ADR-001` | *TBD* | `T1` |
| `NFR-02` | `R2` | `ADR-001` | *TBD* | `T6` |
| `NFR-03` | `R3` | `ADR-001` | *TBD* | `T6` |
| `NFR-04` | `R4` | `ADR-002` | *TBD* | `T3`, `T5` |
| `NFR-05` | `R5` | `ADR-002` | *TBD* | `T4` |
| `NFR-06` | `R6` | `ADR-000` | *TBD* | `T2`, `T3` |
| `NFR-07` | `R7` | *TBD* | *TBD* | `T7` |
| `NFR-08` | `R8` | *TBD* | *TBD* | `T2`, `T7`, `T8` |
| `Bonus` | `M4` | `ADR-005` | *TBD* | `Bonus 1–4` |
