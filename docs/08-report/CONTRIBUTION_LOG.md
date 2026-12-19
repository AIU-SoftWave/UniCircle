# Team Contribution Log

> **Academic Integrity Notice:** Every team member must keep this log accurate and up to date with each meaningful completed task, PR, document, deployment, or verification test. Link directly to GitHub Issues, Pull Requests, commits, or evidence files.

| Member         | GitHub Handle    | Lead Area              | Task                                                                                                                                               |    Date    | Issue/PR | Commit/Evidence                |
| :------------- | :--------------- | :--------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------- | :--------: | :------- | :----------------------------- |
| Ahmed Saleh | `@AbooSalh` | 1. Solution Architect / Researcher | Initialized Day-0 governance, drafted Proposal §§1–3 narrative & Optional M4 Bonus MCP intent, reviewed M1 PRs (#10–#14), and compiled/QA-verified final 2-page Milestone A Proposal PDF | 2026-12-05 | #2 / #9, #7 | `docs/00-proposal/PROPOSAL.md`, `dist/exports/PROPOSAL.pdf` |
| Yomna Elmenawy | `@yomnaElmenawy` | 4. Docker & Deployment | Wrote Proposal §4.1 containerized deployment plan (2-EC2 Compose layout, MCP container, EBS persistence, image optimizations, single-EC2 fallback) | 2026-12-04 | #5 / #11 | `docs/00-proposal/PROPOSAL.md` |
| Omar Mokhtar | `@Omaral-Mukhtar` | 2. AWS Compute & Networking | Designed and rendered initial 2-EC2 AWS architecture diagram (`architecture-initial.puml` / `.png`) | 2026-12-04 | #3 / #10 | `docs/05-diagrams/architecture-initial.png` |
| Mohamed Abdelhady | `@Slim-Hady` | 3. Identity & Storage | Wrote Proposal §3 Storage Split & IAM Rationale (EBS, S3 versioning/presigned URLs, `LabInstanceProfile`) and reviewed initial AWS architecture diagram for IAM/EBS/S3 accuracy | 2026-12-05 | #4 / #12 | `docs/00-proposal/PROPOSAL.md` |
| Mohamed Abdelhady | `@Slim-Hady` | 3. Identity & Storage | Authored ADR-002 (EBS `/mnt/db-data` vs private versioned S3) and `IAM_MATRIX.md` for Academy `LabInstanceProfile` / `LabRole` | 2026-12-10 | #20 | `docs/04-adr/ADR-002-storage-ebs-vs-s3.md`, `docs/03-architecture/IAM_MATRIX.md` |
| Mohamed Hany | `@muhammedhanii` | 5. Automation & Cost | Prepared M1 AWS estimates for both Learner Lab regions and the risk table with AI assistance. Updated Proposal §5. | 2026-12-05 | #6 / #14 | [AWS cost estimate](../06-operations/COST_ESTIMATE.md) |
| Omar Mokhtar | `@Omaral-Mukhtar` | 2. AWS Compute & Networking | Authored `VPC_NETWORKING.md` (custom VPC/CIDRs, route tables, `sg-app`/`sg-db` matrices, offline private-subnet provisioning, 4h lab IP refresh runbook, and planned `T6` isolation test matrix) | 2026-12-10 | #19 / #33 | `docs/03-architecture/VPC_NETWORKING.md` |
| Sondous Adel | `@Sondous-Adel` | 6. SRS Documentation | Authored the initial UniCircle Software Requirements Specification (SRS), including System Overview, FR-01 to FR-11, NFR-01 to NFR-08, logical database and S3 storage model, proposed REST API contracts, and Requirements Traceability Matrix. Used AI assistance for drafting and reviewing the document; reviewed and edited the resulting content. | 2026-12-11 | #18 / #34 | `docs/02-srs/SRS.md` |
| Yomna Elmenawy | `@yomnaElmenawy` | 4. Docker & Deployment | Reviewed PR #34 and rewrote SRS §3/§7 to the official CSE363 `R1`–`R8`/`T1`–`T8` numbering, aligned §1 with the official single-EC2 core, moved poster/rulebook keys to stable versioned keys, specified `/health` vs `/health/ready`, presigned-POST + confirm validation, S3 CORS, schema constraints and missing API endpoints | 2026-12-11 | #34 | `docs/02-srs/SRS.md` |
| Ahmed Saleh | `@AbooSalh` | 1. Solution Architect / Researcher | Applied PR #34 review fixes to the SRS (topology reconciliation, required HTTPS, family ownership, optional CV-to-registration link, auth API placeholders, `NFR-08` cost/teardown mapping, measurable targets) and reconciled the official `R1`–`R8`/`T1`–`T8` mapping across `AGENTS.md`, agent/skill docs and verification templates | 2026-12-12 | #34 | `docs/02-srs/SRS.md`, `AGENTS.md`, `.agents/` |
| Omar Mokhtar | `@Omaral-Mukhtar` | 2. AWS Compute & Networking | Built AWS CLI v2 VPC/EC2 provisioning, lifecycle, redacted verification, and teardown scripts (`infra/`), completed live Milestone B 2-EC2 + `vpce-s3` provisioning in `us-east-1a`, and verified `T6` bastion/isolation checks (`Passed`) | 2026-12-12 | #21 / #37 | `infra/`, `docs/07-verification/M2_VPC_EC2_PROVISIONING.md` |
| Yomna Elmenawy | `@yomnaElmenawy` | 4. Docker & Deployment | Authored the multi-stage API `Dockerfile`, `.dockerignore` and root `compose.yaml` (api + PostgreSQL 16, unpublished DB on internal network, named volume, healthchecks, restart policy, bounded logs) and verified the local stack end to end, including data persistence across restart | 2026-12-12 | #24 | `compose.yaml`, `src/api/Dockerfile` |
| Omar Mokhtar | `@Omaral-Mukhtar` | 2. AWS Compute & Networking | Created C4-Deployment HLD diagrams (`architecture-hld-core`, `architecture-hld-bonus`, refreshed `architecture-initial`) using offline PlantUML AWS icons, preserved & updated M2/M3 LLD (`architecture-detailed-m2`), added `docs/05-diagrams/README.md`, and updated `PROPOSAL.md` / `VPC_NETWORKING.md` references | 2026-12-13 | #4 | `docs/05-diagrams/` |
| Omar Mokhtar | `@Omaral-Mukhtar` | 2. AWS Compute & Networking | Executed live Milestone B 2-EC2 containerized deployment (`unicircle-api-1` + private `unicircle-db-1` on `/mnt/db-data`), verified `/health`, `/health/ready`, synthetic activity CRUD, and EBS persistence across DB container restart (`Passed`), and recorded redacted evidence | 2026-12-16 | #26 / #79 | `docs/07-verification/M2_APP_EC2_DEPLOYMENT.md` |
| Ahmed Saleh | `@AbooSalh` | 1. Solution Architect / Researcher | Compiled the redacted Milestone B checkpoint evidence package under `docs/07-verification/evidence/milestone-b/`, authored `docs/07-verification/M2_TECHNICAL_CHECKPOINT.md` (Learner Lab access-restrictions audit, `R1`–`R8`/`T1`–`T8` readiness, prioritized Milestone C risks), and updated the contribution and AI-assistance logs | 2026-12-16 | #27 | `docs/07-verification/M2_TECHNICAL_CHECKPOINT.md`, `docs/07-verification/evidence/milestone-b/` |

---

## Contribution Snapshot (2026-12-05T19:58:01Z)

- **Branch:** `docs/07-compile-milestone-a-pdf` | **Scope:** Full Git history (`HEAD` at `18fe70a`, prior to Issue #7 PR)

### Commits by Contributor

| Contributor | Commits | Recent Commit Subjects (up to 3) |
| --- | ---: | --- |
| AbooSalh | 6 | docs(cost): move uploaded files into docs/ and update existing proposal and logs (#6); docs(proposal): keep Sections 4-6 and EBS/S3 template text untouched; docs(proposal): draft UniCircle narrative for Sections 1-3 |
| yomnaElmenawy | 5 | docs(contribution): update contribution log format for clarity and consistency; docs(proposal): update containerized deployment plan with detailed service architecture and configuration; docs(proposal): remove redundant text regarding language and database engine selection |
| Omar Mokhtar (`omar_Mokhtar`) | 3 | docs(diagrams): add bottom end-user actor for clean S3 presigned URL flow; add initial 2-EC2 AWS architecture diagram; Add issue reference to contribution log entry |
| Slim-Hady | 2 | docs(proposal): add EBS/S3 storage split and IAM LabInstanceProfile rationale (#4); docs(proposal): WIP start issue #4 storage & IAM rationale and arch review |
| Muhammed Hany | 1 | Add files via upload |

### Merged Pull Requests (GitHub)

| GitHub Handle | Merged PRs | Recent Merged PRs (up to 3) |
| --- | ---: | --- |
| `@AbooSalh` | 2 | #9 docs(proposal): draft UniCircle narrative for Sections 1-3; #8 docs(agents): enforce native GitHub issue dependencies (`blocked_by`) |
| `@Omaral-Mukhtar` | 1 | #10 add initial 2-EC2 AWS architecture diagram |
| `@Slim-Hady` | 1 | #12 docs(proposal): add EBS vs. S3 storage split & IAM LabInstanceProfile rationale (#4) |
| `@muhammedhanii` | 1 | #14 docs(cost): add preliminary AWS cost estimate and update Proposal §5 |
| `@yomnaElmenawy` | 1 | #11 docs(proposal): add Docker Compose deployment plan (#5) |

### Milestone B Contributions

| Date | Contributor | Lead Area | Contribution | Issue / evidence |
| --- | --- | --- | --- | --- |
| 2026-12-12 | Muhammed Hany (`@muhammedhanii`) | Automation & Cost | Authored the EC2 bootstrap, EBS Compose configurations, application CI and session recovery runbook. | [#25](https://github.com/AIU-SoftWave/UniCircle/issues/25) · [Bootstrap](../../infra/scripts/ec2-bootstrap.sh) · [EC2 runbook](../../infra/README.md#6-bootstrap-the-ec2-application-stack-issue-25) |
| 2026-12-16 | Ahmed Saleh (`@AbooSalh`) | Solution Architect / QA & Evidence | Compiled the redacted Milestone B checkpoint evidence package (local multi-container, vertical-slice API, VPC/EC2 networking, 2-EC2 deployment/EBS persistence, EBS/S3 storage), audited Learner Lab restrictions and Milestone C risks, and appended the contribution snapshot + AI declaration. | [#27](https://github.com/AIU-SoftWave/UniCircle/issues/27) · [Checkpoint](../07-verification/M2_TECHNICAL_CHECKPOINT.md) · [Evidence index](../07-verification/evidence/milestone-b/README.md) |

## Contribution Snapshot (2026-12-16T19:25:29Z)

- **Branch:** `AbooSalh/m2-qa-compile-milestone-b-checkpoint-evidence-re` | **Filter:** `--since "2026-12-05"`
- **HEAD:** `1692e36`

### Commits by Contributor

| Contributor | Commits | Recent Commit Subjects (up to 3) |
| --- | ---: | --- |
| AbooSalh | 15 | docs(adr): add ADR-004 authentication and authorization;docs(adr): add ADR-003 infrastructure-as-code strategy fix(infra): harden storage scripts and teardown warning (#22) |
| Muhammed Hany | 12 | fix(infra): secure bootstrap download and loopback probe (#25);docs(ops): record PR 42 review follow-up (#25) docs(infra): clarify EC2 prerequisites and stop-start verification (#25) |
| Slim-Hady | 9 | docs(report): update Issue 22 AI-assistance verification note;docs(verification): record EC2 stop-start mount persistence evidence (#22) docs(report): declare AI assistance for Issue 22 storage work |
| Sondous Adel | 8 | docs: align NFRs with canonical CSE363 requirements;docs: correct SRS ownership and metadata docs: update contribution log for SRS work |
| Omar Mokhtar | 7 | docs(verification): resolve PR #79 review findings and AI_DECLARATION conflict markers;test(m2): record live 2-EC2 containerized deployment and EBS restart verification docs(diagrams): add C4-Deployment Core/Bonus HLDs and preserve M2/M3 LLD |
| yomnaElmenawy | 7 | fix(docker): address PR #41 review (loopback bind, required DB vars, seed off);fix(docker): pass explicit API env vars instead of env_file feat(docker): add Dockerfile and compose stack with unpublished DB (#24) |

### Merged Pull Requests (GitHub)

| GitHub Handle | Merged PRs | Recent Merged PRs (up to 3) |
| --- | ---: | --- |
| @AbooSalh | 11 | #78 docs(adr): add ADR-004 authentication and authorization; #45 docs(adr): add ADR-003 infrastructure-as-code strategy (#35); #40 fix(api): target .NET 10 LTS per accepted ADR-000 |
| @Omaral-Mukhtar | 5 | #79 test(m2): record live 2-EC2 containerized deployment and EBS restart …; #43 docs(diagrams): add C4-Deployment Core/Bonus HLDs and preserve M2/M3 LLD; #37 feat(infra): provision custom VPC and 2-EC2 topology with Milestone B… |
| @Slim-Hady | 3 | #44 infra(storage): provision EBS data volume and private versioned S3 bucket (#22); #30 docs(adr): ADR-002 EBS vs S3 storage split & LabRole IAM matrix (#20); #12 docs(proposal): add EBS vs. S3 storage split & IAM LabInstanceProfile rationale (#4) |
| @yomnaElmenawy | 3 | #41 feat(docker): Dockerfile + compose stack with unpublished DB (#24); #38 feat(api): vertical slice — activities API + health checks (#23); #11 docs(proposal): add Docker Compose deployment plan (#5) |
| @muhammedhanii | 2 | #42 infra(ec2): add repeatable bootstrap and application CI (#25); #14 docs(cost): add preliminary AWS cost estimate and update Proposal §5 |
| @Sondous-Adel | 1 | #34 docs: add UniCircle Software Requirements Specification |

---

## Milestone C Contributions

> **Scope note:** the rows below are recorded for `@AbooSalh` only, taken from the merged GitHub history and the committed Milestone C evidence. Every other member must add their own Milestone C rows before final submission.

| Date | Contributor | Lead Area | Contribution | Issue / PR | Evidence |
| --- | --- | --- | --- | --- | --- |
| 2026-12-16 | Ahmed Saleh (`@AbooSalh`) | 1. Solution Architect / App | Implemented cookie-session authentication (`/api/users/me`, RBAC and ownership checks, synthetic seed users), the organizer workflow (student families, capacity management, activity update/archive) and the student workflow (atomic registration, cancellation, my registrations). | [#47](https://github.com/AIU-SoftWave/UniCircle/issues/47), [#48](https://github.com/AIU-SoftWave/UniCircle/issues/48), [#49](https://github.com/AIU-SoftWave/UniCircle/issues/49) · PR [#82](https://github.com/AIU-SoftWave/UniCircle/pull/82), [#84](https://github.com/AIU-SoftWave/UniCircle/pull/84), [#85](https://github.com/AIU-SoftWave/UniCircle/pull/85) | [`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md), [`M3_ORGANIZER_BROWSER_WORKFLOW.md`](../07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md) |
| 2026-12-16 | Ahmed Saleh (`@AbooSalh`) | 1. Solution Architect / Storage | Added S3 presigned upload/confirm/download for posters, versioned rulebooks and synthetic CVs, the attendee roster CSV export to the private versioned bucket with presigned download, and the S3 CORS rules for browser uploads. | [#50](https://github.com/AIU-SoftWave/UniCircle/issues/50), [#51](https://github.com/AIU-SoftWave/UniCircle/issues/51), [#90](https://github.com/AIU-SoftWave/UniCircle/issues/90) · PR [#87](https://github.com/AIU-SoftWave/UniCircle/pull/87), [#88](https://github.com/AIU-SoftWave/UniCircle/pull/88), [#91](https://github.com/AIU-SoftWave/UniCircle/pull/91), [#104](https://github.com/AIU-SoftWave/UniCircle/pull/104) | [`M3_T4_STORAGE_PROTECTION.md`](../07-verification/M3_T4_STORAGE_PROTECTION.md), [`M3_ROSTER_EXPORT_S3_VERSIONING.md`](../07-verification/M3_ROSTER_EXPORT_S3_VERSIONING.md), [`evidence/m3/57/`](../07-verification/evidence/m3/57/) |
| 2026-12-16 | Ahmed Saleh (`@AbooSalh`) | 1. Solution Architect / Frontend | Built the React + Vite UI for both user workflows (login, browse/filter, register/cancel, uploads) and verified it in a real Chromium browser. | [#52](https://github.com/AIU-SoftWave/UniCircle/issues/52) · PR [#86](https://github.com/AIU-SoftWave/UniCircle/pull/86), [#104](https://github.com/AIU-SoftWave/UniCircle/pull/104) | [`M3_ORGANIZER_BROWSER_WORKFLOW.md`](../07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md) |
| 2026-12-16 | Ahmed Saleh (`@AbooSalh`) | 4. Docker & Deployment | Added the Caddy 2 reverse proxy (SPA, `/api`, hidden `/health/ready`, parameterized `${APP_DOMAIN}`) and measured two image/runtime improvements (single-stage 1.33 GB → multi-stage Alpine 189 MB, non-root runtime user). | [#53](https://github.com/AIU-SoftWave/UniCircle/issues/53), [#54](https://github.com/AIU-SoftWave/UniCircle/issues/54) · PR [#89](https://github.com/AIU-SoftWave/UniCircle/pull/89), [#83](https://github.com/AIU-SoftWave/UniCircle/pull/83) | [`M3_FINAL_DEPLOYMENT.md`](../07-verification/M3_FINAL_DEPLOYMENT.md), [`M3_DOCKER_IMAGE_IMPROVEMENTS.md`](../07-verification/M3_DOCKER_IMAGE_IMPROVEMENTS.md) |
| 2026-12-17 | Ahmed Saleh (`@AbooSalh`) | 2. AWS Compute & Networking | Executed the final full-stack EC2 deployment (Caddy + SPA + API + PostgreSQL on EBS), Cloudflare DNS automation with ADR-006, and recorded the redacted deployment evidence. | [#55](https://github.com/AIU-SoftWave/UniCircle/issues/55) · PR [#95](https://github.com/AIU-SoftWave/UniCircle/pull/95) | [`M3_FINAL_DEPLOYMENT.md`](../07-verification/M3_FINAL_DEPLOYMENT.md), [`evidence/m3/55/`](../07-verification/evidence/m3/55/) |
| 2026-12-17 | Ahmed Saleh (`@AbooSalh`) | 1. Solution Architect / QA & Evidence | Executed and recorded T1 reachability, T2 container cooperation, T3 persistence (container recreation and EC2 stop/start), T4 S3 storage protection, T5 EBS snapshot/restore integrity, T6 network boundary and IAM, T7 AWS CLI automation and T8 failure recovery/observability. | [#56](https://github.com/AIU-SoftWave/UniCircle/issues/56)–[#61](https://github.com/AIU-SoftWave/UniCircle/issues/61) · PR [#98](https://github.com/AIU-SoftWave/UniCircle/pull/98), [#99](https://github.com/AIU-SoftWave/UniCircle/pull/99), [#101](https://github.com/AIU-SoftWave/UniCircle/pull/101), [#97](https://github.com/AIU-SoftWave/UniCircle/pull/97), [#100](https://github.com/AIU-SoftWave/UniCircle/pull/100), [#102](https://github.com/AIU-SoftWave/UniCircle/pull/102), [#93](https://github.com/AIU-SoftWave/UniCircle/pull/93) | [`M3_T1_REACHABILITY.md`](../07-verification/M3_T1_REACHABILITY.md)–[`M3_T8_FAILURE_RECOVERY.md`](../07-verification/M3_T8_FAILURE_RECOVERY.md), [`evidence/m3/`](../07-verification/evidence/m3/) |
| 2026-12-17 | Ahmed Saleh (`@AbooSalh`) | 5. Automation & Cost | Produced the final cost estimate and hidden-charge analysis, and executed the tested teardown with a strict zero-orphan audit. | [#62](https://github.com/AIU-SoftWave/UniCircle/issues/62) · PR [#96](https://github.com/AIU-SoftWave/UniCircle/pull/96), [#93](https://github.com/AIU-SoftWave/UniCircle/pull/93) | [`COST_ESTIMATE.md`](../06-operations/COST_ESTIMATE.md), [`evidence/m3/62/`](../07-verification/evidence/m3/62/) |
| 2026-12-17 | Ahmed Saleh (`@AbooSalh`) | 1. Solution Architect / Diagrams | Produced the final AWS architecture diagram verified against the live deployment. | [#63](https://github.com/AIU-SoftWave/UniCircle/issues/63) · PR [#92](https://github.com/AIU-SoftWave/UniCircle/pull/92) | [`architecture-final-m3.png`](../05-diagrams/architecture-final-m3.png) |
| 2026-12-17 | Ahmed Saleh (`@AbooSalh`) | 6. Testing & Documentation | Finalized the README runbooks and SRS §7 traceability, performed the fresh-clone redeploy following only the README (19 min 12 s), and consolidated the T1–T8 verification matrix. | [#64](https://github.com/AIU-SoftWave/UniCircle/issues/64) · PR [#94](https://github.com/AIU-SoftWave/UniCircle/pull/94), [#103](https://github.com/AIU-SoftWave/UniCircle/pull/103), [#104](https://github.com/AIU-SoftWave/UniCircle/pull/104) | [`M3_FRESH_CLONE_REDEPLOY.md`](../07-verification/M3_FRESH_CLONE_REDEPLOY.md), [`evidence/m3/64/`](../07-verification/evidence/m3/64/), [`TEST_RECORD_TEMPLATE.md`](../07-verification/TEST_RECORD_TEMPLATE.md) |
| 2026-12-17 | Ahmed Saleh (`@AbooSalh`) | 1. Solution Architect / Researcher | Authored and exported the Milestone C Final Technical Report (8-page body pp. 3–10, 15 pages total), shared report/deck fonts, charts (`make_figures.py`), and simplified architecture diagram (`arch-report.puml`). | [#65](https://github.com/AIU-SoftWave/UniCircle/issues/65) · PR [#105](https://github.com/AIU-SoftWave/UniCircle/pull/105), [#108](https://github.com/AIU-SoftWave/UniCircle/pull/108) | [`FINAL_REPORT.md`](./FINAL_REPORT.md), [`FINAL_REPORT.pdf`](./FINAL_REPORT.pdf) |
| 2026-12-17 | Ahmed Saleh (`@AbooSalh`) | 1. Solution Architect / Presentation | Produced the 18-slide final demo deck (`SLIDES.md`, PDF, and PPTX with speaker notes across all 6 members, 14 min 30 s timing + 2 lab-down backup slides), 300 dpi `arch-slide.png`, and `DEMO_RUNBOOK.md`. | [#66](https://github.com/AIU-SoftWave/UniCircle/issues/66) · PR [#106](https://github.com/AIU-SoftWave/UniCircle/pull/106) | [`SLIDES.md`](../09-presentation/SLIDES.md), [`UniCircle_Final_Demo_CSE363.pdf`](../09-presentation/UniCircle_Final_Demo_CSE363.pdf), [`DEMO_RUNBOOK.md`](../09-presentation/DEMO_RUNBOOK.md) |
| 2026-12-17 | Ahmed Saleh (`@AbooSalh`) | 6. Testing & Documentation | Compiled the Milestone C submission checklist (`SUBMISSION_CHECKLIST.md`), refreshed `CONTRIBUTION_LOG.md` and `AI_DECLARATION.md`, and executed the full-history `gitleaks` and redaction audits. | [#67](https://github.com/AIU-SoftWave/UniCircle/issues/67) · PR [#107](https://github.com/AIU-SoftWave/UniCircle/pull/107) | [`SUBMISSION_CHECKLIST.md`](./SUBMISSION_CHECKLIST.md), [`evidence/m3/67/`](../07-verification/evidence/m3/67/) |
| 2026-12-17 | Omar Mokhtar (`@Omaral-Mukhtar`) | 2. AWS Compute & Networking | Rendered horizontal M3 simplified HLD (`architecture-hld-m3.puml`/`.png`), built and exported the 16-slide owner-badged discussion presentation (`discussion-deck.json`, `UniCircle_Discussion_Deck_CSE363.pptx` with Slide 16 live demo fallback) via `pptx-exporter`, and authored `PRESENTATION_RUNBOOK.md` with 6-member timing (`0:00 → 13:30`), EC2 startup checklist, and 10-second fallback trigger. | [#66](https://github.com/AIU-SoftWave/UniCircle/issues/66) · PR [#117](https://github.com/AIU-SoftWave/UniCircle/pull/117) | [`UniCircle_Discussion_Deck_CSE363.pptx`](../09-presentation/UniCircle_Discussion_Deck_CSE363.pptx), [`architecture-hld-m3.png`](../05-diagrams/architecture-hld-m3.png), [`PRESENTATION_RUNBOOK.md`](./PRESENTATION_RUNBOOK.md) |
| 2026-12-20 | Ahmed Saleh (`@AbooSalh`) | 6. Testing & Documentation (Bonus) | Fixed the in-app agent for Gemini 3.x tool calls (thought-signature passthrough + regression test), redeployed and checked a live 4-step agent run, then finished the Bonus demo-video record, the 10/10 Bonus self-check and the `Pass` Bonus row in the matrix. | [#77](https://github.com/AIU-SoftWave/UniCircle/issues/77) | [`M4_BONUS_DEMO_VIDEO.md`](../07-verification/M4_BONUS_DEMO_VIDEO.md), [`M4_BONUS_SELF_CHECK.md`](../07-verification/M4_BONUS_SELF_CHECK.md) |

## Contribution Snapshot (2026-12-17T12:54:01Z)

- **Branch:** `AbooSalh/docs-67-milestone-c-package` | **Scope:** Full Git history
- **HEAD:** `679b0dd`

### Commits by Contributor

| Contributor | Commits | Recent Commit Subjects (up to 3) |
| --- | ---: | --- |
| AbooSalh | 87 | refactor(verification): simplify redaction audit to satisfy SonarCloud (#67);docs(report): refresh contribution snapshot and add Milestone C rows (#67) docs(report): add Milestone C submission checklist mapped to CSE363 §7 (#67) |
| Muhammed Hany | 13 | fix(infra): secure bootstrap download and loopback probe (#25);docs(ops): record PR 42 review follow-up (#25) docs(infra): clarify EC2 prerequisites and stop-start verification (#25) |
| yomnaElmenawy | 12 | fix(docker): address PR #41 review (loopback bind, required DB vars, seed off);fix(docker): pass explicit API env vars instead of env_file feat(docker): add Dockerfile and compose stack with unpublished DB (#24) |
| Slim-Hady | 11 | docs(report): update Issue 22 AI-assistance verification note;docs(verification): record EC2 stop-start mount persistence evidence (#22) docs(report): declare AI assistance for Issue 22 storage work |
| Omar Mokhtar | 9 | docs(verification): resolve PR #79 review findings and AI_DECLARATION conflict markers;test(m2): record live 2-EC2 containerized deployment and EBS restart verification docs(diagrams): add C4-Deployment Core/Bonus HLDs and preserve M2/M3 LLD |
| Sondous Adel | 8 | docs: align NFRs with canonical CSE363 requirements;docs: correct SRS ownership and metadata docs: update contribution log for SRS work |
| omar_Mokhtar | 1 | Add issue reference to contribution log entry |

### Merged Pull Requests (GitHub)

| GitHub Handle | Merged PRs | Recent Merged PRs (up to 3) |
| --- | ---: | --- |
| @AbooSalh | 38 | #108 docs(report): M3 final technical report (#65); #106 docs(presentation): final demo deck, theme and runbook (#66); #105 docs(assets): shared fonts, exporter --css, charts and simplified architecture diagrams (#65, #66) |
| @Omaral-Mukhtar | 5 | #79 test(m2): record live 2-EC2 containerized deployment and EBS restart …; #43 docs(diagrams): add C4-Deployment Core/Bonus HLDs and preserve M2/M3 LLD; #37 feat(infra): provision custom VPC and 2-EC2 topology with Milestone B… |
| @Slim-Hady | 3 | #44 infra(storage): provision EBS data volume and private versioned S3 bucket (#22); #30 docs(adr): ADR-002 EBS vs S3 storage split & LabRole IAM matrix (#20); #12 docs(proposal): add EBS vs. S3 storage split & IAM LabInstanceProfile rationale (#4) |
| @yomnaElmenawy | 3 | #41 feat(docker): Dockerfile + compose stack with unpublished DB (#24); #38 feat(api): vertical slice — activities API + health checks (#23); #11 docs(proposal): add Docker Compose deployment plan (#5) |
| @muhammedhanii | 2 | #42 infra(ec2): add repeatable bootstrap and application CI (#25); #14 docs(cost): add preliminary AWS cost estimate and update Proposal §5 |
| @Sondous-Adel | 1 | #34 docs: add UniCircle Software Requirements Specification |
