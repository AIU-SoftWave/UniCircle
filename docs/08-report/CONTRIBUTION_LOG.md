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
