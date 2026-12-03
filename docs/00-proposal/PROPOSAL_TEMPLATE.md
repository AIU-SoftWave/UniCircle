# CSE363 Project Proposal — UniCircle (Student Activity Hub)

> **Template Instructions (Remove before submission):** Copy this template to `docs/00-proposal/PROPOSAL.md`. Keep the final submitted proposal strictly **1–2 pages** when exported to PDF via `.agents/skills/pdf-exporter/scripts/export_pdf.sh`.

- **University / Course:** Alamein International University (AIU) — CSE363 Cloud Computing
- **Team / Organization:** `AIU-SoftWave`
- **Milestone:** M1 — Project Proposal (Due: **Sat 2026-12-05**)
- **Repository:** `https://github.com/AIU-SoftWave/UniCircle`
- **Cloud Environment:** AWS Academy Learner Lab (`us-east-1` / `us-west-2`)

---

## 1. Problem Statement

<!-- 3–5 concise sentences describing the real-world campus/domain problem, why existing manual workflows fail, and what measurable value this cloud web application delivers. -->
*[TBD — Populate after Issue #1 idea selection.]*

---

## 2. Intended Users

| User Role | Primary Goals | Key Permissions |
| :--- | :--- | :--- |
| **[Primary Role, e.g., Student / Requester]** | *[TBD]* | *[TBD]* |
| **[Secondary Role, e.g., Staff / Coordinator / Admin]** | *[TBD]* | *[TBD]* |

---

## 3. Core Workflows & Cloud Storage Justification (EBS vs. S3)

### Workflow 1: [Name of Primary End-to-End Workflow]
1. *[Step 1 — User action via HTTPS web interface]*
2. *[Step 2 — Application validation & persistent database write]*
3. *[Step 3 — File/media attachment uploaded or retrieved via object storage]*

### Workflow 2: [Name of Secondary End-to-End Workflow]
1. *[Step 1]*
2. *[Step 2]*
3. *[Step 3]*

### Storage Split Justification
- **Amazon EBS (Block Storage):** Stores stateful relational/transactional database files mounted into the database container so structured records survive container and EC2 instance restarts (`R4`, `T3`).
- **Amazon S3 (Object Storage):** Stores unstructured binary objects (images/documents uploaded during Workflows 1–2) decoupled from the EC2 filesystem for durability, scalability, and clean backup/access control (`R4`, `T4`).
- *(Optional M4 Bonus — 10 Marks):* If pursued after core completion, an authenticated MCP server will invoke the backend HTTP API (never the database directly) using per-user Bearer tokens (`ADR-005`).

---

## 4. Initial Cloud Architecture

> Export the diagram from PlantUML as **PNG** (`plantuml -tpng docs/05-diagrams/architecture-initial.puml`) and verify it renders cleanly below.

![Initial Cloud Architecture](../05-diagrams/architecture-initial.png)

*Caption: High-level containerized deployment on AWS Academy Learner Lab EC2 (reverse proxy with HTTPS/TLS, application service, EBS-backed database container, and Amazon S3 bucket accessed via `LabInstanceProfile`). Technology stack choices will be finalized in Week 12 ADRs (`docs/04-adr/`).*

---

## 5. Preliminary AWS Cost & Risk Table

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
