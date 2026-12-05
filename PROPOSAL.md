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

### Storage Split & IAM Rationale
- **Amazon EBS (Block Storage):** Stores UniCircle's relational database (users, student families, activities, registrations, and file metadata) on a dedicated `gp3` volume mounted at `/mnt/db-data`. This keeps data safe across container restarts and EC2 stop/start cycles, and supports backup and recovery through EBS snapshots and restore.
- **Amazon S3 (Object Storage):** Stores uploaded files—event posters, updated hackathon rulebooks (`v1 → v2`), synthetic Job Fair CVs, and attendee CSV exports—separately from the EC2 filesystem in a private bucket. Block Public Access, Versioning, and Server-Side Encryption stay enabled, and authorized users upload or download files only through short-lived Presigned URLs.
- **IAM (`LabInstanceProfile`):** Uses the pre-built AWS Academy `LabInstanceProfile` (`LabRole`) attached to EC2 so the application can access S3 and AWS services securely with zero hardcoded credentials and no custom IAM roles.
- **AI Agent & MCP (Bonus):** After finishing the core project, UniCircle can add an authenticated remote MCP server over HTTPS with **3+ scoped tools** (such as listing or searching activities, registering or canceling attendance, and creating or updating activities). It will call only the Application HTTP API—never the database directly—using per-user Bearer token authentication and strict input validation (details deferred to `ADR-005`).

---

## 4. Initial Cloud Architecture

> Export the diagram from PlantUML as **PNG** (`plantuml -tpng docs/05-diagrams/architecture-initial.puml`) and verify it renders cleanly below.

![Initial Cloud Architecture](../05-diagrams/architecture-initial.png)

*Caption: High-level containerized deployment on AWS Academy Learner Lab EC2 (reverse proxy with HTTPS/TLS, application service, EBS-backed database container, and Amazon S3 bucket accessed via `LabInstanceProfile`). Technology stack choices will be finalized in Week 12 ADRs (`docs/04-adr/`).*

### 4.1 Containerized Deployment Plan (Docker & Compose)

UniCircle follows the 2-EC2 topology in the architecture diagram, and every service runs as a container:

**App host — EC2 #1 (public subnet), one `compose.yaml`:**
- **Reverse proxy:** the only public entry point — HTTPS on 443 with a valid certificate for our domain (port 80 only redirects to HTTPS); it routes web/API traffic to the application and `/mcp` to the MCP server.
- **Application:** built from our own `Dockerfile` (web UI + HTTP API); it reaches S3 through the EC2 `LabInstanceProfile`, with no stored keys.
- **MCP server (M4 bonus):** a separate container on its own internal network, exposing one Streamable HTTP endpoint (`/mcp`) behind the proxy. It checks a per-user Bearer token on every request and calls the **application HTTP API only**, never the database. The in-app AI agent, Claude and Codex all connect to this same endpoint.

**DB host — EC2 #2 (private subnet, no public IP):**
- **Database:** runs as a container whose port is published only on the host's private IP; `sg-db` accepts it only from `sg-app`, so it is never reachable from the internet.
- **Offline images:** with no NAT Gateway, the image is delivered via `docker save` → S3 (gateway VPC endpoint) → `docker load`, or through a pre-built AMI.
- **Persistence:** database files are bind-mounted to the **EBS** volume attached to this host (`/mnt/db-data`), so data survives container recreation and EC2 stop/start (`R4`, `T3`).

**Common practices on both hosts:**
- **Reliability:** every service has a `healthcheck` and `restart: unless-stopped`; the application retries its database connection on startup.
- **Configuration & secrets:** database credentials and MCP tokens come from an untracked `.env`; the repo only contains `.env.example` with fake values.
- **Image quality:** we plan a **multi-stage build** and a **non-root user**, and will measure image size before and after (`R2`).
- **Fast redeploy:** after each 4-hour Learner Lab reset, each host restarts its stack from the repository with `docker compose up -d`.
- **Fallback:** if the private DB host cannot be provisioned in the lab, the database container moves into the app host's Compose stack on an internal network (the core single-EC2 design), so the core requirements never depend on the bonus.

The exact language, database engine and reverse proxy will be chosen in our Week 12 ADRs.


---
## 5. Preliminary AWS Cost & Risk Table

[Estimated] 80 runtime hours per host and 1.5 months of storage, in either `us-east-1` or `us-west-2`. See the [detailed estimate and AWS Pricing Calculator link](../06-operations/COST_ESTIMATE.md).

| Item | Configuration / trigger | Estimate or impact | Guardrail / mitigation |
| :--- | :--- | :--- | :--- |
| **EC2 + public IPv4** | `t3.small` app + private `t3.micro` DB | $2.90 total, about $0.15 per 4-hour session | Stop hosts after work. Use T3 Standard credits. |
| **EBS gp3 + snapshots** | 2 × 8 GiB root + 10 GiB data | $3.91 including DB snapshots | Delete temporary restore volumes and remove any unattached project volumes at teardown. |
| **S3 Standard** | One private versioned bucket | $0.08 for storage and requests | Keep the versioned bucket private. Remove all versions and delete markers at teardown. |
| **Hidden charges** | NAT Gateway and Elastic IPs | $0 with neither provisioned | Provision no NAT Gateway or Elastic IPs. Audit both allowed regions at teardown. |
| **4-hour lab reset** | Session end or EC2 stop/start | Downtime, stale public IPv4 and expired CLI credentials | Verify Compose health after start, refresh the app IPv4/DNS and renew temporary local CLI credentials. |
| **Secret Exposure Risk** | Public GitHub repository | High security impact | `.gitignore`, `gitleaks` CI check, synthetic data only, redacted evidence |

**Total [estimated]: $6.88 for 2 EC2 hosts or $5.09 for the single-EC2 fallback, before optional CloudWatch Logs.**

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
