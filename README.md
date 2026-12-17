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
> **Accepted Architecture Decisions:** Core stack and cloud decisions are finalized in [`docs/04-adr/`](docs/04-adr/) — [`ADR-000`](docs/04-adr/ADR-000-tech-stack.md) (`.NET 10` API, React+Vite, PostgreSQL 16, Caddy 2), [`ADR-001`](docs/04-adr/ADR-001-compute-ec2-vs-managed.md) (EC2), [`ADR-002`](docs/04-adr/ADR-002-storage-ebs-vs-s3.md) (EBS + S3), [`ADR-003`](docs/04-adr/ADR-003-iac-strategy.md) (AWS CLI primary + optional Terraform), [`ADR-004`](docs/04-adr/ADR-004-auth.md) (cookie session + RBAC), and [`ADR-006`](docs/04-adr/ADR-006-public-dns-cloudflare.md) (Cloudflare DNS-only A record). M4 Bonus MCP remains deferred to `ADR-005`.

### Deployed AWS Architecture (Verified 2026-12-17)

![UniCircle Final AWS Architecture](docs/05-diagrams/architecture-final-m3.png)

*(Source: [`docs/05-diagrams/architecture-final-m3.puml`](docs/05-diagrams/architecture-final-m3.puml) · Full diagram index: [`docs/05-diagrams/README.md`](docs/05-diagrams/README.md))*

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

## Operational Runbooks (DRAFT — Pending T1/T2/T3/T5/T8 & Teardown Merge)

> [!NOTE]
> Live deployment (`#55`), `T4` (`#57`), `T6` (`#59`), and `T7` (`#60`) are verified and linked below. Remaining `PENDING` entries (`T1`/`T2` in PR `#98`, `T3`, `T5`, `T8`, and teardown in `COST_ESTIMATE.md` §6.5 / PR `#96`) will be linked as they merge.
> Key references: [Architecture ADRs](docs/04-adr/) · [Architecture Diagrams](docs/05-diagrams/README.md) · [VPC & Networking](docs/03-architecture/VPC_NETWORKING.md) · [Storage Design](docs/03-architecture/STORAGE.md) · [IAM Matrix](docs/03-architecture/IAM_MATRIX.md) · [Infra Guide](infra/README.md) · [Ops Scripts](infra/ops/README.md) · [Cost Estimate](docs/06-operations/COST_ESTIMATE.md).

### Prerequisites

| Tool / Account | Required Version / Constraint | Purpose |
| :--- | :--- | :--- |
| **Docker Engine & Compose** | Docker Engine + Compose plugin `>= v2.24.4` (`docker compose version`) | Local stack (`compose.yaml`) and EC2 deployment |
| **AWS CLI v2** | `aws-cli/2.x` (`aws --version`) | Provisioning, session lifecycle, verification, and teardown (`R7`) |
| **AWS Academy Learner Lab** | Region `us-east-1` (or `us-west-2`), pre-provisioned `LabInstanceProfile` (`LabRole`), existing EC2 Key Pair (`*.pem`, `chmod 400`, outside Git) | Cloud compute, VPC, EBS, and S3 (`R1`–`R5`); zero IAM creation |
| **Cloudflare DNS Account** | Active zone + scoped API token (`Zone:Read` + `Zone.DNS:Edit` for one zone; see [`ADR-006`](docs/04-adr/ADR-006-public-dns-cloudflare.md)) | DNS-only (`proxied=false`, TTL `60`) A record for `<APP_DOMAIN>` via [`infra/dns/update_dns.sh`](infra/dns/update_dns.sh) |
| **SSH, `curl`, `python3`** | OpenSSH client (`ssh`, `scp`), `curl`, Python 3 | Bastion access, DNS API sync, health checks, and smoke tests (`jq` is not required) |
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
   curl -ksS https://localhost/health                                          # Expected: 200 {"status":"ok"}
   curl -ksS -o /dev/null -w "%{http_code}\n" https://localhost/health/ready   # Expected: 404 (blocked publicly)
   curl -fsS http://127.0.0.1:8080/health/ready                                # Expected: 200 {"status":"ready","database":"ok"}
   ```
5. Open `https://localhost` in your browser (accept Caddy's local dev certificate). When `SEED_SAMPLE_DATA=true`, the following synthetic accounts (from [`src/api/UniCircle.Api/Database/SampleData.cs`](src/api/UniCircle.Api/Database/SampleData.cs)) sign in with `SEED_USER_PASSWORD`:
   - `student1@example.test` (`student`)
   - `organizer1@example.test` (`organizer`)
   - `organizer2@example.test` (`organizer`)
   - `admin1@example.test` (`admin`)

For API-specific development details, see [`src/api/README.md`](src/api/README.md).

### AWS Deployment (AWS Academy Learner Lab)

This step-by-step runbook reproduces the live 2026-12-17 deployment verified in [`docs/07-verification/M3_FINAL_DEPLOYMENT.md`](docs/07-verification/M3_FINAL_DEPLOYMENT.md) (`2-ec2` split topology: `unicircle-app-ec2` in `10.0.1.0/24` + `unicircle-db-ec2` in `10.0.2.0/24`, zero NAT Gateway, zero Elastic IPs). For the single-EC2 fallback or optional Terraform path, see [`infra/README.md`](infra/README.md) and [`infra/terraform/README.md`](infra/terraform/README.md).

#### 1. Prepare Operator Config Files (Outside Git)

Keep all operator config and key files untracked (`chmod 600` / `400`):

```bash
# 1a. Infrastructure parameters (gitignored; keep infra/state.env as a regular file, never a symlink)
cp infra/config.env.example infra/config.env
chmod 600 infra/config.env
echo "$(curl -fsS https://checkip.amazonaws.com)/32"

# 1b. Cloudflare DNS credentials outside the repo (ADR-006)
mkdir -p ~/.config/unicircle
cp infra/dns/cloudflare.env.example ~/.config/unicircle/cloudflare.env
chmod 600 ~/.config/unicircle/cloudflare.env
```

- Edit `infra/config.env`: set `KEY_NAME`, `KEY_PATH` (your `chmod 400` EC2 `.pem` file outside Git), `OPERATOR_CIDR` (your `/32` IP, never `0.0.0.0/0`), `APP_DOMAIN` (bare hostname, no `https://`, no raw IP), `DEPLOY_MODE="2-ec2"`, and `UPDATE_DNS="true"` (so `manage_instances.sh start` refreshes Cloudflare DNS automatically).
- Edit `~/.config/unicircle/cloudflare.env`: set `CF_API_TOKEN` (`Zone:Read` + `Zone.DNS:Edit` for one zone), `CF_ZONE_NAME`, and `APP_DOMAIN`.

#### 2. Provision VPC, EC2 & Storage

```bash
./infra/vpc/provision_vpc.sh         # Custom VPC 10.0.0.0/16, IGW, subnets, rtb-public/rtb-private, $0/hr vpce-s3, sg-app, sg-db
./infra/ec2/provision_ec2.sh         # Latest AL2023 AMI via SSM; t3.small app + t3.micro private DB (LabInstanceProfile, IMDSv2)
./infra/storage/provision_storage.sh # 10 GiB encrypted gp3 EBS (unicircle-db-data) + private versioned SSE-S3 bucket + CORS
```

Each script is idempotent and writes resource IDs and IPs (`APP_PUBLIC_IP`, `DB_PRIVATE_IP`, `EBS_DATA_VOLUME_ID`, `S3_BUCKET_NAME`) to gitignored `infra/state.env`.

#### 3. Mount `/mnt/db-data` on the Private DB Host (via Bastion)

Always use `-n -o BatchMode=yes -o IdentitiesOnly=yes` with an explicit `ProxyCommand` for two-hop bastion SSH so non-interactive commands never hang:

```bash
source infra/config.env
source infra/state.env
BASTION_CMD="ssh -i \"$KEY_PATH\" -o BatchMode=yes -o IdentitiesOnly=yes -W %h:%p ec2-user@$APP_PUBLIC_IP"

scp -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o ProxyCommand="$BASTION_CMD" \
  infra/storage/mount_data_volume.sh "ec2-user@$DB_PRIVATE_IP:~/"

ssh -n -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o ProxyCommand="$BASTION_CMD" \
  "ec2-user@$DB_PRIVATE_IP" "bash ~/mount_data_volume.sh $EBS_DATA_VOLUME_ID"
```

#### 4. Sync Cloudflare DNS-Only A Record (`ADR-006`)

Point `<APP_DOMAIN>` to `<EC2_APP_PUBLIC_IP>` (`proxied=false`, TTL `60`) **before** starting Caddy so Let's Encrypt HTTP-01 issuance succeeds:

```bash
./infra/dns/update_dns.sh --dry-run   # Optional redacted preview (read-only)
./infra/dns/update_dns.sh --wait      # Creates/updates A record and waits for DNS resolution
```

#### 5. Bootstrap Private DB Host First, Then App Host

Prepare an untracked `~/.unicircle.env` (`chmod 600`) on each host containing `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `S3_BUCKET`, `AWS_REGION` (and on `unicircle-app-ec2`: `APP_DOMAIN`, `AUTH_COOKIE_SECURE=true`, `SEED_SAMPLE_DATA=false`).

- **DB host (`unicircle-db-ec2` — private subnet, no NAT Gateway):**
  1. Install Docker and Git over `$0/hr` `vpce-s3`: `sudo dnf install -y docker git` (took `75s` live in `#55`).
  2. Stage Docker Compose plugin `>= v2.24.4`, a Git bundle of `main` (`git bundle create unicircle.bundle main`), and `postgres:16-alpine` tarball (`docker save postgres:16-alpine -o postgres.tar`) via bastion `scp`, clone into `~/unicircle`, and `sudo docker load -i ~/postgres.tar` (full commands in [`infra/README.md` §6](infra/README.md#6-bootstrap-the-ec2-application-stack-issue-25)).
  3. Copy `infra/scripts/ec2-bootstrap.sh` to `~/` and run (uses `compose.yaml` + `infra/compose.ebs.yaml` + `infra/compose.db-ec2.yaml`):
     ```bash
     bash ~/ec2-bootstrap.sh --branch main --role db --db-ip "$DB_PRIVATE_IP" --offline --env-file ~/.unicircle.env
     ```
- **App host (`unicircle-app-ec2` — public subnet):**
  Copy `infra/scripts/ec2-bootstrap.sh` to `~/` and run (uses `compose.yaml` + `infra/compose.app-ec2.yaml`, builds `unicircle-api:0.1` and `unicircle-proxy:0.1`):
  ```bash
  bash ~/ec2-bootstrap.sh --branch main --role app --db-ip "$DB_PRIVATE_IP" --env-file ~/.unicircle.env
  ```

#### 6. Verify TLS Certificate, Health & Orphan Audit

Caddy (`unicircle-proxy-1`) automatically obtains a Let's Encrypt certificate for `<APP_DOMAIN>` on ports `80`/`443`:

```bash
# Public HTTPS checks (if your local/WSL stub resolver holds an NXDOMAIN negative cache,
# add --resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP" or --resolve "$APP_DOMAIN:80:$APP_PUBLIC_IP"):
curl -fsS "https://$APP_DOMAIN/health"                                        # Expected: 200 {"status":"ok"}
curl -sS -o /dev/null -w "%{http_code}\n" "https://$APP_DOMAIN/health/ready"  # Expected: 404 (blocked publicly)
curl -sS -o /dev/null -w "%{http_code}\n" "http://$APP_DOMAIN/health"         # Expected: 308 -> https://

# Internal DB readiness over SSH loopback tunnel (in another terminal: curl -fsS http://127.0.0.1:8080/health/ready):
ssh -n -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -N -L 8080:127.0.0.1:8080 "ec2-user@$APP_PUBLIC_IP"

# Confirm zero orphaned CSE363 resources while running:
./infra/ops/verify_no_orphans.sh --allow-running
```

#### 7. Stop / Start Between Lab Sessions (Automatic DNS Refresh)

```bash
./infra/ec2/manage_instances.sh stop    # Conserve Learner Lab credits at end of session
./infra/ec2/manage_instances.sh start   # Boots DB then App, refreshes APP_PUBLIC_IP & sg-app /32 SSH,
                                        # and runs infra/dns/update_dns.sh --wait when UPDATE_DNS="true"
```

### Testing & Verification (`T1`–`T8`)

- **Automated Backend Tests (`.NET 10` xUnit):**
  ```bash
  dotnet test src/api/UniCircle.Api.Tests
  ```
- **Reusable AWS CLI Verification Scripts ([`infra/ops/README.md`](infra/ops/README.md)):**
  ```bash
  ./infra/ops/t7_cli_demo.sh --dry-run            # Plan-only preview (no AWS contact)
  ./infra/ops/t7_cli_demo.sh --health             # 7 AWS CLI v2 ops across EC2, EBS, S3
  ./infra/ops/verify_no_orphans.sh --allow-running
  ```
- **CSE363 Core Verification Matrix (`T1`–`T8`):**

| Test | CSE363 Req | Scope | M2 / Intermediate Evidence | Final M3 Live Evidence |
| :---: | :---: | :--- | :--- | :--- |
| **T1** | `R1` | Public HTTPS reachability & end-to-end user workflows | [`M2_APP_EC2_DEPLOYMENT.md`](docs/07-verification/M2_APP_EC2_DEPLOYMENT.md) | `PENDING` — `docs/07-verification/M3_T1_REACHABILITY.md` *(open in PR `#98`)* · Deployment base: [`M3_FINAL_DEPLOYMENT.md`](docs/07-verification/M3_FINAL_DEPLOYMENT.md) |
| **T2** | `R6` | Multi-container Compose communication, healthchecks & image improvements | [`M3_DOCKER_IMAGE_IMPROVEMENTS.md`](docs/07-verification/M3_DOCKER_IMAGE_IMPROVEMENTS.md) | `PENDING` — `docs/07-verification/M3_T2_CONTAINER_COOPERATION.md` *(open in PR `#98`)* |
| **T3** | `R4`, `R6` | EBS persistence across container recreation & EC2 stop/start | [`M2_EBS_S3_STORAGE.md`](docs/07-verification/M2_EBS_S3_STORAGE.md) | `PENDING` — `docs/07-verification/M3_T3_PERSISTENCE.md` |
| **T4** | `R5` | Private S3 upload, versioning (`v1 -> v2`), presigned URLs, public access blocked | [`M2_EBS_S3_STORAGE.md`](docs/07-verification/M2_EBS_S3_STORAGE.md) | **`PASS`** — [`M3_T4_STORAGE_PROTECTION.md`](docs/07-verification/M3_T4_STORAGE_PROTECTION.md) |
| **T5** | `R4` | EBS snapshot creation & restore drill (`infra/ops/ebs_snapshot_restore.sh`) | `PENDING` | `PENDING` — `docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md` |
| **T6** | `R2`, `R3` | Network boundaries (2 allowed + 3 blocked paths) & IAM allowed/denied + IMDSv2 | [`M2_VPC_EC2_PROVISIONING.md`](docs/07-verification/M2_VPC_EC2_PROVISIONING.md) | **`PASS`** — [`M3_T6_SECURITY_BOUNDARY_IAM.md`](docs/07-verification/M3_T6_SECURITY_BOUNDARY_IAM.md) |
| **T7** | `R7`, `R8` | AWS CLI v2 repeatable ops (6–7 ops across EC2/EBS/S3) & teardown audit | [`M2_VPC_EC2_PROVISIONING.md`](docs/07-verification/M2_VPC_EC2_PROVISIONING.md) · [`M2_TERRAFORM_IAC.md`](docs/07-verification/M2_TERRAFORM_IAC.md) | **`PASS`** — [`M3_T7_AWS_CLI_AUTOMATION.md`](docs/07-verification/M3_T7_AWS_CLI_AUTOMATION.md) *(teardown audit `PENDING` in `docs/06-operations/COST_ESTIMATE.md` §6.5, PR `#96`)* |
| **T8** | `R8` | Simulated failure diagnosis & recovery within 5 minutes | `PENDING` | `PENDING` — `docs/07-verification/M3_T8_FAILURE_RECOVERY.md` |

Master verification checklist: [`docs/07-verification/TEST_RECORD_TEMPLATE.md`](docs/07-verification/TEST_RECORD_TEMPLATE.md) · M2 checkpoint summary: [`docs/07-verification/M2_TECHNICAL_CHECKPOINT.md`](docs/07-verification/M2_TECHNICAL_CHECKPOINT.md).

### Troubleshooting

Real issues encountered and resolved during Milestone C (`#55`–`#60`):

- **Docker Hub `429 Too Many Requests` rate limit during image builds:** UniCircle Dockerfiles (`infra/caddy/Dockerfile`, `src/web/Dockerfile`) use **ECR Public** mirrors (`public.ecr.aws/docker/library/...`) to avoid anonymous Docker Hub pull limits. If staging `postgres:16-alpine` hits a rate limit on a workstation, pull `public.ecr.aws/docker/library/postgres:16-alpine` and re-tag it to `postgres:16-alpine` before `docker save`.
- **Local / WSL DNS stub resolver returns `NXDOMAIN` right after creating or updating the Cloudflare A record:** A local stub resolver can retain a negative cache entry even after public DNS propagates. Confirm public resolution via Cloudflare DoH (`curl -fsS -H 'accept: application/dns-json' "https://cloudflare-dns.com/dns-query?name=$APP_DOMAIN&type=A"`), and pass `--resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP"` (or `:80:`) to `curl` until the local cache expires.
- **SSH or two-hop bastion commands hang in scripts / non-interactive terminals:** Always include `-n -o BatchMode=yes -o IdentitiesOnly=yes` and an explicit `ProxyCommand="ssh -i \"$KEY_PATH\" -o BatchMode=yes -o IdentitiesOnly=yes -W %h:%p ec2-user@$APP_PUBLIC_IP"` so SSH never waits on stdin or interactive prompts.
- **`infra/state.env` symlink breaks after running provisioning scripts:** `save_state_var` updates `infra/state.env` atomically with `mktemp` + `mv`, which replaces symlinks with a regular file. Keep `infra/state.env` as a real untracked file in `infra/` rather than symlinking it across worktrees.
- **AWS Academy Learner Lab 4-hour credential expiry & ephemeral IP rotation:** Temporary STS tokens expire every ~4 hours (`ExpiredToken` / `InvalidClientTokenId`). Refresh `~/.aws/credentials` from the Learner Lab "AWS Details" panel, update `OPERATOR_CIDR` in `infra/config.env` if your public IP changed, and run `./infra/ec2/manage_instances.sh start` (with `UPDATE_DNS="true"` to auto-sync Cloudflare DNS). If `APP_DOMAIN` itself changed, also run `./infra/storage/provision_storage.sh --cors-only`.
- **`/health/ready` returns `503` (`DATABASE_UNAVAILABLE`):** Check `docker compose ps` and `docker compose logs --tail=50` on both hosts; on `unicircle-db-ec2`, verify `/mnt/db-data` is mounted (`findmnt /mnt/db-data`) and PostgreSQL is listening on `<EC2_DB_PRIVATE_IP>:5432`; verify `sg-db` allows `5432/tcp` from `sg-app` and `EC2_DB_IP` in `~/.unicircle.env` matches `DB_PRIVATE_IP` in `infra/state.env`.
- **Caddy fails to issue Let's Encrypt certificate:** Confirm Cloudflare DNS is **DNS-only (`proxied=false`)** pointing to `APP_PUBLIC_IP`, `APP_DOMAIN` in `~/.unicircle.env` is a bare hostname without `https://`, and `sg-app` allows inbound `80/tcp` and `443/tcp` from `0.0.0.0/0`.
- **Private DB EC2 cannot pull Docker images directly:** Expected (`R2` — `unicircle-private-subnet` has no IGW and no NAT Gateway). Install OS packages (`docker`, `git`) over `$0/hr` `vpce-s3`, stage the Git bundle and `postgres:16-alpine` tarball via bastion, and run `ec2-bootstrap.sh --offline`.

### Teardown & Cost Cleanup

- **Between work sessions (preserve Learner Lab credits without destroying state):**
  ```bash
  ./infra/ec2/manage_instances.sh stop
  ```
- **Full reverse-dependency teardown (`R8` / `T7`):**
  ```bash
  ./infra/dns/update_dns.sh --delete   # Remove Cloudflare A record (ADR-006)
  ./infra/teardown.sh                  # Interactive (prompts to type 'teardown'); or --yes
  ./infra/ops/verify_no_orphans.sh     # Strict audit: must exit 0 with RESULT: PASS
  ```
  `infra/teardown.sh` terminates `unicircle-app-ec2` and `unicircle-db-ec2`, calls `infra/storage/teardown_storage.sh` to delete all S3 object versions and delete markers before deleting the bucket and detaching/deleting the EBS data volume, removes `vpce-s3`, breaks circular `sg-app <-> sg-db` rules before deleting Security Groups, deletes route tables, subnets, `unicircle-igw`, and `unicircle-vpc`, and runs a post-cleanup audit confirming zero orphaned EC2, EBS, S3, NAT Gateway, or Elastic IP resources.
- Itemized AWS Pricing Calculator breakdown, hidden-charge checklist, and final teardown evidence (`§6.5`, `PENDING` in PR `#96`): [`docs/06-operations/COST_ESTIMATE.md`](docs/06-operations/COST_ESTIMATE.md).

### Bonus: AI Agent & MCP Server Setup (Claude / Codex)
- **Status:** `TBD (Optional — 10 Marks)` — *Deferred to **M4** (`ADR-005`).*
- Expected contents: Starting the authenticated MCP server (calling the Application HTTP API only, never the database directly), configuring per-user Bearer tokens (`ADR-004` `/api/auth/tokens`), connecting Claude Code / Codex clients, example safe prompts, and 4-part Bonus verification evidence.
