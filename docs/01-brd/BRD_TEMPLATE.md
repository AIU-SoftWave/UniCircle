# Business Requirements Document (BRD) — [Project Name TBD]

> **Template Instructions:** Copy to `docs/01-brd/BRD.md` for Milestone M2 (~2026-12-19). Keep this document stack-agnostic and focused on business value, stakeholders, workflows, and constraints.

- **Course:** AIU CSE363 Cloud Computing
- **Version:** `0.1-template`
- **Owner:** Area 1 (`@AbooSalh`) & Area 6 (*TBD via Issue #3*)
- **Linked Proposal:** `docs/00-proposal/PROPOSAL.md`

---

## 1. Executive Summary

*[Provide a concise summary of the business problem, proposed cloud-hosted solution, target campus/domain users, and alignment with CSE363 core (R1–R8) and optional M4 bonus goals.]*

---

## 2. Problem Statement & Business Objectives

### Current Pain Points
- *[Pain point 1]*
- *[Pain point 2]*
- *[Pain point 3]*

### Business Objectives
| ID | Objective | Measurable Target |
| :--- | :--- | :--- |
| **BO-01** | *[e.g., Centralize requests and status tracking]* | *[Target metric]* |
| **BO-02** | *[e.g., Ensure durable attachment storage and reliable cloud access]* | *[Target metric]* |
| **BO-03** | *[e.g., Operate safely within AWS Academy Learner Lab credit limits]* | *[Target metric]* |

---

## 3. Stakeholders

| Stakeholder Group | Role / Interest | Interaction Mode |
| :--- | :--- | :--- |
| **[End Users / Students]** | *[TBD]* | Web UI over HTTPS |
| **[Operators / Staff / Admins]** | *[TBD]* | Web UI / Management views over HTTPS |
| **[Course Instructors / Graders]** | Verify `R1–R8`, `T1–T8`, ADRs, logs, live demo | Live URL, GitHub repo, report & slides |
| **[Engineering Team (6 Students)]** | Design, build, deploy, test, and teardown | GitHub PR workflow & AWS Learner Lab |

---

## 4. Scope Definition

### In-Scope (MVP — Core 20 Marks)
- [ ] Core Workflow 1: *[TBD]*
- [ ] Core Workflow 2: *[TBD]*
- [ ] Role-appropriate access control using synthetic user accounts
- [ ] Persistent database records on EBS and uploaded attachments on S3
- [ ] Containerized local & AWS EC2 deployment behind HTTPS reverse proxy
- [ ] Health checks, structured logs, cost/teardown runbook, and `T1–T8` verification evidence

### Optional Scope (M4 Bonus — 10 Marks)
- [ ] Authenticated MCP server exposing selected workflows via the backend HTTP API (`ADR-005`)

### Out-of-Scope
- Production university SSO/LDAP integration or real student PII ingestion
- Multi-region active-active failover or paid AWS managed services unavailable/uneconomical in Learner Lab
- Payment processing or external SMS/email gateways

---

## 5. User Workflows

### Workflow 1: [Name]
- **Trigger:** *[TBD]*
- **Actor(s):** *[TBD]*
- **Steps:** *[Numbered business flow]*
- **Expected Outcome:** *[Data persisted in EBS / files stored in S3]*

### Workflow 2: [Name]
- **Trigger:** *[TBD]*
- **Actor(s):** *[TBD]*
- **Steps:** *[Numbered business flow]*
- **Expected Outcome:** *[State transition & audit visibility]*

---

## 6. Cloud & Academic Constraints

1. **AWS Academy Learner Lab:** Regions restricted to `us-east-1` / `us-west-2`, IAM restricted to `LabInstanceProfile`, 4-hour session resets, zero NAT Gateways or unused Elastic IPs.
2. **Privacy & Academic Integrity:** Strictly synthetic/dummy data; transparent contribution and AI usage logging.
3. **Schedule:** M1 Proposal (`2026-12-05`), M2 Checkpoint (`~2026-12-19`), M3 Final (`~2026-12-26`).
4. **Public Repository Security:** Zero secrets, keys, `.env` files, or `CSE363_*.pdf` handouts in git.

---

## 7. Success Metrics

| Metric | Definition | Verification Reference |
| :--- | :--- | :--- |
| **Core Workflow Completion** | Both primary workflows execute end-to-end over HTTPS | `T1`, `T2` |
| **Storage Durability** | Database state survives restart (EBS); files upload/download cleanly (S3) | `T3`, `T4` |
| **Security & Hygiene** | HTTPS active, DB port private, zero `gitleaks` findings | `T5`, CI workflow |
| **Resilience** | System recovers cleanly from simulated service/container failure | `T8` |
| **Cost Control** | Zero unassociated EIPs / NAT GW; verified post-demo teardown | `T7` / Teardown checklist |
