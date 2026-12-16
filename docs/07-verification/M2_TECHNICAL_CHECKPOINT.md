# Milestone B Technical Checkpoint — Evidence Package, Learner Lab Restrictions & Milestone C Risks

- **Issue:** [#27](https://github.com/AIU-SoftWave/UniCircle/issues/27)
- **Compiled:** `2026-12-16` (UTC)
- **Checkpoint due:** `2026-12-19`
- **Checkpoint Lead (Area 6 — Testing & Documentation):** `@Sondous-Adel`
- **Evidence Owners:** `@Omaral-Mukhtar` (Compute & Networking), `@Slim-Hady` (Identity & Storage), `@yomnaElmenawy` (Docker & Deployment), `@muhammedhanii` (Automation & Cost), `@AbooSalh` (Architecture)
- **Linked Milestone:** `M2: Milestone B — Technical Checkpoint`
- **Evidence Package:** [`docs/07-verification/evidence/milestone-b/`](./evidence/milestone-b/README.md)
- **Overall Status:** **Milestone B checkpoint evidence assembled — core local stack, 2-EC2 deployment, VPC isolation, EBS/S3 storage, and vertical-slice API verified; full `T1`–`T8` matrix, HTTPS reverse proxy, authentication, and post-demo teardown remain pending for Milestone C.**

> **Evidence Label Legend:** `[measured]` = observed from a real local or AWS Academy Learner Lab run recorded in a linked evidence file; `[estimated]` = calculated from pricing/sizing or course-documented constraints; `[opinion]` = engineering judgment. No new live run was executed to compile this checkpoint; every quoted output is a redacted snapshot of existing merged evidence.

---

## 1. Milestone B Deliverables Snapshot

| Area | Milestone B Deliverable | Status | Evidence |
| :--- | :--- | :---: | :--- |
| **1. Architecture & Docs** | Proposal, BRD, SRS, ADR-000/002 accepted, ADR-001/003/004 proposed, C4 HLD/LLD PNG diagrams, VPC/IAM/Storage docs | **Complete for checkpoint; ADR hygiene pending** | `docs/01-brd/BRD.md`, `docs/02-srs/SRS.md`, `docs/04-adr/`, `docs/05-diagrams/` |
| **2. Compute & Network** | Custom VPC, public/private subnets, explicit route tables, `vpce-s3`, least-privilege SGs, 2-EC2 provisioning, Bastion path, `T6-A2`/`B1`/`B3` | **Passed** (`[measured]`, `2026-12-12`) | [`VPC_EC2_NETWORK.md`](./evidence/milestone-b/VPC_EC2_NETWORK.md), [`M2_VPC_EC2_PROVISIONING.md`](./M2_VPC_EC2_PROVISIONING.md) |
| **3. Storage & IAM** | 10 GiB encrypted gp3 EBS at `/mnt/db-data` (reboot + stop/start persistence); private versioned SSE-S3 bucket; `LabInstanceProfile`/IMDSv2 zero-key access; deny controls; isolated teardown drill | **Passed** (`[measured]`, `2026-12-16`) | [`STORAGE_EBS_S3.md`](./evidence/milestone-b/STORAGE_EBS_S3.md), [`M2_EBS_S3_STORAGE.md`](./M2_EBS_S3_STORAGE.md) |
| **4. Docker & Deployment** | Multi-stage non-root API Dockerfile, `.dockerignore`, Compose with 2 healthy services (DB unpublished), loopback API binding, healthchecks, bounded logs, restart policy; EC2 bootstrap + Compose overrides; CI | **Passed** (`[measured]`, local + EC2) | [`LOCAL_MULTICONTAINER.md`](./evidence/milestone-b/LOCAL_MULTICONTAINER.md), [`EC2_DEPLOYMENT_EBS.md`](./evidence/milestone-b/EC2_DEPLOYMENT_EBS.md), `compose.yaml`, `infra/` |
| **5. App Vertical Slice** | ASP.NET Core 10 Minimal API + PostgreSQL 16: migrations, synthetic seed, `/health`, `/health/ready`, synthetic student families, activity create/list, validation envelopes, DB outage/retry behavior | **Passed** (`[measured]`, local + EC2) | [`VERTICAL_SLICE_API.md`](./evidence/milestone-b/VERTICAL_SLICE_API.md), [`EC2_DEPLOYMENT_EBS.md`](./evidence/milestone-b/EC2_DEPLOYMENT_EBS.md), `src/api/` |
| **6. QA & Logs** | Redacted evidence package, contribution log snapshot, AI-assistance declaration | **This issue (#27)** | This document, [`evidence/milestone-b/README.md`](./evidence/milestone-b/README.md), `docs/08-report/` |

**Checkpoint conclusion:** Milestone B demonstrates a working local multi-container stack, a live custom VPC with a private database host and zero NAT/EIP costs, live EBS/S3 storage behavior, and a containerized vertical slice deployed across 2 EC2 hosts. Items required for the final Core grade (public HTTPS domain, authentication/RBAC, S3 presigned workflow, EBS snapshot/restore, full `T1`–`T8` records, final teardown) are explicitly tracked as pending Milestone C work in §4–§6.

---

## 2. Requirement & Verification Readiness Matrix

### 2.1 Core Requirements (`R1`–`R8`)

| Req. | Scope | Checkpoint Status | What is verified (`[measured]`) | Remaining gap for Milestone C |
| :---: | :--- | :---: | :--- | :--- |
| **R1** | EC2 compute & app delivery | **Partial — deployed; public endpoint pending** | 2-EC2 AL2023 hosts provisioned; API container healthy; synthetic API workflow succeeds over SSH tunnel; EC2 stop hygiene verified | Public HTTPS domain endpoint + reverse proxy + full end-to-end user reachability (`T1`, `T6-A1`); full EC2 stop/start app recovery |
| **R2** | VPC & network isolation | **Passed for core isolation** | Custom VPC, public/private subnets, explicit route tables, `vpce-s3`, SG-to-SG DB isolation, blocked external DB port/private SSH/public egress, zero NAT/EIP | `T6-B2` secondary-IP SSH denial; public HTTPS path `T6-A1`; final teardown `T7-NET` |
| **R3** | IAM & access control | **Partial — role path verified; app auth pending** | `LabInstanceProfile`/`LabRole` via IMDSv2 with zero static keys; `iam:CreateUser` denied; public ACL denied; `sg-app` SSH restricted to operator `/32` | Application authentication/RBAC/ownership not yet implemented (ADR-004 is `Proposed`); `T6-B2`; auth security tests |
| **R4** | EBS persistent storage | **Passed for persistence; snapshot/restore pending** | 10 GiB encrypted gp3 volume attached/mounted via UUID fstab; survives reboot, EC2 stop/start, and DB container restart; data persists | Full `T5` EBS snapshot creation + restore to a new volume + integrity check + temp cleanup |
| **R5** | S3 object storage | **Passed for bucket/role access; presigned workflow pending** | Private bucket with BPA ON, Versioning ON, SSE-S3 AES256, `BucketOwnerEnforced`; role-based put/get with two versions; public ACL denied | S3 upload/download/confirm endpoints and presigned URL controlled access (`T4`); object lifecycle/cleanup evidence |
| **R6** | Docker multi-container solution | **Passed for checkpoint** | Student multi-stage non-root Dockerfile; 2 cooperating Compose services; DB unpublished; healthchecks; restart policy; bounded logs; local + 2-EC2 EC2 deployment healthy | Reverse proxy (Caddy 2) container + HTTPS config; verify full production Compose stack; image/runtime before-after measurement record if required |
| **R7** | AWS CLI v2 automation | **Measured groundwork** | Reusable scripts provision/inspect/manage/teardown VPC, EC2, EBS, S3 across 2+ services with tagging and safe error handling; CI validates scripts/configs | Formal `T7` evidence record with 3+ operations/2+ services and safe-error demonstration; keep `T7-NET` teardown audit |
| **R8** | Operations, reliability & cost | **Partial — hygiene verified; T8/teardown pending** | Healthchecks/readiness, logs, post-run stop to conserve credits, zero NAT/EIP, preliminary cost estimate (`$6.88` 2-EC2 / `$5.09` fallback `[estimated]`), isolated storage teardown drill | Full `T8` failure/recovery simulation; full stack teardown `T7-NET` audit; live usage/cost recording; operational runbook completion |

### 2.2 Verification Tests (`T1`–`T8` & Optional Bonus)

> Official `T1`–`T8` matrix remains in [`TEST_RECORD_TEMPLATE.md`](./TEST_RECORD_TEMPLATE.md) with all formal test statuses still `Pending`. The table below reports checkpoint evidence readiness, not a substitute for final test records.

| Test | Mapped Req. | Milestone B Evidence Readiness | Status / Gap |
| :---: | :---: | :--- | :--- |
| **T1** | `R1` | Local + EC2 synthetic API workflow verified over SSH port-forward (`M2-DEP-2`); public HTTPS endpoint not yet deployed | **Pending final test** — needs public HTTPS domain/endpoint + end-user workflow |
| **T2** | `R6` | Local Compose both services healthy + logs shown; EC2 both containers healthy + status/logs captured | **Evidence strong; formal record pending** |
| **T3** | `R4`, `R6` | Local `down`/`up` without `-v` preserved activity; EC2 `db` container restart preserved activity on `/mnt/db-data/postgres` | **Evidence strong; formal record pending** |
| **T4** | `R5` | S3 versioning, role put/get, encryption, BPA, denied public ACL verified; presigned URL flow not implemented | **Partial/Pending** — presigned URL controlled access + formal test |
| **T5** | `R4` | EBS attach/mount/reboot/stop-start persistence verified; no snapshot/restore yet | **Pending** — must create snapshot, restore, verify data, clean up |
| **T6** | `R2`, `R3` | `T6-A2` Bastion/S3 allowed path **Pass**; `T6-B1` external DB probe **Pass**; `T6-B3` direct DB SSH/public egress blocked **Pass**; IAM deny proof measured | **Partial** — `T6-A1` (public HTTPS/App-DB) and `T6-B2` (cross-IP SSH) pending |
| **T7** | `R7` | Scripts execute CLI v2 operations across VPC/EC2/EBS/S3; isolated storage teardown drill passed; optional Terraform destroy cycle passed in separate PR #80 (not merged on main) | **Evidence groundwork; formal record + final teardown pending** |
| **T8** | `R8` | DB container restart recovered with brief `503` then `200 OK`; stop/start mount persistence measured; no simulated unhealthy-container diagnosis/recovery test yet | **Pending** — execute failure diagnosis/recovery drill and record |
| **Bonus 1–4** | Bonus | Not started; `ADR-005` not yet created; MCP security rules exist | **Pending / Optional M4** — only after Core stable |

---

## 3. Redacted Evidence Package Index

All snapshot files normalize AWS resource IDs, account IDs, public/private IPs, bucket names, and filesystem UUIDs to placeholders. Canonical records retain the audited details.

| Evidence File | Scope | Canonical Source |
| :--- | :--- | :--- |
| [`evidence/milestone-b/README.md`](./evidence/milestone-b/README.md) | Evidence index, provenance, redaction rules, and verification summary | Issue #27 |
| [`evidence/milestone-b/LOCAL_MULTICONTAINER.md`](./evidence/milestone-b/LOCAL_MULTICONTAINER.md) | Local Docker build/Compose health, unpublished DB, synthetic API workflow, restart persistence | PR [#41](https://github.com/AIU-SoftWave/UniCircle/pull/41) merged evidence |
| [`evidence/milestone-b/VERTICAL_SLICE_API.md`](./evidence/milestone-b/VERTICAL_SLICE_API.md) | Vertical-slice unit tests, API endpoints, validation/error envelopes, DB outage/retry | PR [#38](https://github.com/AIU-SoftWave/UniCircle/pull/38) merged evidence |
| [`evidence/milestone-b/VPC_EC2_NETWORK.md`](./evidence/milestone-b/VPC_EC2_NETWORK.md) | VPC/subnets/route tables/VPCE/SGs/EC2 provisioning and `T6` isolation probes | [`M2_VPC_EC2_PROVISIONING.md`](./M2_VPC_EC2_PROVISIONING.md) |
| [`evidence/milestone-b/EC2_DEPLOYMENT_EBS.md`](./evidence/milestone-b/EC2_DEPLOYMENT_EBS.md) | Live 2-EC2 deployment, `/health`/`/health/ready`, synthetic workflow, DB restart recovery, stopped state | [`M2_APP_EC2_DEPLOYMENT.md`](./M2_APP_EC2_DEPLOYMENT.md) |
| [`evidence/milestone-b/STORAGE_EBS_S3.md`](./evidence/milestone-b/STORAGE_EBS_S3.md) | EBS attach/mount/reboot/stop-start, S3 private/versioned config, `LabInstanceProfile` access, deny tests, isolated teardown | [`M2_EBS_S3_STORAGE.md`](./M2_EBS_S3_STORAGE.md) |

---

## 4. Remaining AWS Academy Learner Lab Access Restrictions Audit

| # | Restriction / Constraint | Evidence | Impact on UniCircle | Workaround / Milestone C Action |
| :---: | :--- | :--- | :--- | :--- |
| **A1** | **No custom IAM user/role/policy creation.** Only pre-provisioned `LabInstanceProfile` (`LabRole`) is available. | `[measured]` `aws iam create-user` returned `AccessDenied` (`M2_EBS_S3_STORAGE` §2.5); `.agents/rules/aws-learner-lab-guardrails.md`; `IAM_MATRIX.md` | Cannot build custom per-service IAM roles/policies, Cognito/IAM auth, or least-privilege custom role per container; `LabRole` scope is shared and account-managed | Keep `LabInstanceProfile` attached to EC2; use application-level auth/RBAC per `ADR-004`; enforce S3 protection via Block Public Access + bucket settings + application validation; never create IAM resources |
| **A2** | **Private DB subnet has no public IPv4, no IGW route, and no paid NAT Gateway.** | `[measured]` `rtb-private` has local + S3 prefix-list route only; `T6-A2`/`T6-B3` blocked Internet; `PublicIpAddress: null`; zero NAT/EIP snapshot | DB host cannot `dnf install`, `docker pull`, or reach public package/registry endpoints; artifacts must be staged offline or pulled via private `vpce-s3` | Continue offline EC2 bootstrap (`--role db --offline`) with pre-staged Git checkout/image archive; keep `vpce-s3` $0/hr Gateway Endpoint; if endpoint/private launch is ever restricted, use Golden AMI or the single-EC2 fallback; never create NAT |
| **A3** | **4-hour Learner Lab session limit, expiring CLI credentials, and ephemeral public IPv4 on stop/start.** | `[estimated]` course/lab guardrail and `.agents/rules/aws-learner-lab-guardrails.md`; `[measured]` stop/start cycle changed app public IPv4 while preserving private DB EBS mount (`M2_EBS_S3_STORAGE` `EBS-4`) | No stable public IP; endpoint/DNS, SSH operator CIDR, and AWS CLI credentials can go stale between sessions; app is unavailable when instances auto-stop | Keep endpoint/domain parameterized (`APP_DOMAIN`), refresh `OPERATOR_CIDR`/DNS using `manage_instances.sh` runbook, start DB first, re-verify `/health/ready`; rehearse full stop/start app recovery before demo; schedule live demo inside an active session |
| **A4** | **Forbidden credit-draining services / T3 credit limits.** No NAT Gateway, EKS, Multi-AZ RDS, ElastiCache, unassociated EIPs; T3 `CpuCredits=standard`. | `[measured]` zero NAT/EIP in project audits; `[estimated]` cost table `$6.88` / `$5.09`; guardrails | Limits architecture to EC2 + Docker Compose + EBS + S3 + optional low-cost CloudWatch; no managed HA/rolling deploy; credits can expire or exhaust | Keep single-AZ `us-east-1a` 2-EC2 (or single-EC2 fallback), stop hosts after work, delete temporary restored EBS volumes/snapshots after `T5`, run final `teardown.sh` after grading |
| **A5** | **Zero static AWS keys in Git or containers; `LabRole` credentials come from IMDSv2 with hop limit 2.** | `[measured]` App EC2 `get-caller-identity` ARN shows `assumed-role/LabRole`; no `AWS_*` env vars or `~/.aws/credentials`; `HttpTokens=required`, `HttpPutResponseHopLimit=2` | Containers need IMDSv2 reachability (hop limit 2) to access S3; any host/container config that blocks IMDSv2 or injects keys breaks the security model | Keep `Database`/API containers free of `AWS_*` static keys; preserve `HttpPutResponseHopLimit=2` in provisioning/IaC; verify before `T4` S3/presigned implementation; secret scanning via CI `gitleaks` |
| **A6** | **Docker Compose `!reset`/`!override` requires Compose ≥ `2.24.4` on EC2 hosts.** | `[measured]` CI rendered all 3 deployment Compose models (`ci-app.yml`); `ec2-bootstrap.sh` enforces version; PR #42 evidence | Older Compose plugin causes unclear config errors during deployment; offline DB host cannot download the pinned plugin from Internet | Keep pinned Compose plugin staged on DB host or Golden AMI; verify `docker compose version` before deployment; archive release artifacts/Compose overrides for Milestone C |
| **A7** | **Optional Terraform provider cannot read S3 Object Lock configuration (`s3:GetBucketObjectLockConfiguration` denied by SCP).** | `[measured]` on optional Terraform branch PR [#80](https://github.com/AIU-SoftWave/UniCircle/pull/80) live run (`[measured]` in that branch record; **not merged on `main`**) | If optional Terraform IaC is adopted, `hashicorp/aws` `aws_s3_bucket` read-back fails after bucket creation; CLI stack is unaffected | Keep Terraform optional per `ADR-003`; if merged, retain the bucket helper script workaround; primary `infra/` AWS CLI path avoids provider read-back issue |
| **A8** | **Application stack is currently unauthenticated and loopback-bound only; public HTTPS reverse proxy not deployed yet.** | `[measured]` `M2_APP_EC2_DEPLOYMENT` API reachable only via SSH port-forward `127.0.0.1:8080`; `src/api/README.md` states auth not enforced; `ADR-004` `Proposed` | API/UI cannot be safely exposed to the public Internet until authentication, RBAC, ownership checks, and HTTPS exist; `T1` public endpoint cannot be claimed | **Milestone C priority:** accept/implement `ADR-004` (cookie session + per-user opaque bearer tokens, RBAC/ownership, lockout/rate-limit), deploy Caddy 2 HTTPS reverse proxy with `APP_DOMAIN`, keep API loopback behind proxy, then execute `T1`/`T6-A1` |
| **A9** | **Single-EC2 fallback and optional Terraform path are not live-verified on main.** | `[measured]` CI validates all Compose configs; Terraform branch PR #80 reports single-EC2 fallback only mocked; live main deployment is 2-EC2 | If 2-EC2 budget/restriction forces fallback, unproven runtime behavior could delay Milestone C | Prefer verified 2-EC2 path for Core demo; if fallback triggered, run a live single-EC2 smoke check (DB internal network, no published DB port, `/mnt/db-data`, `/health/ready`) and record evidence |

---

## 5. Technical Risks for Milestone C (Ordered by Priority)

| Risk ID | Risk / Gap | CSE363 Impact | Mitigation / Next Action (Suggested Owner) |
| :---: | :--- | :--- | :--- |
| **R-01** | **Public HTTPS reverse proxy (Caddy 2), domain, and TLS/ACME flow not deployed yet.** | Blocks `T1` (public EC2 app reachability) and `T6-A1` (HTTPS + live App-to-DB path); no demo URL yet | Add Caddy 2 Alpine service to production Compose, proxy `/` static UI and `/api` to `127.0.0.1:8080`/internal network, parameterize `APP_DOMAIN`, verify HTTP→HTTPS redirect and `/health`; record redacted `curl` evidence (§ec2-bootstrap/README). **Owner:** Area 4 + Area 2 |
| **R-02** | **Authentication/RBAC/ownership not implemented; `ADR-004` still `Proposed`; API is unauthenticated.** | `R3` least privilege and SRS §5.2 workflows not satisfied; exposing API publicly would be unsafe | Approve `ADR-004`, implement login/logout cookie session, opaque hashed bearer tokens, role policies (`Student`, `OrganizerOrAdmin`), ownership checks, antiforgery, rate limiting/lockout; capture 401/403 tests; persist Data Protection keys outside container. **Owner:** Area 1 + Area 4 |
| **R-03** | **S3 attachment/presigned URL workflow not implemented.** | `R5` protected sharing and `T4` controlled-access evidence incomplete; current S3 evidence only bucket config + role put/get versioning | Implement upload initiation/confirm, versioned metadata in PostgreSQL, authorization checks, short-lived presigned GET URLs; test private object denial vs authorized presigned URL, versioning, expiry, and invalid inputs. **Owner:** Area 3 + Area 1 |
| **R-04** | **EBS snapshot/restore (`T5`) not executed; AZ mismatch and hidden snapshot/volume charges possible.** | `R4` recovery requirement incomplete; `T5` mandatory test missing | In `us-east-1a`, create tagged snapshot of `/mnt/db-data` volume, restore to new gp3 volume in same AZ, attach/verify probe record, delete temp volume and snapshot promptly, record timestamps/IDs redacted. **Owner:** Area 3 |
| **R-05** | **Full EC2 stop/start application recovery and `T8` failure/recovery drill not verified.** | `R8`/`T8` missing; 4-hour reset could break demo; DB container restart already showed brief `503` then recovery, but full reset/API failure path is untested | Execute full stop→start runbook after refreshing operator CIDR/public IP, verify `/mnt/db-data`, both containers, `/health`, `/health/ready`; then simulate container failure (stop/kill `db` or `api`), diagnose with logs/health, recover and capture redacted `T8` evidence. **Owner:** Area 2 + Area 4 + Area 5 |
| **R-06** | **Final full-stack teardown (`T7-NET`) not run on main stack.** | `R8`/`R7` cleanup audit missing; risk of hidden NAT/EIP/EBS/S3 version charges after grading | After final grading evidence is captured, run `./infra/teardown.sh --yes`; verify zero `Project=CSE363` EC2/VPC/subnets/SGs/route tables/IGW/VPCE/EBS volumes/S3 buckets/versions/NAT/EIPs; delete test snapshots/temp volumes; record audit output. **Owner:** Area 2 + Area 3 |
| **R-07** | **`T6-B2` cross-IP SSH denial not yet probed.** | `R3` boundary test incomplete; only `/32` SG rule inspected, not tested from outside allowlist | From a second network/mobile tether outside `<OPERATOR_IP>/32`, run `nc -zv -w 5 <EC2_APP_PUBLIC_IP> 22` or `ssh -o ConnectTimeout=5`, capture timeout, confirm SG `/32` rule unchanged. **Owner:** Area 2 |
| **R-08** | **Remaining Core SRS workflows, frontend, and report/slides are not implemented/drafted yet.** | Core 20 marks and demo completeness; schedule is tight before `2026-12-26` | Freeze Core MVP scope in next working session: registration/capacity/ownership, activity listing, asset upload/presign, static React/Vite UI, acceptance checks; produce 5–10 page report and slides; keep M4 Bonus optional after Core stable. **Owner:** All areas |
| **R-09** | **Observability/cost evidence is incomplete for `R8`.** | Current logs are local bounded `json-file`; no centralized log/metric capture or live spend record; cost table is `[estimated]` | Capture structured container logs, health status, and stop/start/teardown evidence for `R8`; update cost table with actual lab runtime/usage if available; if CloudWatch approved, keep short retention/low cost and add ADR before use. **Owner:** Area 5 |
| **R-10** | **Documentation/traceability drift:** `ADR-001`, `ADR-003`, `ADR-004` remain `Proposed`; base `README.md` operational runbooks still marked `TBD`; formal `T1`–`T8` records not yet populated. | Graders expect ADR statuses, reproducible runbooks, and evidence traceability | Review/accept `ADR-001` now that EC2 is implemented; decide/accept `ADR-004` before auth code; only merge optional Terraform/`ADR-003` when reviewed; populate `README.md` runbooks and `T1`–`T8` evidence references as tests complete. **Owner:** Area 1 + Area 6 |
| **R-11** | **Optional M4 Bonus (Remote MCP Server + AI Agent + Claude/Codex clients) not started.** | Optional 10 marks only; must not jeopardize Core 20 marks or security invariants | Defer until `ADR-004`/auth and Core app stable; write `ADR-005`, enforce API-only MCP boundary, per-user Bearer auth, input validation, and execute the 4-part Bonus verification checklist. **Owner:** Area 1 + Area 4 (after Core) |
| **R-12** | **Single-EC2 fallback / offline artifact drift if base AMI or Compose plugin changes.** | If 2-EC2 unavailable or offline artifacts stale, bootstrap may fail during Milestone C | Re-stage release checkout/Compose plugin/database image archive before each demo; verify pinned Compose ≥2.24.4; keep single-EC2 fallback configuration validated in CI and test live only if triggered. **Owner:** Area 4 + Area 5 |

---

## 6. Milestone C Recommended Execution Order

1. **Unblock security & public entry (P0):** accept `ADR-004`; implement auth/RBAC/ownership + tests; deploy Caddy 2 HTTPS reverse proxy; verify `T1`, `T6-A1`, `T6-B2`.
2. **Complete Core behaviors & tests (P0/P1):** S3 upload/presigned workflow + `T4`; EBS snapshot/restore + `T5`; full EC2 stop→start and `T8` failure/recovery; finalize `T2`, `T3`, `T7` records; keep `T6-A2`/`B1`/`B3` green.
3. **Finish remaining Core UI/API scope (P1):** SRS workflows (registrations with capacity enforcement, organizer ownership, asset/CSV flows), React/Vite static build served behind Caddy, update runbooks and cost/observability evidence (`R8`).
4. **Report & deliverables (P1, due `2026-12-26`):** complete 5–10 page report, presentation deck, export checks, final diagrams, contribution/AI logs.
5. **Final grading hygiene (after demo):** run `./infra/teardown.sh --yes`, verify zero orphaned resources/versions/snapshots/NAT/EIPs, remove local credentials/state from any shared artifacts, record redacted `T7-NET` audit.
6. **Optional Bonus M4 (P2):** only after Core is stable and graded-safe; write `ADR-005` + MCP security verification first.

---

## 7. Redaction & Integrity Audit for This Checkpoint Package

- `[x]` Evidence files under `docs/07-verification/evidence/milestone-b/` are redacted snapshots traced to merged PR/issue records; no new live outputs were fabricated.
- `[x]` No AWS credentials, `.env` secrets, `.pem` key contents, Bearer tokens, passwords, or real student PII appear in the added files.
- `[x]` All AWS account IDs, public/private IPs, resource IDs, bucket names, and filesystem UUIDs are normalized to placeholders in snapshot copies.
- `[x]` Pending tests (`T1`, `T4`, `T5`, `T6-A1`, `T6-B2`, `T7` formal/final `T7-NET`, `T8`, Bonus) are explicitly marked `Pending` and not presented as passed.
- `[x]` `docs/08-report/CONTRIBUTION_LOG.md` updated with the contribution logger script snapshot and a Milestone B checkpoint entry.
- `[x]` `docs/08-report/AI_DECLARATION.md` updated for Issue #27 AI assistance.
- `[x]` Pre-commit secret-pattern grep and link checks performed locally; CI hygiene (`gitleaks`, ShellCheck, Hadolint, Compose validation) runs on the PR.
