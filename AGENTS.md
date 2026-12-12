# AGENTS.md — Universal Agent Instructions (CSE363 Cloud Computing Project)

This repository uses an agent-first engineering workflow for the **CSE363 Cloud Computing** course project. Every AI coding assistant (Claude Code, Gemini / Antigravity, Codex, Copilot, etc.) and human contributor MUST follow the policies, invariants, and routing rules below.

---

## 1. Project Mission & Grading Rubric

The project delivers a cloud-hosted, containerized, secure, observable, and reproducible multi-tier application deployed on **AWS Academy Learner Lab**, plus an optional **Bonus Remote MCP + AI Agent** extension.

### Core Project (20 Marks)
Implementation must satisfy **R1–R8** and pass all mandatory verification tests **T1–T8** with reproducible, redacted evidence:

| Requirement | Scope |
| --- | --- |
| **R1** | EC2: cloud compute and application delivery (Linux EC2, reachable endpoint, documented AMI/type/Region/AZ/bootstrap, necessary inbound ports only) |
| **R2** | VPC & network isolation (custom VPC, public/private subnets, route tables, IGW, no NAT Gateway, private DB path) |
| **R3** | IAM & access control (permission matrix, `LabInstanceProfile` / `LabRole`, least privilege, allowed/denied evidence, zero committed secrets) |
| **R4** | EBS: persistent block storage and recovery (dedicated volume at `/mnt/db-data`, container/EC2 restart persistence, snapshot/restore) |
| **R5** | S3: object storage, versioning and protected sharing (private versioned bucket, SSE, Block Public Access, presigned URLs, `LabInstanceProfile`) |
| **R6** | Docker: complete multi-container solution (student Dockerfile, `compose.yaml`, two+ services, health checks, restart policy, image/runtime improvements) |
| **R7** | AWS CLI and repeatable operations (AWS CLI v2, **3+ operations across 2+ AWS services**, reusable script, safe error handling, zero credentials) |
| **R8** | Operations, reliability and cost awareness (metrics/logs/health, failure diagnosis/recovery, cost table, hidden charges, tested teardown) |

**Mandatory Verification Tests (T1–T8):** Every test must be executed against the real environment and logged with timestamps, commands, expected vs. actual outcomes, and redacted output (see `cse363-verification-evidence` skill).

### Bonus Project (10 Marks)
- **Remote MCP Server:** Exposes scoped, authenticated tools backed exclusively by the Application HTTP API (never direct DB access).
- **AI Agent Integration:** Autonomous or interactive agent client consuming the Remote MCP Server to perform real application workflows.
- **Claude Code / Codex Client Demonstration:** End-to-end verified connection and tool invocation from Claude Code and/or Codex MCP clients, validated against the **4-part Bonus Verification Checklist**.

### Deliverable Constraints
- **Project Proposal:** 1–2 pages (exported via `pdf-exporter` / `docx-exporter`).
- **Technical Report:** 5–10 pages (exported via `pdf-exporter` / `docx-exporter`).
- **Presentation Deck:** Exported via `pptx-exporter`.
- **Architecture & Cloud Diagrams:** Strictly **PNG-only** (rendered via `uml-architecture-diagrams` or `cloud-diagrams`, each `< 4096px`).
- **ADRs:** Stored in `docs/04-adr/`, strictly `<= 1 page` each, using the 7-field CSE363 table.

---

## 2. ADR-First Stack Policy (100% Stack-Agnostic)

> **CRITICAL INVARIANT:** This repository does **NOT** assume any undecided technology stack. Do **NOT** hardcode or silently adopt an application backend language/framework, frontend framework, database engine, reverse proxy, MCP server language/SDK, AI agent framework, or observability tool.

1. Before writing application, proxy, database, or MCP implementation code, check `docs/04-adr/` to verify which technologies have been formally approved.
2. Any undecided technology choice **MUST** be proposed, compared against viable alternatives, and approved via an **ADR in `docs/04-adr/`** first (use the `cse363-adr-writer` skill).
3. Only after an ADR reaches `Accepted` status may implementation files introduce that technology.
4. Keep documentation templates, scripts, and CI tooling stack-agnostic unless bound to an accepted ADR.

---

## 3. AWS Academy Learner Lab Rules

All cloud architecture, IaC/CLI scripts, and runbooks MUST obey `.agents/rules/aws-learner-lab-guardrails.md`:

- **Allowed Regions Only:** Deploy exclusively in `us-east-1` or `us-west-2`.
- **No IAM Creation:** AWS Academy Learner Lab forbids creating IAM users, roles, or custom policies. Always attach the pre-provisioned **`LabInstanceProfile`** (`LabRole`) to EC2 instances for S3 and AWS API access.
- **No NAT Gateways or Paid Managed Services:** Never provision NAT Gateways, paid managed clusters (EKS, Multi-AZ RDS, ElastiCache), or idle unassociated Elastic IPs that drain Learner Lab credits. Use Learner Lab-safe primitives (VPC, IGW, Security Groups, EC2, EBS, S3, CloudWatch within free/low-cost limits).
- **4-Hour Session & Ephemeral Public IP:** Learner Lab sessions stop automatically after ~4 hours, and EC2 stop/start cycles reassign the instance's public IPv4 address. Never hardcode ephemeral public IPs in code, compose files, or docs—parameterize endpoints and use the `cse363-aws-ops` IP refresh workflow after every lab restart.

---

## 4. Core & Bonus Security Invariants

Agents MUST enforce these non-negotiable security controls at all times (see `.agents/rules/docker-compose-standards.md` and `.agents/rules/mcp-security-standards.md`):

1. **Database Port Never Published:** The database service port MUST NEVER be published to the host (`0.0.0.0`) or open to the Internet in Compose files or AWS Security Groups. Keep database traffic strictly on an internal Docker network and/or isolated private tier. Only exception: in the two-EC2 topology, the DB host's Compose file may publish the DB port bound to that host's private VPC IPv4 (`${DB_BIND_IP}`, never `0.0.0.0`), reachable only from `sg-app` — see rule 1 in `.agents/rules/docker-compose-standards.md`.
2. **MCP Calls App API Only (Never DB Directly):** The Bonus Remote MCP Server MUST interact exclusively with the Application HTTP API. Direct database connections, shared DB credentials, or ORM imports inside the MCP service are strictly forbidden.
3. **Per-User Auth & Input Validation on MCP:** Every Remote MCP request must authenticate and authorize the acting user (no shared admin bypass), validate all inputs strictly (schema, bounds, allowlists), and treat all external/tool outputs and model-generated arguments as untrusted input.
4. **Zero Secrets in Git:** Never commit AWS credentials (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`), `.pem` SSH keys, `.env` files containing real secrets, bearer tokens, passwords, or API keys. Commit `.env.example` with placeholder values only.
5. **Privacy & Synthetic Data Only:** Never include real personal data, real student PII, or personal email addresses anywhere in code, fixtures, docs, commit examples, or screenshots. Use synthetic placeholder data (`user1@example.test`, synthetic IDs) only.

---

## 5. GitHub (`gh`) Workflow Conventions

- **Branch Naming:** Always branch off `main` using `<type>/<issue-id>-<short-slug>`:
  - `feat/12-s3-presigned-upload`
  - `fix/18-healthcheck-timeout`
  - `docs/05-adr-database-selection`
  - `infra/09-vpc-cli-provisioning`
  - `chore/02-ci-lint-setup`
- **Conventional Commits:** `<type>(<scope>): <imperative summary>`
  - Allowed types: `feat`, `fix`, `docs`, `infra`, `test`, `refactor`, `ci`, `chore`.
- **Issue & PR Linking:**
  - Every non-trivial change starts from a tracked GitHub Issue.
  - PR bodies MUST use the repository PR template and include `Closes #<issue-number>` (or `Refs #<issue-number>`).
  - Never push directly to `main`.
- **Standard Labels:**
  - Areas: `area:architecture`, `area:aws-network`, `area:iam-storage`, `area:docker`, `area:automation-cost`, `area:qa-docs`, `area:app`, `area:bonus-mcp`
  - Requirements & Verification: `req:R1-ec2` .. `req:R8-ops-cost`, `verify:T1-T8`
  - The live requirement labels use the same numbering as the official CSE363 specification and the Section 1 table (`req:R1-ec2` = R1 EC2, `req:R2-vpc` = R2 VPC, `req:R3-iam` = R3 IAM, etc.). If a label or older document conflicts, the official `CSE363_Cloud_Computing_Project_Updated.pdf` §5 and the Section 1 table take precedence.
  - Type & Priority: `type:docs`, `type:adr`, `type:diagram`, `type:infra`, `type:feature`, `type:test`, `priority:P0-blocker`, `priority:P1-core`, `priority:P2-bonus`
- **Standard Milestones:** `M0: Repo Bootstrap & Team Onboarding`, `M1: Milestone A — Proposal & Architecture Approval`, `M2: Milestone B — Technical Checkpoint`, `M3: Milestone C — Core Final Submission & T1-T8`, `M4: Bonus — AI Agent & Remote MCP Integration`.
- **Native Issue Dependencies (`blocked_by`):** Whenever an issue depends on another issue (e.g., compilation blocked by section PRs, implementation blocked by an ADR, or verification blocked by deployment), **MUST** link them using GitHub's native Issue Dependencies API so blockers display in Issues and Project V2:
  ```bash
  BLOCKER_ID=$(gh api repos/AIU-SoftWave/UniCircle/issues/<blocker-num> --jq '.id')
  gh api --method POST repos/AIU-SoftWave/UniCircle/issues/<blocked-num>/dependencies/blocked_by -F "issue_id=${BLOCKER_ID}"
  ```
- **CLI Usage:** Prefer `gh issue`, `gh pr`, `gh api`, and `gh run` for inspecting issues, linking dependencies, opening PRs, and reviewing CI checks.

---

## 6. Skills & Scripts Routing Table

All exporters, diagram renderers, and CSE363 operational workflows live as skills under `.agents/skills/`. Always read a skill's `SKILL.md` before invoking its scripts or following its procedure.

| Skill | Purpose | Skill Definition | Executable Scripts |
| --- | --- | --- | --- |
| `pdf-exporter` | Export Markdown deliverables (Proposal, Report, ADRs) to PDF | `.agents/skills/pdf-exporter/SKILL.md` | `.agents/skills/pdf-exporter/scripts/export_pdf.sh` |
| `pptx-exporter` | Build & export presentation slides to PPTX | `.agents/skills/pptx-exporter/SKILL.md` | `.agents/skills/pptx-exporter/scripts/export_pptx.sh`<br>`.agents/skills/pptx-exporter/scripts/build_deck.py` |
| `docx-exporter` | Export Markdown deliverables or bundles to DOCX | `.agents/skills/docx-exporter/SKILL.md` | `.agents/skills/docx-exporter/scripts/export_docx.sh`<br>`.agents/skills/docx-exporter/scripts/export_bundle.sh` |
| `uml-architecture-diagrams` | **Strictly** 4-level UML 2.x software architecture diagrams (L0 Context, L1 Container, L2 Component, L3 Class) — **PNG-only** | `.agents/skills/uml-architecture-diagrams/SKILL.md` | `.agents/skills/uml-architecture-diagrams/scripts/render_png.sh` |
| `cloud-diagrams` | AWS cloud infrastructure, VPC/network boundaries (CSE363 Figure 1), deployment, sequence & ERD diagrams — **PNG-only** | `.agents/skills/cloud-diagrams/SKILL.md` | `.agents/skills/cloud-diagrams/scripts/render_png.sh` |
| `cse363-adr-writer` | Draft & review `<= 1 page` 7-field ADRs in `docs/04-adr/` with `measured`/`estimated`/`opinion` evidence tags | `.agents/skills/cse363-adr-writer/SKILL.md` | *(Workflow skill)* |
| `cse363-verification-evidence` | Execute & log redacted T1–T8 Core tests and 4-part Bonus verification evidence | `.agents/skills/cse363-verification-evidence/SKILL.md` | *(Workflow skill)* |
| `cse363-aws-ops` | Safe AWS CLI v2 scripting (R7), Learner Lab IP refresh, EBS snapshot/restore (R4/T5), and tested teardown (R8) | `.agents/skills/cse363-aws-ops/SKILL.md` | *(Workflow skill)* |
| `cse363-contribution-logger` | Summarize Git commits & merged PRs per contributor into Markdown for `docs/08-report/CONTRIBUTION_LOG.md` | `.agents/skills/cse363-contribution-logger/SKILL.md` | `.agents/skills/cse363-contribution-logger/scripts/update_contribution_log.sh` |

### Diagram Routing Rule (PNG-Only)
- Use **`uml-architecture-diagrams`** strictly for software architecture views (Level 0 System Context, Level 1 Container, Level 2 Component, Level 3 Class).
- Use **`cloud-diagrams`** for AWS VPC/subnet/security-group topologies, deployment diagrams, sequence diagrams, and ERDs.
- Both skills export **PNG only** (`plantuml -tpng`, modern PlantUML `1.2023+`, preferring `~/.local/bin/plantuml`) and validate that image dimensions remain `< 4096px`. Never commit SVG-only substitutes where PNG is required.

---

## 7. Specialist Agent Personas & Scoped Rules

### Specialist Personas (`.agents/agents/`)
Delegate or adopt these review personas at milestone gates and before merging PRs:

| Persona | Path | Responsibility |
| --- | --- | --- |
| **Architecture & ADR Reviewer** | `.agents/agents/architecture-adr-reviewer.md` | Audits BRD/SRS alignment, 7-field ADR quality (`<= 1 page`, evidence tags), stack-agnostic discipline, and PNG architecture/cloud diagrams |
| **Cloud Security Reviewer** | `.agents/agents/cloud-security-reviewer.md` | Audits R1–R6 compute, network, IAM, storage and container security, AWS Academy Learner Lab compliance, zero-secrets hygiene, and Bonus MCP per-user auth & input validation |
| **QA & Evidence Verifier** | `.agents/agents/qa-evidence-verifier.md` | Audits T1–T8 + Bonus evidence completeness, reproducibility, secret redaction, and Proposal (1–2p) / Report (5–10p) page limits |

### Scoped Guardrail Rules (`.agents/rules/`)
- `.agents/rules/aws-learner-lab-guardrails.md` — AWS region, `LabInstanceProfile`, cost-free services, and 4h session IP lifecycle constraints.
- `.agents/rules/docker-compose-standards.md` — Container security, non-published DB ports, health checks, pinned tags, resource & restart policies.
- `.agents/rules/mcp-security-standards.md` — Remote MCP API-only boundary, per-user auth, input validation, untrusted tool output handling, and audit logging.

---

## 8. Academic Integrity & AI-Assistance Declaration

1. **Mandatory Disclosure:** All meaningful AI assistance (code generation, architecture review, diagram drafting, report editing, script authoring) MUST be recorded transparently in `docs/08-report/AI_DECLARATION.md` with the tool/model used, scope of work, and human verification steps taken.
2. **Zero Fabrication Rule:** NEVER fabricate, simulate, or extrapolate terminal outputs, AWS CLI JSON responses, T1–T8 test logs, Bonus MCP execution traces, screenshots, latency/cost measurements, or contributor statistics.
3. **Honest Evidence Labeling:** Whenever citing figures in ADRs or reports, explicitly label each claim as `measured` (observed from a real run with logged evidence), `estimated` (calculated or projected), or `opinion` (qualitative engineering judgment). If a check could not be run, state that clearly and leave it unverified.
