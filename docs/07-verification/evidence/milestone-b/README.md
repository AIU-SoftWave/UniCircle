# Milestone B Checkpoint Evidence Index (`docs/07-verification/evidence/milestone-b/`)

- **Issue:** [#27](https://github.com/AIU-SoftWave/UniCircle/issues/27) — Compile Milestone B Checkpoint Evidence, Remaining Risks / Lab Restrictions Audit & Update Logs
- **Compiled:** `2026-12-16`
- **Canonical Checkpoint Document:** [`../../M2_TECHNICAL_CHECKPOINT.md`](../../M2_TECHNICAL_CHECKPOINT.md)
- **Scope:** Redacted snapshot copies of the evidence already recorded and merged during Milestone B (local Docker Compose, vertical-slice API, VPC/EC2 provisioning, 2-EC2 deployment, EBS/S3 storage). This directory does **not** claim new live AWS or Docker runs.

> **Provenance & Zero-Fabrication Note:** Every command/output block below is copied from an existing merged verification record or merged PR evidence body, with AWS resource IDs, private/public IPv4 addresses, account IDs, operator CIDRs, filesystem UUIDs, and credentials normalized to placeholders where noted. No new execution result, metric, or screenshot is invented here. Canonical long-form records remain linked for each file.

---

## 1. Evidence Files

| # | Evidence File | Scope & CSE363 Requirements | Original Executor / Source | Original Date (UTC) | Canonical Record |
| :---: | :--- | :--- | :--- | :---: | :--- |
| 1 | [`LOCAL_MULTICONTAINER.md`](./LOCAL_MULTICONTAINER.md) | Local multi-stage Dockerfile / Compose stack, unpublished DB port, container healthchecks, activity workflow, restart persistence (`R6`, `R2`; groundwork for `T2`, `T3`) | `@yomnaElmenawy` — PR [#41](https://github.com/AIU-SoftWave/UniCircle/pull/41) *(merged)* | `2026-12-12` | [`src/api/Dockerfile`](../../../../src/api/Dockerfile), [`compose.yaml`](../../../../compose.yaml), PR #41 |
| 2 | [`VERTICAL_SLICE_API.md`](./VERTICAL_SLICE_API.md) | ASP.NET Core 10 Minimal API + PostgreSQL 16 vertical slice, migrations, synthetic seed, `/health`, `/health/ready`, activity create/retrieve, validation errors, DB outage & retry (`R1`, `R6`; groundwork for `T1`–`T3`) | `@yomnaElmenawy` — PR [#38](https://github.com/AIU-SoftWave/UniCircle/pull/38) *(merged)* | `2026-12-12` | [`src/api/README.md`](../../../../src/api/README.md), PR #38 |
| 3 | [`VPC_EC2_NETWORK.md`](./VPC_EC2_NETWORK.md) | Custom VPC, public/private subnets, explicit route tables, `vpce-s3`, least-privilege SGs, EC2 provisioning, two-hop Bastion SSH, blocked DB/Internet paths, zero NAT/EIP (`R1`–`R3`, `R8`; `T6-A2`/`B1`/`B3` Passed) | `@Omaral-Mukhtar` — Issue [#21](https://github.com/AIU-SoftWave/UniCircle/issues/21) / PR [#37](https://github.com/AIU-SoftWave/UniCircle/pull/37) *(merged)* | `2026-12-12` | [`../../M2_VPC_EC2_PROVISIONING.md`](../../M2_VPC_EC2_PROVISIONING.md) |
| 4 | [`EC2_DEPLOYMENT_EBS.md`](./EC2_DEPLOYMENT_EBS.md) | Live 2-EC2 Compose bootstrap from Git, `/health` + `/health/ready`, synthetic student families, activity create/read, EBS `/mnt/db-data` persistence across `db` restart, post-run stop hygiene (`R1`, `R2`, `R4`, `R6`, `R8`; `M2-DEP-1`–`M2-DEP-4` Passed) | `@Omaral-Mukhtar` — Issue [#26](https://github.com/AIU-SoftWave/UniCircle/issues/26) / PR [#79](https://github.com/AIU-SoftWave/UniCircle/pull/79) *(merged)* | `2026-12-16` | [`../../M2_APP_EC2_DEPLOYMENT.md`](../../M2_APP_EC2_DEPLOYMENT.md) |
| 5 | [`STORAGE_EBS_S3.md`](./STORAGE_EBS_S3.md) | Dedicated 10 GiB encrypted `gp3` EBS volume, ext4/mount/fstab, reboot & stop/start persistence, private versioned SSE-S3 bucket, `LabInstanceProfile`/IMDSv2 zero-key access, IAM/public-ACL deny proof, isolated teardown drill (`R3`–`R5`, `R8`; groundwork for `T3`–`T5`, `T7`) | `@Slim-Hady` — Issue [#22](https://github.com/AIU-SoftWave/UniCircle/issues/22) / PR [#44](https://github.com/AIU-SoftWave/UniCircle/pull/44) *(merged)* | `2026-12-16` | [`../../M2_EBS_S3_STORAGE.md`](../../M2_EBS_S3_STORAGE.md) |

---

## 2. Redaction Rules Applied in This Snapshot

- `[x]` AWS Account IDs replaced with `<REDACTED_ACCOUNT_ID>`.
- `[x]` Ephemeral public IPv4 replaced with `<EC2_APP_PUBLIC_IP>`; private IPv4s normalized to `<EC2_APP_PRIVATE_IP>` / `<EC2_DB_PRIVATE_IP>`; operator source CIDR replaced with `<OPERATOR_IP>/32`.
- `[x]` AWS resource IDs (VPC/subnet/RT/VPCE/SG/instance/volume/AMI IDs), S3 bucket names, and filesystem UUIDs normalized to descriptive placeholders in these snapshot copies (canonical records retain the audited identifiers).
- `[x]` Zero AWS access keys, secret keys, `AWS_SESSION_TOKEN`, `.pem` private key contents, passwords, `.env` contents, or real personal data.
- `[x]` Only synthetic test data is referenced (`student_family_id` values `00000000-0000-4000-8000-0000000000f1`–`f5`; synthetic activity title `Synthetic Hackathon Event` / `Milestone B Cloud Architecture Workshop`; `@example.test` only where referenced in canonical records).

## 3. Evidence Status Summary for the Checkpoint

| Milestone B Verification Area | Result | Evidence |
| :--- | :---: | :--- |
| Local multi-container stack + persistence | **Passed** (`[measured]`, local Docker) | File 1 |
| Vertical-slice API + validation + DB outage behavior | **Passed** (`[measured]`, local Docker) | File 2 |
| Custom VPC / private subnet / SG isolation / zero NAT/EIP | **Passed** (`[measured]`, live Learner Lab) | File 3 |
| 2-EC2 containerized deployment + API workflow + EBS restart persistence + stop hygiene | **Passed** (`[measured]`, live Learner Lab) | File 4 |
| EBS mount/reboot/stop-start + private versioned S3 + role access + deny controls + isolated storage teardown | **Passed** (`[measured]`, live Learner Lab) | File 5 |
| Public HTTPS reverse proxy, full EC2 stop/start app recovery, S3 presigned workflow, EBS snapshot restore, cross-IP SSH probe, final `T1`–`T8` records | **Pending Milestone C** | See [`../../M2_TECHNICAL_CHECKPOINT.md`](../../M2_TECHNICAL_CHECKPOINT.md) §4–§5 |
