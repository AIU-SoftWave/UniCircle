# CSE363 Project Proposal — UniCircle (Student Activity Hub)

**Course:** Alamein International University (AIU) — CSE363 Cloud Computing · **Team:** `AIU-SoftWave` · **Milestone:** M1 (Due: **Sat 2026-12-05**)  
**Repo:** `https://github.com/AIU-SoftWave/UniCircle` · **Cloud:** AWS Academy Learner Lab (`us-east-1` / `us-west-2`)

## 1. Problem Statement

Campus student families (Sports, Job Fairs, Hackathons, tech/cultural clubs) currently coordinate events across fragmented chat groups, ad-hoc spreadsheets, and personal file links. Students miss deadlines, organizers lose track of seat capacities, and revised files (e.g., hackathon rulebooks `v1 → v2`) circulate as conflicting copies. **UniCircle** provides a centralized, HTTPS-accessible multi-tier cloud hub on AWS Academy Learner Lab that unifies family discovery, capacity-checked registration, and versioned, access-controlled asset sharing using **100% synthetic data** (zero real student PII).

## 2. Intended Users

| User Role | Primary Goals | Key Permissions (100% Synthetic Data) |
| :--- | :--- | :--- |
| **Student** | Discover families/events, register or cancel, download authorized posters/rulebooks, or upload a synthetic Job Fair CV. | Read active listings; manage own registrations; request short-lived S3 presigned URLs (`student1@example.test`). |
| **Family Organizer / Admin** | Publish/update family activities, manage versioned posters/rulebooks, track seat capacity, and export attendee rosters. | CRUD activities in managed families; upload versioned S3 objects (`v1 → v2`); view rosters and generate protected CSV exports. |

## 3. Core Workflows, Storage Split & IAM Rationale

- **Workflow 1 — Activity Posting & Asset Versioning (Organizer):** (1) Organizer signs in over HTTPS and creates/updates an activity (family, schedule, venue, capacity). (2) App validates input and writes structured records + file metadata to the EBS-backed database (`R4`, `T3`). (3) Organizer uploads a poster or revised document (`v1 → v2`) to private versioned S3 via `LabInstanceProfile` (`R5`, `T4`).
- **Workflow 2 — Discovery, Registration & Protected File Access (Student):** (1) Student filters campus activities and registers (optionally attaching a synthetic Job Fair CV). (2) App enforces capacity/uniqueness rules, commits the registration to EBS, and stores any CV in private S3. (3) For protected assets (posters, rulebooks, CSV exports), the app verifies authorization and issues a short-lived S3 presigned URL with Block Public Access ON (`R5`, `T4`).
- **Storage & IAM Split:** **Amazon EBS** (`gp3` mounted at `/mnt/db-data`) persists UniCircle's relational database across container restarts and EC2 stop/start cycles, supporting snapshot/restore (`R4`, `T5`). **Amazon S3** stores binary objects (posters, versioned rulebooks, synthetic CVs, CSV exports) privately with Block Public Access, Versioning, SSE, and presigned URLs (`R5`, `T4`). **IAM `LabInstanceProfile`** (`LabRole`) grants EC2 access to S3/AWS APIs with zero hardcoded keys or custom IAM roles (`R3`).
- **Optional M4 Bonus — AI Agent & Remote MCP (10 Marks):** After Core M3, an authenticated remote Streamable HTTP MCP server (`/mcp` over HTTPS) will expose **3+ scoped read/write tools** (list/search activities, register/cancel, create/update activity) calling the **Application HTTP API exclusively**—never direct DB access—with per-user Bearer auth and strict input validation (deferred to `ADR-005`).

## 4. Initial Cloud Architecture & Containerized Deployment

<p align="center"><a href="https://github.com/AIU-SoftWave/UniCircle/blob/main/docs/05-diagrams/architecture-initial.png" style="border-bottom: none;"><img src="../05-diagrams/architecture-initial.png" alt="Initial Cloud Architecture" style="max-height: 98mm;" /></a></p>

*Figure 1: High-Level C4-Deployment architecture on AWS Academy Learner Lab (2-EC2 isolation + optional M4 `/mcp` bonus, EBS `/mnt/db-data`, and private versioned S3 via `LabInstanceProfile`). View full-resolution diagrams: [Core HLD (without bonus)](../05-diagrams/architecture-hld-core.png) · [Full HLD (with 2-EC2 & M4 bonus)](../05-diagrams/architecture-hld-bonus.png) · [M2/M3 Detailed Network LLD](../05-diagrams/architecture-detailed-m2.png).*

### 4.1 Containerized Deployment Plan (Docker & Compose)

- **App Host — EC2 #1 (Public Subnet, `compose.yaml`):** Runs the **Reverse Proxy** (sole public entry point on HTTPS `443`; port `80` redirects to HTTPS, routing web/API to App and `/mcp` to MCP), the **Application** container (custom `Dockerfile`, S3 via `LabInstanceProfile`), and the optional **M4 MCP Server** on an isolated internal network calling the App HTTP API only.
- **DB Host — EC2 #2 (Private Subnet, No Public IP):** Runs the **Database** container bound only to the host's private IP; `sg-db` allows traffic solely from `sg-app`. With no NAT Gateway, images are delivered offline (`docker save` → S3 gateway VPC endpoint → `docker load`) or via pre-built AMI, with data bind-mounted to EBS (`/mnt/db-data`).
- **Hardening, Ops & Fallback:** Every service defines `healthcheck` and `restart: unless-stopped`; secrets stay in untracked `.env` (`.env.example` in Git); planned **multi-stage build** + **non-root user** with before/after image size metrics (`R6`); fast `docker compose up -d` recovery after 4h lab resets. **Fallback:** if the private DB host is blocked in the lab, the DB container moves onto EC2 #1's internal Compose network (single-EC2 core design).

## 5. Preliminary AWS Cost & Risk Table

*[Estimated] 80 runtime hours/host and 1.5 months storage in `us-east-1` or `us-west-2` ([detailed estimate & AWS Pricing Calculator](../06-operations/COST_ESTIMATE.md)).*

| Item | Configuration / Trigger | Estimate / Impact | Guardrail / Mitigation |
| :--- | :--- | :--- | :--- |
| **EC2 + Public IPv4** | `t3.small` app + private `t3.micro` DB | \$2.90 total (~\$0.15 / 4h session) | Stop hosts after work; use T3 Standard credits. |
| **EBS gp3 + Snapshots** | 2 × 8 GiB root + 10 GiB data | \$3.91 incl. DB snapshots | Delete temp T5 restore volumes & unattached volumes at teardown. |
| **S3 Standard** | 1 private versioned bucket | \$0.08 storage & requests | Keep bucket private; empty all versions/delete markers at teardown. |
| **Hidden Charges** | NAT Gateway & Elastic IPs | \$0 (neither provisioned) | Never provision NAT GW or EIPs; audit both allowed regions at teardown. |
| **4-Hour Lab Reset** | Session end / EC2 stop-start | Downtime, new IPv4, expired CLI creds | Verify Compose health, refresh IPv4/DNS, renew local CLI creds. |
| **Secret Exposure** | Public GitHub repository | High security impact | `.gitignore`, `gitleaks` CI, synthetic data only, redacted evidence. |

**Total [estimated]:** **\$6.88** (2-EC2 design) or **\$5.09** (single-EC2 fallback), before optional CloudWatch Logs.

## 6. Team Responsibilities (6 Students)

| # | GitHub Handle | CSE363 Lead Area | Primary Proposal & Project Responsibilities |
| :---: | :--- | :--- | :--- |
| 1 | `@AbooSalh` | **1. Solution Architect / Researcher** *(Leader)* | Problem framing, ADRs, architecture PNG diagrams, integration review |
| 2 | `@Omaral-Mukhtar` | **2. AWS Compute & Networking** | EC2, AMI/sizing, custom VPC/subnets, routing, security groups |
| 3 | `@Slim-Hady` | **3. Identity & Storage** | IAM `LabInstanceProfile` matrix, EBS mount/snapshot, S3 versioning & presigned URLs |
| 4 | `@yomnaElmenawy` | **4. Docker & Deployment** | Dockerfile(s), Compose, networking, persistence, image/runtime optimizations |
| 5 | `@muhammedhanii` | **5. Automation & Cost** | AWS CLI scripts, monitoring, cost table, cleanup checklist, failure recovery |
| 6 | `@Sondous-Adel` | **6. Testing & Documentation** | SRS, T1–T8 verification suite, README, final report, contribution & AI logs |
