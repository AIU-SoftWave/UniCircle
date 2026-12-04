# CSE363 Project Proposal — UniCircle (Student Activity Hub)

- **University / Course:** Alamein International University (AIU) — CSE363 Cloud Computing
- **Team / Organization:** `AIU-SoftWave`
- **Milestone:** M1 — Project Proposal (Due: **Sat 2026-12-05**)
- **Repository:** `https://github.com/AIU-SoftWave/UniCircle`
- **Cloud Environment:** AWS Academy Learner Lab (`us-east-1` / `us-west-2`)

---

## 1. Problem Statement

Campus student families—spanning Sports, Job Fairs, Hackathons, and technical or cultural clubs—currently coordinate events across fragmented chat groups, ad-hoc spreadsheets, and personal file-sharing links. Because announcements, registration lists, and updated documents are scattered across disconnected channels, students routinely miss registration deadlines, organizers lose track of seat capacities and attendance, and revised files (such as hackathon rulebooks updated from `v1` to `v2`) circulate as conflicting copies. **UniCircle** solves this by providing a centralized, HTTPS-accessible multi-tier cloud web hub hosted on AWS Academy Learner Lab that unifies student-family discovery, capacity-checked event registration, and versioned, access-controlled asset sharing. To maintain strict privacy and reproducibility, all accounts, registrations, and uploaded files use **100% synthetic data** with zero real student PII.

---

## 2. Intended Users

| User Role | Primary Goals | Key Permissions (100% Synthetic Data) |
| :--- | :--- | :--- |
| **Student** | Discover student families and upcoming campus activities, register or cancel participation, and download authorized event posters/rulebooks or upload a synthetic Job Fair CV. | Read active family/activity listings; create/cancel own registrations; request short-lived presigned URLs for authorized S3 assets (synthetic accounts only, e.g., `student1@example.test`). |
| **Family Organizer / Admin** | Publish and update student-family activities, manage versioned event documents and posters, monitor registration capacity, and export attendee rosters. | Create/edit/archive activities within managed families; upload versioned S3 objects (`v1 → v2`); view family registration summaries and generate protected attendee CSV exports. |

---

## 3. Core Workflows & Cloud Storage Justification (EBS vs. S3)

### Workflow 1: Activity Posting & Asset Versioning (Family Organizer / Admin)
1. An authenticated Family Organizer signs in over HTTPS and creates or updates an activity record (student family, title, schedule, venue, and seat capacity) via the web interface.
2. The application service validates all fields and commits the structured activity and file-metadata records to the EBS-backed database container so state survives container recreation and EC2 restarts (`R4`, `T3`).
3. The organizer uploads an event poster or revised document (e.g., hackathon rulebook `v1 → v2`), which the application stores as a versioned object in a private Amazon S3 bucket using the EC2 `LabInstanceProfile` (`R5`, `T4`).

### Workflow 2: Discovery, Registration & Protected File Access (Student)
1. An authenticated Student browses or filters upcoming activities across campus student families and submits a registration request (optionally attaching a synthetic Job Fair CV).
2. The application enforces capacity limits and duplicate-registration checks, persists the registration transaction in the EBS-backed database, and stores any attached binary object in private S3.
3. When a Student or Organizer requests a protected asset (poster, latest rulebook version, or attendee CSV export), the application verifies role/ownership authorization and returns a short-lived S3 presigned URL while keeping S3 Block Public Access enabled (`R5`, `T4`).

### Storage Split Justification & Optional M4 Bonus Intent
<!-- Issue #4 (@Slim-Hady): expand EBS/S3/IAM LabInstanceProfile rationale as needed -->
- **Amazon EBS (Block Storage):** Stores stateful relational/transactional database files (users, student families, activities, registrations, file metadata) mounted into the database container so structured records survive container and EC2 instance restarts and support snapshot/restore (`R4`, `T3`, `T5`).
- **Amazon S3 (Object Storage):** Stores unstructured binary objects (event posters, versioned hackathon rulebooks, synthetic Job Fair CVs, and attendee CSV exports) decoupled from the EC2 filesystem with Block Public Access ON, Versioning ON, and presigned URL access (`R5`, `T4`).
- **Optional M4 Bonus — AI Agent & Remote MCP (10 Marks):** If pursued after Core M3 completion, UniCircle will expose an authenticated remote MCP server over HTTPS providing **3+ scoped read/write tools** (e.g., list/search activities, register/cancel participation, publish/update activity) that invoke the **Application HTTP API exclusively**—never direct database access—enforcing per-user Bearer token authorization and strict input validation (technology and protocol details deferred to **`ADR-005`**).

---

## 4. Initial Cloud Architecture

<!-- Issue #3 (@Omaral-Mukhtar): render docs/05-diagrams/aws-architecture-v1.png via cloud-diagrams skill -->
![Initial Cloud Architecture](../05-diagrams/aws-architecture-v1.png)

*Caption: High-level containerized deployment on AWS Academy Learner Lab EC2 inside a custom VPC (reverse proxy with HTTPS/TLS, application service, EBS-backed database container on an isolated internal network, and private Amazon S3 bucket accessed via `LabInstanceProfile`). Technology stack choices remain stack-agnostic until finalized in Week 12 ADRs (`docs/04-adr/`).*

<!-- Issue #5 (@yomnaElmenawy): add concise multi-container Docker Compose & reproducible deployment summary -->

---

## 5. Preliminary AWS Cost & Risk Table

<!-- Issue #6 (@muhammedhanii): refine preliminary AWS Pricing Calculator estimates from docs/06-operations/COST_ESTIMATE.md -->
| AWS Resource / Risk Item | Planned Configuration (Learner Lab Safe) | Estimated Cost / Impact | Mitigation & Guardrail |
| :--- | :--- | :--- | :--- |
| **EC2 Compute** | Single small instance (`t3.micro` / `t3.small`) in `us-east-1` | Low hourly credit usage | Stop instance between dev/test sessions; teardown after grading |
| **EBS Volume** | Single gp3 volume (e.g., 8–20 GB) for OS + DB persistence | Minimal monthly credit | Reuse volume; delete unattached volumes on teardown |
| **S3 Bucket** | Single private bucket in `us-east-1` with synthetic files only | Pennies / negligible | Enforce small file size limits; empty bucket on teardown |
| **Networking / EIPs** | Custom VPC (public + private subnet, no NAT GW), strict Security Groups | $0 extra networking | **No NAT Gateway**, **no unassociated Elastic IPs** |
| **4-Hour Lab Session Reset** | Temporary AWS STS session credentials expire every ~4h | Operational interruption | Use `LabInstanceProfile` on EC2; never hardcode STS keys; document restart recovery |
| **Secret Exposure Risk** | Public GitHub repository | High security impact | `.gitignore`, `gitleaks` CI check, synthetic data only, redacted evidence |

---

## 6. Team Responsibilities (6 Students)

| # | GitHub Handle | CSE363 Lead Area | Primary Proposal & Project Responsibilities |
| :---: | :--- | :--- | :--- |
| 1 | `@AbooSalh` | **1. Solution Architect / Researcher** *(Leader)* | Problem framing, ADRs, architecture PNG diagrams, integration review |
| 2 | `@Omaral-Mukhtar` | **2. AWS Compute & Networking** | EC2, AMI/sizing, custom VPC/subnets, routing, security groups |
| 3 | `@Slim-Hady` | **3. Identity & Storage** | IAM `LabInstanceProfile` matrix, EBS mount/snapshot, S3 versioning & presigned URLs |
| 4 | `@yomnaElmenawy` | **4. Docker & Deployment** | Dockerfile(s), Compose, networking, persistence, image/runtime optimizations |
| 5 | `@muhammedhanii` | **5. Automation & Cost** | AWS CLI scripts, monitoring, cost table, cleanup checklist, failure recovery |
| 6 | `@Sondous-Adel` | **6. Testing & Documentation** | SRS, T1–T8 verification suite, README, final report, contribution & AI logs |
