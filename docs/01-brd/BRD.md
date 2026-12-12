# Business Requirements Document (BRD) — UniCircle (Student Activity Hub)

- **Course:** Alamein International University (AIU) — CSE363 Cloud Computing
- **Version:** `1.0-draft`
- **Date:** `2026-12-10`
- **Owner:** Area 1 (`@AbooSalh`) & Area 6 (`@Sondous-Adel`)
- **Linked Proposal:** `docs/00-proposal/PROPOSAL.md`
- **Linked Issue:** `#17`

---

## 1. Executive Summary

**UniCircle** is a centralized, HTTPS-accessible cloud web hub hosted on **AWS Academy Learner Lab** that unifies campus student-family discovery, capacity-checked event registration, and versioned, access-controlled document sharing. Campus student families—spanning Sports, Job Fairs, Hackathons, and technical or cultural clubs—currently coordinate activities across fragmented chat groups, ad-hoc spreadsheets, and personal file links, causing missed deadlines, overbooked venues, and conflicting file copies. UniCircle resolves these pain points while satisfying all CSE363 Core requirements (`R1–R8`, verified by `T1–T8`), adhering to a **100% synthetic-data-only privacy policy**, and leaving a clean architectural seam for the optional **M4 Bonus** (Remote MCP Server + AI Agent over the Application HTTP API).

---

## 2. Problem Statement & Business Objectives

### Current Pain Points
- **Fragmented Discovery & Missed Deadlines:** Event announcements live across disconnected chat channels, causing students to miss registration windows and venue updates.
- **Manual Capacity & Roster Errors:** Organizers track sign-ups in ad-hoc spreadsheets, leading to duplicate registrations, overbooked seat limits, and manual roster reconciliation.
- **Conflicting Asset Versions & Uncontrolled Sharing:** Event posters, revised rulebooks (`v1 → v2`), synthetic Job Fair CVs, and attendee exports circulate as unmanaged personal links with no access control or version history.

### Business Objectives
| ID | Objective | Measurable Target |
| :--- | :--- | :--- |
| **BO-01** | **Eliminate Overbooking & Duplicate Sign-Ups** | 100% atomic seat-capacity and duplicate-registration enforcement persisted in block-backed relational storage (`R4`, `T3`). |
| **BO-02** | **Centralize Versioned, Access-Controlled Assets** | 100% of posters, rulebooks (`v1 → v2`), synthetic CVs, and CSV exports stored in private versioned object storage and accessed only via short-lived presigned URLs (`R5`, `T4`). |
| **BO-03** | **Operate Safely Within Learner Lab Budget** | Total estimated project spend `<= $10.00` (`[estimated] $6.88` for 2-EC2 design or `$5.09` for single-EC2 fallback per `docs/06-operations/COST_ESTIMATE.md`), with `$0` NAT Gateway / Elastic IP charges and verified post-demo teardown (`R8`, `T7`). |
| **BO-04** | **Fast Recovery Across 4-Hour Lab Resets** | Full stack restoration and health verification within `<= 5 minutes` after an AWS Academy Learner Lab stop/start cycle or simulated container failure (`R6`, `R8`, `T8`). |

---

## 3. Stakeholders

| Stakeholder Group | Role / Interest | Interaction Mode |
| :--- | :--- | :--- |
| **Students (Synthetic Accounts)** | Discover student families and upcoming activities, register or cancel participation, download authorized posters/rulebooks, and optionally upload a synthetic Job Fair CV. | Web UI over HTTPS (`student1@example.test`) |
| **Family Organizers / Admins (Synthetic Accounts)** | Create, update, and archive activities for managed student families; upload versioned posters/rulebooks (`v1 → v2`); monitor seat counts; export attendee rosters as protected CSVs. | Web UI over HTTPS (`organizer1@example.test`) |
| **Course Instructors / Graders** | Evaluate Core (`R1–R8`, `T1–T8`), ADRs, architecture diagrams, security posture, cost hygiene, live demo, and optional M4 Bonus (10 marks). | Live HTTPS URL, GitHub repo, PDF report & slides |
| **Engineering Team (`AIU-SoftWave`, 6 Students)** | Design, build, containerize, deploy, automate, verify, and tear down UniCircle across Areas 1–6 (`@AbooSalh`, `@Omaral-Mukhtar`, `@Slim-Hady`, `@yomnaElmenawy`, `@muhammedhanii`, `@Sondous-Adel`). | GitHub Issues/PRs, AWS CLI v2, Learner Lab |

---

## 4. Scope Definition

### In-Scope (MVP — Core 20 Marks)
- [ ] **Workflow 1 (Organizer):** Authenticated activity CRUD (family, title, schedule, venue, seat capacity), versioned asset upload (`v1 → v2`), and protected attendee CSV roster export.
- [ ] **Workflow 2 (Student):** Authenticated activity discovery/filtering, capacity-checked registration/cancellation, optional synthetic Job Fair CV upload, and authorized presigned asset download.
- [ ] **Role-Based Access Control (Synthetic Data Only):** Strict separation between `Student` and `Family Organizer / Admin` permissions using 100% synthetic accounts and files.
- [ ] **Cloud Storage Split:** Persistent relational state on dedicated EBS `gp3` storage (`/mnt/db-data`, with verified snapshot/restore) and binary objects in a private, versioned, SSE-enabled S3 bucket authenticated via `LabInstanceProfile`.
- [ ] **Containerized Multi-Tier Cloud Deployment:** Custom VPC (public App tier + private DB tier with no public DB port, plus single-EC2 internal-network fallback), HTTPS reverse proxy, health checks, structured logs, AWS CLI v2 automation, and `T1–T8` verification evidence.

### Optional Scope (M4 Bonus — 10 Marks)
- [ ] Authenticated Remote MCP Server over HTTPS (`/mcp`) exposing 3+ scoped read/write tools backed exclusively by the **Application HTTP API** (never direct database access), enforcing per-user Bearer authentication and strict input validation (`ADR-005`), demonstrated with an AI Agent and Claude Code / Codex clients.

### Out-of-Scope (Non-Goals)
- Production university SSO/LDAP integration or ingestion of any real student PII (names, national IDs, real university emails, or real CVs).
- Multi-region active-active failover, paid managed clusters (EKS, Multi-AZ RDS, ElastiCache), NAT Gateways, or unassociated Elastic IPs.
- Payment processing, ticket billing, or external SMS/email notification gateways.
- Separate Super-Admin family approval portals or mobile native applications.

---

## 5. User Workflows

### Workflow 1: Activity Posting, Asset Versioning & Roster Export
- **Trigger:** A Family Organizer needs to announce a new campus event, publish an updated rulebook (`v1 → v2`), or export registered attendees.
- **Actor(s):** Authenticated **Family Organizer / Admin** (synthetic account).
- **Steps:**
  1. Organizer signs in over HTTPS and submits a new or updated activity record (student family, title, schedule, venue, and seat capacity).
  2. Application validates input fields and organizer ownership, then commits the structured activity and file-metadata records to the EBS-backed relational database.
  3. Organizer uploads an event poster or revised document (e.g., hackathon rulebook `v1 → v2`); the application stores the object in private versioned S3 using EC2 `LabInstanceProfile` credentials.
  4. When reviewing attendance, the organizer requests a roster export; the application generates a protected attendee CSV in private S3 and returns a short-lived presigned download URL.
- **Expected Outcome:** Activity and metadata persist across container and EC2 restarts (`R4`, `T3`); versioned files and CSV exports remain private in S3 with Block Public Access enabled (`R5`, `T4`).

### Workflow 2: Discovery, Capacity-Checked Registration & Protected File Access
- **Trigger:** A Student wants to browse upcoming student-family events, reserve or cancel a seat, attach a synthetic Job Fair CV, or download an event poster/rulebook.
- **Actor(s):** Authenticated **Student** (synthetic account).
- **Steps:**
  1. Student signs in over HTTPS and browses or filters active activities by student family or schedule.
  2. Student submits a registration request (optionally attaching a synthetic Job Fair CV) or cancels an existing registration.
  3. Application atomically verifies available seat capacity and prevents duplicate registrations in the EBS-backed database, and stores any uploaded CV in private S3.
  4. When the student requests an event poster or latest rulebook version, the application verifies authorization and returns a short-lived S3 presigned URL.
- **Expected Outcome:** Seat counts stay consistent with zero overbooking; protected binaries are served directly via authorized presigned HTTPS URLs without exposing the S3 bucket publicly (`R4`, `R5`, `T4`).

---

## 6. Cloud, Privacy & Academic Constraints

1. **AWS Academy Learner Lab Guardrails:** Deploy exclusively in `us-east-1` or `us-west-2`; attach pre-provisioned `LabInstanceProfile` (`LabRole`) with zero custom IAM creation; zero NAT Gateways or unassociated Elastic IPs; parameterize ephemeral public IPv4 endpoints for 4-hour session stop/start resets.
2. **100% Synthetic-Data-Only Policy:** All accounts (`student1@example.test`, `organizer1@example.test`), event records, CVs, posters, and CSV exports MUST be synthetic—zero real student PII in code, fixtures, screenshots, or logs.
3. **Public Repository Security:** Zero secrets, `.env` files, `.pem` keys, AWS credentials, or `CSE363_*.pdf` course handouts in Git; CI `gitleaks` scanning enforced on every PR.
4. **Milestone Schedule & Academic Integrity:** M1 Proposal (`2026-12-05`), M2 Technical Checkpoint (`~2026-12-19`), M3 Final Core Submission (`~2026-12-26`); all meaningful AI assistance declared in `docs/08-report/AI_DECLARATION.md` and zero fabricated evidence.

---

## 7. Success Metrics

| Metric | Definition | Verification Reference |
| :--- | :--- | :--- |
| **Core Workflow Completion** | Both Organizer and Student workflows execute end-to-end over HTTPS with accurate capacity enforcement | `T1`, `T2` |
| **Storage Durability & Backup** | Relational records survive container/EC2 restarts (EBS); snapshot/restore verified; S3 versioning & presigned access work with Block Public Access ON | `T3`, `T4`, `T5` |
| **Network & Secret Security** | HTTPS active, DB port private (`sg-db` accepts only `sg-app`), zero static AWS keys, zero `gitleaks` findings | `T1`, `T6`, CI workflow |
| **Operational Resilience** | Container/service recovery after simulated failure and 4-hour lab restart completes cleanly | `T8`, Runbook |
| **Cost Control & Teardown** | Stay within `<= $10` budget (`$6.88` est.), zero NAT GW/EIPs, verified post-demo teardown leaving zero billable resources | `T7`, `COST_ESTIMATE.md` |
