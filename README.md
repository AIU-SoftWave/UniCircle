# UniCircle — Student Activity Hub

> **Alamein International University (AIU) — CSE363 Cloud Computing Course Project**  
> **Organization:** [`AIU-SoftWave`](https://github.com/AIU-SoftWave) · **Repository:** [`UniCircle`](https://github.com/AIU-SoftWave/UniCircle)

[![CI Hygiene](https://img.shields.io/badge/CI-hygiene%20enabled-blue)](.github/workflows/ci-hygiene.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## Overview

**UniCircle** is a cloud-hosted **Student Activity Hub** built for the **CSE363 Cloud Computing** course project on **AWS Academy Learner Lab**. It centralizes campus **Student Families** (Sports, Job Fair, Hackathons, Tech/Cultural clubs), activity/event posting, student registrations, and protected document/poster sharing.

- **Core Project (20 Marks):** A containerized, cloud-hosted web application deployed on AWS EC2 inside a custom VPC with persistent block storage (EBS), versioned object storage (S3 + presigned URLs), IAM `LabInstanceProfile`, AWS CLI automation, cost/cleanup hygiene (**R1–R8**), and reproducible verification evidence (**T1–T8**).
- **Optional Bonus (10 Marks):** A remote **Streamable HTTP MCP Server** (over HTTPS:443, calling the Application HTTP API only) + in-app **AI Agent** + **Claude** & **Codex** client integration (**M4**).

> [!NOTE]
> **ADR-First Stack Status:** All application backend, frontend, database engine, reverse proxy, and optional MCP SDK technology choices remain intentionally stack-agnostic until formally decided in Architecture Decision Records (`docs/04-adr/`).

---

## 6-Student Team Roster (CSE363 Lead Areas)

| # | CSE363 Lead Area | GitHub Handle | Primary Responsibilities |
| :---: | :--- | :--- | :--- |
| **1** | **Solution Architect / Researcher** *(Team Leader)* | `@AbooSalh` | Problem framing, alternatives, ADRs, architecture PNG diagrams, repo governance, integration review |
| **2** | **AWS Compute & Networking** | `@Omaral-Mukhtar` | EC2, AMI/instance sizing, custom VPC/subnets, routing, security groups, T6 network boundaries |
| **3** | **Identity & Storage** | `@Slim-Hady` | IAM `LabInstanceProfile` matrix & denied-action test, EBS mount & snapshot/restore (T5), S3 versioning & presigned URLs (T4) |
| **4** | **Docker & Deployment** | `@yomnaElmenawy` | Dockerfile(s), Compose, container networking, persistence, 2 image/runtime improvements + measured comparison (R6, T2, T3) |
| **5** | **Automation & Cost** | `@muhammedhanii` | Reusable AWS CLI scripts (R7, T7), monitoring, AWS Pricing Calculator cost table, cleanup checklist (R8), T8 failure recovery |
| **6** | **Testing & Documentation** | `@Sondous-Adel` | SRS, T1–T8 verification suite & evidence, `README.md`, 5–10p Technical Report, `CONTRIBUTION_LOG.md`, `AI_DECLARATION.md` |

---

## Milestone Roadmap

| Milestone | Target Date | Scope & Primary Deliverables |
| :--- | :--- | :--- |
| **M0 — Repo & Kickoff Readiness** | **2026-12-03** | Governance, CI hygiene, issue/PR templates, idea matrix, team role assignment (Issues #1–#3) |
| **M1 — Project Proposal** | **Sat 2026-12-05** | 1–2 page Proposal (`docs/00-proposal/`), chosen idea, initial architecture PNG, preliminary AWS cost/risk table |
| **M2 — Mid-Project Checkpoint** | **~2026-12-19** | BRD, SRS, core ADRs (`docs/04-adr/`), containerized local stack, initial AWS EC2/EBS/S3 deployment, early tests |
| **M3 — Final Core Submission & Live Demo** | **~2026-12-26** | Full R1–R8 implementation, HTTPS, `T1`–`T8` verified evidence, final report, slides, contribution & AI logs, teardown runbook |
| **M4 — Optional AI Agent & MCP Bonus** | **Post-M3 / Parallel** | Authenticated MCP server calling backend HTTP API (`ADR-005`), Claude/Codex client integration, security verification |

---

## Repository Map

```text
.
├── .agents/                  # Agent instructions & packaged exporters (pdf, pptx, docx)
├── .github/                  # CODEOWNERS, PR & Issue templates, CI hygiene workflow
├── docs/
│   ├── 00-proposal/          # Idea decision matrix & Milestone 1 proposal
│   ├── 01-brd/               # Business Requirements Document
│   ├── 02-srs/               # Software Requirements Specification & traceability
│   ├── 04-adr/               # Architecture Decision Records (CSE363 Section 6 format)
│   ├── 05-diagrams/          # PlantUML sources (.puml) & PNG exports (.png)
│   ├── 07-verification/      # T1–T8 test records & redacted evidence
│   └── 08-report/            # Final report, CONTRIBUTION_LOG.md, AI_DECLARATION.md
├── infra/                    # (Planned — M2) AWS scripts, reverse proxy, TLS, Compose prod config
├── src/                      # (Planned — M2) Application source code & Dockerfiles
├── .editorconfig
├── .env.example              # Stack-agnostic environment template (never commit .env)
├── .gitattributes
├── .gitignore
├── CODE_OF_CONDUCT.md
├── CONTRIBUTING.md
├── LICENSE
├── README.md
└── SECURITY.md
```

---

## Quick Clone & Contributor Onboarding

```bash
git clone https://github.com/AIU-SoftWave/UniCircle.git
cd UniCircle
cp .env.example .env   # Fill local development values; NEVER commit .env
```

Before opening your first PR, read [`CONTRIBUTING.md`](CONTRIBUTING.md), [`SECURITY.md`](SECURITY.md), and [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md).

---

## Operational Runbooks (Populated Across Milestones)

> The sections below are required for final CSE363 grading and will be filled in as the corresponding milestones and ADRs are completed.

### Prerequisites
- **Status:** `TBD` — *Populated in **M2** after tech stack selection (`Issue #2` / `ADR-001`).*
- Expected contents: Required local runtimes, Docker Engine & Docker Compose versions, AWS CLI / Learner Lab setup, and verification tools.

### Local Startup
- **Status:** `TBD` — *Populated in **M2** once containerization and Compose definitions land (`req:R2`).*
- Expected contents: Single-command `docker compose up --build` workflow, environment configuration, seed data initialization, and local healthcheck URLs.

### AWS Deployment (AWS Academy Learner Lab)
- **Status:** `TBD` — *Populated in **M2–M3** (`req:R3`, `req:R4`, `req:R5`, `req:R6`).*
- Expected contents: `us-east-1` EC2 provisioning with `LabInstanceProfile`, EBS persistent volume mount, S3 bucket & lifecycle/access configuration, reverse proxy + HTTPS/TLS setup, and Security Group rules.

### Testing & Verification (`T1`–`T8`)
- **Status:** `TBD` — *Populated in **M2–M3** (`docs/07-verification/`).*
- Expected contents: Exact reproducible commands and links to pass/fail evidence records for tests **T1** through **T8** (functional flows, EBS persistence across restarts, S3 object upload/retrieval, HTTPS enforcement, resource/cost checks, and T8 failure/recovery simulation).

### Troubleshooting
- **Status:** `TBD` — *Populated in **M2–M3** as real deployment and Learner Lab issues are resolved.*
- Expected contents: Common pitfalls (4-hour Learner Lab token expiration, container healthcheck timeouts, EBS volume remounting, S3 permissions, TLS certificate renewal).

### Teardown & Cost Cleanup
- **Status:** `TBD` — *Populated in **M3** (`req:R7`).*
- Expected contents: Step-by-step commands to stop/terminate EC2 instances, empty/remove temporary S3 objects, detach/delete unused EBS volumes, verify zero Elastic IPs or paid extras remain, and confirm zero ongoing Learner Lab spend.

### Bonus: AI Agent & MCP Server Setup (Claude / Codex)
- **Status:** `TBD (Optional — 10 Marks)` — *Populated in **M4** (`ADR-005`).*
- Expected contents: Starting the authenticated MCP server, configuring per-user Bearer tokens (`MCP_AUTH_TOKENS_JSON`), connecting MCP-compatible AI clients (e.g., Claude Desktop / Codex CLI), example safe prompts, and security boundary test verification.
