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
│   ├── 03-architecture/      # VPC networking, storage, and IAM permission matrix
│   ├── 04-adr/               # Architecture Decision Records (CSE363 Section 6 format)
│   ├── 05-diagrams/          # PlantUML sources (.puml) & PNG exports (.png)
│   ├── 06-operations/        # AWS Pricing Calculator cost estimate & guardrails
│   ├── 07-verification/      # T1–T8 test records & redacted evidence
│   └── 08-report/            # Final report, CONTRIBUTION_LOG.md, AI_DECLARATION.md
├── infra/                    # AWS CLI v2 scripts, Caddy reverse proxy, EC2 Compose overrides, optional Terraform
├── src/                      # ASP.NET Core .NET 10 API, xUnit test suite, React + Vite SPA
├── compose.yaml              # Multi-container Compose definition (proxy, api, db)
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

## Operational Runbooks (DRAFT — Pending Final Live M3 Evidence)

> [!NOTE]
> The runbooks below are verified against the repository's scripts, Compose files, and M2 checkpoint evidence. Entries marked `PENDING` will be populated with final live M3 verification links after deployment (`#55`) and `T1`–`T8` execution.
> Key references: [Architecture ADRs](docs/04-adr/) · [Architecture Diagrams](docs/05-diagrams/README.md) · [VPC & Networking](docs/03-architecture/VPC_NETWORKING.md) · [Storage Design](docs/03-architecture/STORAGE.md) · [IAM Matrix](docs/03-architecture/IAM_MATRIX.md) · [Infra Guide](infra/README.md) · [Cost Estimate](docs/06-operations/COST_ESTIMATE.md).

### Prerequisites

| Tool / Account | Required Version / Constraint | Purpose |
| :--- | :--- | :--- |
| **Docker Engine & Compose** | Docker Engine + Compose plugin `>= v2.24.4` (`docker compose version`) | Local stack (`compose.yaml`) and EC2 deployment |
| **AWS CLI v2** | `aws-cli/2.x` (`aws --version`) | Provisioning, session lifecycle, verification, and teardown (`R7`) |
| **AWS Academy Learner Lab** | Region `us-east-1` (or `us-west-2`), pre-provisioned `LabInstanceProfile` (`LabRole`), existing EC2 Key Pair (`*.pem` kept outside Git) | Cloud compute, VPC, EBS, and S3 (`R1`–`R5`); zero IAM creation |
| **SSH & `curl`** | OpenSSH client (`ssh`, `scp`) and `curl` | Bastion access, health checks, and smoke tests |
| **.NET 10 SDK** *(optional, dev/tests)* | `.NET 10` (`dotnet --version`) | Running API unit/integration tests (`src/api/UniCircle.Api.Tests`) |
| **Node.js 22** *(optional, frontend dev)* | Node `22.x` (or `public.ecr.aws/docker/library/node:22-alpine`) | Local frontend type-check / lint (`src/web/`) |
| **Terraform** *(optional, `ADR-003`)* | `>= 1.6` (see [`infra/terraform/README.md`](infra/terraform/README.md)) | Optional declarative IaC mirroring the primary AWS CLI scripts |

Verify AWS Learner Lab credentials before running any cloud script:

```bash
aws --version
aws sts get-caller-identity --region us-east-1 --query Account --output text
```

### Local Startup

The local stack runs three cooperating containers defined in [`compose.yaml`](compose.yaml): `proxy` (Caddy 2 serving the React + Vite SPA and reverse-proxying `/api/*` and `/health`), `api` (ASP.NET Core `.NET 10` bound to `127.0.0.1:8080`), and `db` (`postgres:16-alpine` on an `internal: true` Docker network with zero published host ports).

1. Create an untracked `.env` from [`.env.example`](.env.example):
   ```bash
   cp .env.example .env
   ```
2. Edit `.env` for local demo use (never commit `.env`):
   - Set `DB_PASSWORD` to a local-only value.
   - To populate synthetic demo accounts and student families, set `SEED_SAMPLE_DATA=true` and `SEED_USER_PASSWORD` (at least 12 characters). Keep `SEED_SAMPLE_DATA=false` on EC2.
   - Keep `APP_DOMAIN=localhost` and `AUTH_COOKIE_SECURE=true` (Caddy serves HTTPS on `https://localhost` with its internal CA).
3. Build and start the stack:
   ```bash
   docker compose up -d --build
   docker compose ps
   ```
4. Verify local endpoints:
   ```bash
   curl -ksS https://localhost/health              # Expected: 200 {"status":"ok"}
   curl -ksS -o /dev/null -w "%{http_code}\n" https://localhost/health/ready  # Expected: 404 (blocked publicly)
   curl -fsS http://127.0.0.1:8080/health/ready    # Expected: 200 {"status":"ready","database":"ok"}
   ```
5. Open `https://localhost` in your browser (accept Caddy's local dev certificate). When `SEED_SAMPLE_DATA=true`, the following synthetic accounts (from [`src/api/UniCircle.Api/Database/SampleData.cs`](src/api/UniCircle.Api/Database/SampleData.cs)) sign in with `SEED_USER_PASSWORD`:
   - `student1@example.test` (`student`)
   - `organizer1@example.test` (`organizer`)
   - `organizer2@example.test` (`organizer`)
   - `admin1@example.test` (`admin`)

For API-specific development details, see [`src/api/README.md`](src/api/README.md).

### AWS Deployment (AWS Academy Learner Lab)

This step-by-step guide deploys the primary **2-EC2 topology** (`unicircle-app-ec2` in `10.0.1.0/24` + `unicircle-db-ec2` in `10.0.2.0/24`, no NAT Gateway, no Elastic IPs) from a fresh clone using the repository's AWS CLI v2 scripts. For single-EC2 fallback, Terraform IaC, or script internals, see [`infra/README.md`](infra/README.md) and [`infra/terraform/README.md`](infra/terraform/README.md).

1. **Configure deployment parameters (`infra/config.env`, gitignored):**
   ```bash
   cp infra/config.env.example infra/config.env
   echo "$(curl -fsS https://checkip.amazonaws.com)/32"
   ```
   Edit `infra/config.env` to set `KEY_NAME`, `OPERATOR_CIDR` (your `/32` IP, never `0.0.0.0/0`), `APP_DOMAIN` (bare public DNS hostname, e.g. `<APP_DOMAIN>`, never a raw IP), and `DEPLOY_MODE="2-ec2"`.

2. **Provision Custom VPC, Subnets, Route Tables, `$0/hr` `vpce-s3`, and Security Groups (`R2`):**
   ```bash
   ./infra/vpc/provision_vpc.sh
   ```
   Creates `unicircle-vpc` (`10.0.0.0/16`), `unicircle-igw`, `unicircle-public-subnet` (`10.0.1.0/24`), `unicircle-private-subnet` (`10.0.2.0/24`), `rtb-public`, local-only `rtb-private`, `vpce-s3`, `unicircle-sg-app` (`Name=sg-app`), and `unicircle-sg-db` (`Name=sg-db`). Writes resource IDs to gitignored `infra/state.env`.

3. **Provision EC2 Instances (`R1`, `R3`):**
   ```bash
   ./infra/ec2/provision_ec2.sh
   ```
   Resolves the latest Amazon Linux 2023 x86_64 AMI via SSM, launches `unicircle-app-ec2` (`t3.small`, public subnet, `LabInstanceProfile`) and `unicircle-db-ec2` (`t3.micro`, private subnet, NO public IP, `LabInstanceProfile`), waits for `instance-status-ok`, and records `APP_PUBLIC_IP` and `DB_PRIVATE_IP` in `infra/state.env`.

4. **Provision Persistent EBS Volume & Private Versioned S3 Bucket (`R4`, `R5`):**
   ```bash
   ./infra/storage/provision_storage.sh
   ```
   Creates and attaches the 10 GiB encrypted `gp3` volume (`unicircle-db-data`) to `unicircle-db-ec2` in the same AZ, and creates the private S3 bucket with Block Public Access ON, Versioning Enabled, SSE-S3 (`AES256`), BucketOwnerEnforced, and CORS restricted to `https://${APP_DOMAIN}` (`GET`, `POST`).

5. **Format and Mount `/mnt/db-data` on `unicircle-db-ec2` (`R4`):**
   ```bash
   source infra/state.env
   KEY_PATH="<PATH_TO_LAB_KEY.pem>"

   scp -i "$KEY_PATH" -o ProxyJump="ec2-user@$APP_PUBLIC_IP" \
     infra/storage/mount_data_volume.sh "ec2-user@$DB_PRIVATE_IP:~/"
   ssh -i "$KEY_PATH" -o ProxyJump="ec2-user@$APP_PUBLIC_IP" \
     "ec2-user@$DB_PRIVATE_IP" "bash ~/mount_data_volume.sh $EBS_DATA_VOLUME_ID"
   ```

6. **Point Cloudflare DNS-Only A Record to `<EC2_APP_PUBLIC_IP>` *(added in #55)*:**
   ```bash
   ./infra/dns/update_dns.sh    # (added in #55; updates <APP_DOMAIN> A record to current APP_PUBLIC_IP)
   ```
   Ensure the record is **DNS-only (gray cloud)** so Caddy can complete ACME HTTPS certificate issuance directly on ports `80`/`443`.

7. **Bootstrap & Start Containers on DB EC2, then App EC2 (`R1`, `R6`):**
   Stage `~/.unicircle.env` (`chmod 600`, containing `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `S3_BUCKET`, `AWS_REGION`, and on the App host `APP_DOMAIN`, `AUTH_COOKIE_SECURE=true`, `SEED_SAMPLE_DATA=false`) and `infra/scripts/ec2-bootstrap.sh` on each host (for offline DB host staging instructions, see [`infra/README.md` §6](infra/README.md#6-bootstrap-the-ec2-application-stack-issue-25)). Run DB first, then App:
   ```bash
   # On unicircle-db-ec2 (runs compose.yaml + infra/compose.db-ec2.yaml + infra/compose.ebs.yaml):
   bash ~/ec2-bootstrap.sh --branch main --role db --db-ip "$DB_PRIVATE_IP" --offline --env-file ~/.unicircle.env

   # On unicircle-app-ec2 (runs compose.yaml + infra/compose.app-ec2.yaml):
   bash ~/ec2-bootstrap.sh --branch main --role app --db-ip "$DB_PRIVATE_IP" --env-file ~/.unicircle.env
   ```

8. **Verify Live Deployment:**
   ```bash
   curl -fsS "https://<APP_DOMAIN>/health"                                     # Expected: 200 {"status":"ok"}
   curl -sS -o /dev/null -w "%{http_code}\n" "https://<APP_DOMAIN>/health/ready" # Expected: 404
   # Over SSH tunnel (ssh -i "$KEY_PATH" -N -L 8080:127.0.0.1:8080 "ec2-user@$APP_PUBLIC_IP"):
   curl -fsS http://127.0.0.1:8080/health/ready                                # Expected: 200 {"status":"ready","database":"ok"}
   ```

### Testing & Verification (`T1`–`T8`)

- **Automated Backend Tests (`.NET 10` xUnit):**
  ```bash
  dotnet test src/api/UniCircle.Api.Tests
  ```
- **Automated Redacted AWS Snapshot (`R7`):**
  ```bash
  ./infra/verify_milestone_b.sh > /tmp/verification-redacted.md
  ```
- **CSE363 Core Verification Matrix (`T1`–`T8`):**

| Test | CSE363 Req | Scope | M2 / Intermediate Evidence | Final M3 Live Evidence |
| :---: | :---: | :--- | :--- | :--- |
| **T1** | `R1` | Public HTTPS reachability & end-to-end user workflows | [`M2_APP_EC2_DEPLOYMENT.md`](docs/07-verification/M2_APP_EC2_DEPLOYMENT.md) | `PENDING` (after `#55` live deploy) |
| **T2** | `R6` | Multi-container Compose communication, healthchecks & image improvements | [`M3_DOCKER_IMAGE_IMPROVEMENTS.md`](docs/07-verification/M3_DOCKER_IMAGE_IMPROVEMENTS.md) | `PENDING` (after `#55` live deploy) |
| **T3** | `R4`, `R6` | EBS persistence across container recreation & EC2 stop/start | [`M2_EBS_S3_STORAGE.md`](docs/07-verification/M2_EBS_S3_STORAGE.md) | `PENDING` (after `#55` live deploy) |
| **T4** | `R5` | Private S3 upload, versioning (`v1 -> v2`), presigned URLs, public access blocked | [`M2_EBS_S3_STORAGE.md`](docs/07-verification/M2_EBS_S3_STORAGE.md) | `PENDING` (after `#55` live deploy) |
| **T5** | `R4` | EBS snapshot creation & restore drill | `PENDING` | `PENDING` |
| **T6** | `R2`, `R3` | Network boundaries (1 allowed + 2 blocked paths) & IAM allowed/denied check | [`M2_VPC_EC2_PROVISIONING.md`](docs/07-verification/M2_VPC_EC2_PROVISIONING.md) | `PENDING` (after `#55` live deploy) |
| **T7** | `R7`, `R8` | AWS CLI v2 repeatable ops (3+ ops, 2+ services) & verified teardown audit | [`M2_VPC_EC2_PROVISIONING.md`](docs/07-verification/M2_VPC_EC2_PROVISIONING.md) · [`M2_TERRAFORM_IAC.md`](docs/07-verification/M2_TERRAFORM_IAC.md) | `PENDING` |
| **T8** | `R8` | Simulated failure diagnosis & recovery within 5 minutes | `PENDING` | `PENDING` |

Master verification checklist: [`docs/07-verification/TEST_RECORD_TEMPLATE.md`](docs/07-verification/TEST_RECORD_TEMPLATE.md) · M2 checkpoint summary: [`docs/07-verification/M2_TECHNICAL_CHECKPOINT.md`](docs/07-verification/M2_TECHNICAL_CHECKPOINT.md).

### Troubleshooting

- **4-hour AWS Academy Learner Lab session expired (new ephemeral public IP):**
  1. Refresh temporary AWS STS credentials from the Learner Lab console into `~/.aws/credentials`.
  2. If your local ISP IP changed, update `OPERATOR_CIDR` in `infra/config.env`.
  3. Restart instances and rotate SSH CIDR + `APP_PUBLIC_IP` in `infra/state.env`:
     ```bash
     ./infra/ec2/manage_instances.sh start
     ```
  4. Update the DNS A record (`./infra/dns/update_dns.sh`, *added in #55*). If `APP_DOMAIN` itself changed, refresh S3 CORS with `./infra/storage/provision_storage.sh --cors-only`.
- **`aws sts get-caller-identity` fails (`ExpiredToken` / `InvalidClientTokenId`):** Learner Lab STS tokens expire every ~4 hours. Re-export credentials from the Learner Lab "AWS Details" panel; never commit them to Git.
- **SSH connection timed out on port 22:** Confirm your current public IP (`curl -fsS https://checkip.amazonaws.com`) matches `OPERATOR_CIDR` in `infra/config.env` and re-run `./infra/ec2/manage_instances.sh start` (or check `./infra/ec2/manage_instances.sh status`).
- **`/health/ready` returns `503` (`DATABASE_UNAVAILABLE`):**
  1. Check container status and logs on both hosts (`docker compose ps`, `docker compose logs --tail=50`).
  2. On `unicircle-db-ec2`, verify `/mnt/db-data` is mounted (`findmnt /mnt/db-data`) and PostgreSQL is listening on `${EC2_DB_IP}:5432`.
  3. Verify `sg-db` allows `5432/tcp` from `sg-app` and `EC2_DB_IP` in `~/.unicircle.env` on `unicircle-app-ec2` matches `DB_PRIVATE_IP` in `infra/state.env`.
- **Caddy fails to issue TLS certificate:** Confirm Cloudflare DNS is set to **DNS-only (gray cloud)** pointing to the current `APP_PUBLIC_IP`, `APP_DOMAIN` in `~/.unicircle.env` has no `https://` prefix, and `sg-app` allows inbound `80/tcp` and `443/tcp` from `0.0.0.0/0`.
- **Browser S3 upload fails with CORS error:** Verify `S3_CORS_ALLOWED_ORIGIN` matches `https://<APP_DOMAIN>` exactly by running `./infra/storage/provision_storage.sh --cors-only`.
- **Private DB EC2 cannot pull Docker images:** Expected — `unicircle-private-subnet` intentionally has no IGW and no NAT Gateway (`R2`). Stage the Git bundle and `postgres:16-alpine` tarball via bastion or `vpce-s3` and run `ec2-bootstrap.sh --offline` (see [`infra/README.md` §6](infra/README.md#6-bootstrap-the-ec2-application-stack-issue-25)).

### Teardown & Cost Cleanup

- **Between work sessions (preserve Learner Lab credits without destroying state):**
  ```bash
  ./infra/ec2/manage_instances.sh stop
  ```
- **Full reverse-dependency teardown (`R8` / `T7`):**
  ```bash
  ./infra/teardown.sh          # Interactive (prompts to type 'teardown')
  ./infra/teardown.sh --yes    # Non-interactive
  ```
  `infra/teardown.sh` terminates `unicircle-app-ec2` and `unicircle-db-ec2`, calls `infra/storage/teardown_storage.sh` to delete all S3 object versions and delete markers before deleting the bucket and detaching/deleting the EBS data volume, removes `vpce-s3`, breaks circular `sg-app <-> sg-db` rules before deleting Security Groups, deletes route tables, subnets, `unicircle-igw`, and `unicircle-vpc`, and prints a post-cleanup audit verifying zero orphaned EC2, EBS, S3, NAT Gateway, or Elastic IP resources.
- For the itemized AWS Pricing Calculator breakdown and hidden-charge checklist, see [`docs/06-operations/COST_ESTIMATE.md`](docs/06-operations/COST_ESTIMATE.md).

### Bonus: AI Agent & MCP Server Setup (Claude / Codex)
- **Status:** `TBD (Optional — 10 Marks)` — *Deferred to **M4** (`ADR-005`).*
- Expected contents: Starting the authenticated MCP server (calling the Application HTTP API only, never the database directly), configuring per-user Bearer tokens (`ADR-004` `/api/auth/tokens`), connecting Claude Code / Codex clients, example safe prompts, and 4-part Bonus verification evidence.
