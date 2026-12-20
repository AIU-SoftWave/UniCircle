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
> **Accepted Architecture Decisions:** Core stack, cloud, and M4 Bonus decisions are finalized in [`docs/04-adr/`](docs/04-adr/) — [`ADR-000`](docs/04-adr/ADR-000-tech-stack.md) (`.NET 10` API, React+Vite, PostgreSQL 16, Caddy 2), [`ADR-001`](docs/04-adr/ADR-001-compute-ec2-vs-managed.md) (EC2), [`ADR-002`](docs/04-adr/ADR-002-storage-ebs-vs-s3.md) (EBS + S3), [`ADR-003`](docs/04-adr/ADR-003-iac-strategy.md) (AWS CLI primary + optional Terraform), [`ADR-004`](docs/04-adr/ADR-004-auth.md) (cookie session + scoped Bearer tokens + RBAC), [`ADR-005`](docs/04-adr/ADR-005-remote-mcp-server.md) (Node 22 TS Remote MCP Server), [`ADR-006`](docs/04-adr/ADR-006-public-dns-cloudflare.md) (Cloudflare DNS-only A record), and [`ADR-007`](docs/04-adr/ADR-007-in-app-ai-agent.md) (Node 22 TS In-App AI Agent).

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
├── src/                      # ASP.NET Core .NET 10 API, xUnit tests, React + Vite SPA, MCP server (`src/mcp`), AI agent (`src/agent`)
├── compose.yaml              # Multi-container Compose definition (proxy, api, mcp, agent, db)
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

## Operational Runbooks

> [!NOTE]
> All Core Milestone C deliverables (`R1`–`R8`), mandatory verification tests (`T1`–`T8`), fresh-clone redeploy (`#64`), and teardown hygiene (`#62`) are verified and linked below.
> Key references: [Architecture ADRs](docs/04-adr/) · [Architecture Diagrams](docs/05-diagrams/README.md) · [VPC & Networking](docs/03-architecture/VPC_NETWORKING.md) · [Storage Design](docs/03-architecture/STORAGE.md) · [IAM Matrix](docs/03-architecture/IAM_MATRIX.md) · [Infra Guide](infra/README.md) · [Ops Scripts](infra/ops/README.md) · [Cost Estimate & Teardown](docs/06-operations/COST_ESTIMATE.md) · [Master Test Matrix](docs/07-verification/TEST_RECORD_TEMPLATE.md).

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
   - To populate synthetic demo accounts and student families, set `SEED_SAMPLE_DATA=true` and `SEED_USER_PASSWORD` (at least 12 characters). Keep `SEED_SAMPLE_DATA=false` on EC2 unless running a synthetic demo/verification pass.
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

This step-by-step runbook deploys the primary **2-EC2 split topology** (`unicircle-app-ec2` in `10.0.1.0/24` + `unicircle-db-ec2` in `10.0.2.0/24`, zero NAT Gateway, zero Elastic IPs) from a fresh clone. Verified end-to-end from an empty Learner Lab account in **19m12s** `[measured]` (see [`M3_FRESH_CLONE_REDEPLOY.md`](docs/07-verification/M3_FRESH_CLONE_REDEPLOY.md) and [`M3_FINAL_DEPLOYMENT.md`](docs/07-verification/M3_FINAL_DEPLOYMENT.md)). For the single-EC2 fallback or optional Terraform path, see [`infra/README.md`](infra/README.md) and [`infra/terraform/README.md`](infra/terraform/README.md).

#### 1. Prepare Operator Config Files (Outside Git)

Keep all operator config and key files untracked (`chmod 600` / `400`):

```bash
# 1a. Infrastructure parameters (gitignored; keep infra/state.env as a regular file, never a symlink)
cp infra/config.env.example infra/config.env
chmod 600 infra/config.env
MY_CIDR="$(curl -fsS https://checkip.amazonaws.com)/32"
sed -i "s|^OPERATOR_CIDR=.*|OPERATOR_CIDR=\"${MY_CIDR}\"|" infra/config.env

# 1b. Cloudflare DNS credentials outside the repo (ADR-006)
mkdir -p ~/.config/unicircle
cp infra/dns/cloudflare.env.example ~/.config/unicircle/cloudflare.env
chmod 600 ~/.config/unicircle/cloudflare.env
```

- Edit `infra/config.env`: set `KEY_NAME`, `KEY_PATH` (your `chmod 400` EC2 `.pem` file outside Git), `APP_DOMAIN` (bare hostname, no `https://`, no raw IP), `DEPLOY_MODE="2-ec2"`, and `UPDATE_DNS="true"` (so `manage_instances.sh start` refreshes Cloudflare DNS automatically). Confirm `OPERATOR_CIDR` was written as `<OPERATOR_IP>/32` (never `0.0.0.0/0`).
- Edit `~/.config/unicircle/cloudflare.env`: set `CF_API_TOKEN` (`Zone:Read` + `Zone.DNS:Edit` for one zone), `CF_ZONE_NAME`, and `APP_DOMAIN`.

#### 2. Provision VPC, EC2 & Storage

```bash
./infra/vpc/provision_vpc.sh         # Custom VPC 10.0.0.0/16, IGW, subnets, rtb-public/rtb-private, $0/hr vpce-s3, sg-app, sg-db
./infra/ec2/provision_ec2.sh         # Latest AL2023 AMI via SSM; t3.small app + t3.micro private DB (LabInstanceProfile, IMDSv2)
./infra/storage/provision_storage.sh # 10 GiB encrypted gp3 EBS (unicircle-db-data) + private versioned SSE-S3 bucket + CORS
```

Each script is idempotent and writes resource IDs and IPs (`APP_PUBLIC_IP`, `DB_PRIVATE_IP`, `EBS_DATA_VOLUME_ID`, `S3_BUCKET_NAME`) to gitignored `infra/state.env`.

#### 3. Mount `/mnt/db-data` on the Private DB Host (via Bastion)

Because `APP_PUBLIC_IP` is ephemeral after every stop/start or redeploy, refresh `~/.ssh/known_hosts` and use `-o StrictHostKeyChecking=accept-new` together with `-n -o BatchMode=yes -o IdentitiesOnly=yes` and an explicit `ProxyCommand`:

```bash
source infra/config.env
source infra/state.env

# Refresh host key for the new ephemeral public IP (repeat after every start/redeploy)
ssh-keygen -R "$APP_PUBLIC_IP" 2>/dev/null || true
ssh-keyscan -H "$APP_PUBLIC_IP" >> ~/.ssh/known_hosts

BASTION_CMD="ssh -i \"$KEY_PATH\" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -W %h:%p ec2-user@$APP_PUBLIC_IP"

scp -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new \
  -o ProxyCommand="$BASTION_CMD" \
  infra/storage/mount_data_volume.sh "ec2-user@$DB_PRIVATE_IP:~/"

ssh -n -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new \
  -o ProxyCommand="$BASTION_CMD" \
  "ec2-user@$DB_PRIVATE_IP" "bash ~/mount_data_volume.sh $EBS_DATA_VOLUME_ID"
```

#### 4. Sync Cloudflare DNS-Only A Record (`ADR-006`)

Point `<APP_DOMAIN>` to `<EC2_APP_PUBLIC_IP>` (`proxied=false`, TTL `60`) **before** starting Caddy so Let's Encrypt HTTP-01 issuance succeeds:

```bash
./infra/dns/update_dns.sh --dry-run   # Optional redacted preview (read-only)
./infra/dns/update_dns.sh --wait      # Creates/updates A record and waits for DNS resolution
```

No Cloudflare zone? Use a free DuckDNS name instead (ADR-006, Amendment 1): copy `infra/dns/duckdns.env.example` to `~/.config/unicircle/duckdns.env` (`chmod 600`), set `APP_DOMAIN="<name>.duckdns.org"` and `DNS_PROVIDER="duckdns"` in `infra/config.env`, then run:

```bash
./infra/dns/update_duckdns.sh --wait  # Points <name>.duckdns.org at APP_PUBLIC_IP and waits for DNS
```

> [!NOTE]
> If `--wait` times out after 180s with an empty local resolution (`NXDOMAIN`), that timeout is **non-fatal** when Cloudflare DoH already resolves `<APP_DOMAIN>` to `<EC2_APP_PUBLIC_IP>` — it is caused by a local/WSL stub resolver negative cache. Verify via Cloudflare DoH and continue using `curl --resolve` (see [Troubleshooting](#troubleshooting)).

#### 5. Bootstrap Private DB Host First, Then App Host

On EC2, `--env-file ~/.unicircle.env` (`chmod 600`) is the **single source of truth** copied into `~/unicircle/.env` by `ec2-bootstrap.sh`. Prepare an untracked local file (never commit it) using these keys and your own secret values:

```bash
# Example ~/.unicircle.env template (placeholder values — generate strong passwords locally; chmod 600)
cat <<'EOF' > /tmp/unicircle.env
DB_NAME=unicircle
DB_USER=unicircle
DB_PASSWORD=<STRONG_DB_PASSWORD>
S3_BUCKET=<S3_BUCKET_NAME>
AWS_REGION=us-east-1
APP_DOMAIN=<APP_DOMAIN>
AUTH_COOKIE_SECURE=true
# Keep false in production; if set to true for synthetic demo/verification accounts,
# SEED_USER_PASSWORD (12+ chars) is required:
SEED_SAMPLE_DATA=false
SEED_USER_PASSWORD=<STRONG_12_PLUS_CHAR_SEED_PASSWORD_IF_SEEDING>
EOF
chmod 600 /tmp/unicircle.env
```

- **5a. Stage offline artifacts & bootstrap `unicircle-db-ec2` (private subnet, no NAT Gateway):**
  Create the Git bundle from `origin/main` (works from any branch), save `postgres:16-alpine`, download and SHA-256-verify Docker Compose `v2.39.4` (matching `infra/scripts/ec2-bootstrap.sh`), and `scp` everything through the bastion:
  ```bash
  # On workstation: prepare offline DB staging artifacts
  git fetch origin
  # Make local main match origin/main (fast-forward if main is checked out, else move the branch)
  if [ "$(git branch --show-current)" = main ]; then git merge --ff-only origin/main; else git branch -f main origin/main; fi
  git bundle create /tmp/unicircle.bundle main

  docker pull public.ecr.aws/docker/library/postgres:16-alpine
  docker tag public.ecr.aws/docker/library/postgres:16-alpine postgres:16-alpine
  docker save postgres:16-alpine -o /tmp/postgres.tar

  curl -fsSL --proto '=https' --proto-redir '=https' --tlsv1.2 \
    "https://github.com/docker/compose/releases/download/v2.39.4/docker-compose-linux-x86_64" \
    -o /tmp/docker-compose
  printf '%s  %s\n' "7af95166a730b87e172d4fc9aefea8725d3c6c7327d59149267b452114ddb7d4" /tmp/docker-compose \
    | sha256sum --check --status

  # Copy artifacts, bootstrap script, and env file to unicircle-db-ec2 via bastion
  scp -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new \
    -o ProxyCommand="$BASTION_CMD" \
    /tmp/unicircle.bundle /tmp/postgres.tar /tmp/docker-compose \
    infra/scripts/ec2-bootstrap.sh /tmp/unicircle.env \
    "ec2-user@$DB_PRIVATE_IP:~/"

  # On unicircle-db-ec2 (runs compose.yaml + infra/compose.ebs.yaml + infra/compose.db-ec2.yaml):
  ssh -n -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new \
    -o ProxyCommand="$BASTION_CMD" "ec2-user@$DB_PRIVATE_IP" "
      set -euo pipefail
      mv ~/unicircle.env ~/.unicircle.env && chmod 600 ~/.unicircle.env
      sudo dnf install -y docker git
      sudo systemctl enable --now docker
      sudo install -Dm755 ~/docker-compose /usr/local/lib/docker/cli-plugins/docker-compose
      rm -rf ~/unicircle && git clone --branch main ~/unicircle.bundle ~/unicircle
      sudo docker load -i ~/postgres.tar
      bash ~/ec2-bootstrap.sh --branch main --role db --db-ip '$DB_PRIVATE_IP' --offline --env-file ~/.unicircle.env
    "
  ```
- **5b. Stage & bootstrap `unicircle-app-ec2` (public subnet):**
  ```bash
  # Copy bootstrap script and env file to unicircle-app-ec2
  scp -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new \
    infra/scripts/ec2-bootstrap.sh /tmp/unicircle.env "ec2-user@$APP_PUBLIC_IP:~/"
  rm -f /tmp/unicircle.env

  # On unicircle-app-ec2 (runs compose.yaml + infra/compose.app-ec2.yaml):
  ssh -n -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new \
    "ec2-user@$APP_PUBLIC_IP" "
      set -euo pipefail
      mv ~/unicircle.env ~/.unicircle.env && chmod 600 ~/.unicircle.env
      bash ~/ec2-bootstrap.sh --branch main --role app --db-ip '$DB_PRIVATE_IP' --env-file ~/.unicircle.env
    "
  ```

#### 6. Verify TLS Certificate, Health & Orphan Audit

Caddy (`unicircle-proxy-1`) automatically obtains a Let's Encrypt certificate for `<APP_DOMAIN>` on ports `80`/`443`:

```bash
# Public HTTPS checks (if your local/WSL stub resolver holds an NXDOMAIN negative cache,
# add --resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP" or --resolve "$APP_DOMAIN:80:$APP_PUBLIC_IP"):
curl -fsS "https://$APP_DOMAIN/health"                                        # Expected: 200 {"status":"ok"}
curl -sS -o /dev/null -w "%{http_code}\n" "https://$APP_DOMAIN/health/ready"  # Expected: 404 (blocked publicly)
curl -sS -o /dev/null -w "%{http_code}\n" "http://$APP_DOMAIN/health"         # Expected: 308 -> https://

# Internal DB readiness over an SSH loopback tunnel on a free local port (e.g. 18080,
# avoiding collisions if local port 8080 is already in use):
ssh -n -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new \
  -N -L 18080:127.0.0.1:8080 "ec2-user@$APP_PUBLIC_IP" &
TUNNEL_PID=$!
sleep 2
curl -fsS http://127.0.0.1:18080/health/ready                                 # Expected: 200 {"status":"ready","database":"ok"}
kill "$TUNNEL_PID"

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
| **T1** | `R1` | Public HTTPS reachability & end-to-end user workflows | [`M2_APP_EC2_DEPLOYMENT.md`](docs/07-verification/M2_APP_EC2_DEPLOYMENT.md) | **`PASS`** — [`M3_T1_REACHABILITY.md`](docs/07-verification/M3_T1_REACHABILITY.md) · [`M3_FINAL_DEPLOYMENT.md`](docs/07-verification/M3_FINAL_DEPLOYMENT.md) |
| **T2** | `R6` | Multi-container Compose communication, healthchecks & image improvements | [`M3_DOCKER_IMAGE_IMPROVEMENTS.md`](docs/07-verification/M3_DOCKER_IMAGE_IMPROVEMENTS.md) | **`PASS`** — [`M3_T2_CONTAINER_COOPERATION.md`](docs/07-verification/M3_T2_CONTAINER_COOPERATION.md) |
| **T3** | `R4`, `R6` | EBS persistence across container recreation & EC2 stop/start | [`M2_EBS_S3_STORAGE.md`](docs/07-verification/M2_EBS_S3_STORAGE.md) | **`PASS`** — [`M3_T3_PERSISTENCE.md`](docs/07-verification/M3_T3_PERSISTENCE.md) |
| **T4** | `R5` | Private S3 upload, versioning (`v1 -> v2`), presigned URLs, public access blocked | [`M2_EBS_S3_STORAGE.md`](docs/07-verification/M2_EBS_S3_STORAGE.md) | **`PASS`** — [`M3_T4_STORAGE_PROTECTION.md`](docs/07-verification/M3_T4_STORAGE_PROTECTION.md) · [`M3_ROSTER_EXPORT_S3_VERSIONING.md`](docs/07-verification/M3_ROSTER_EXPORT_S3_VERSIONING.md) |
| **T5** | `R4` | EBS snapshot creation & restore drill (`infra/ops/ebs_snapshot_restore.sh`) | — | **`PASS`** — [`M3_T5_EBS_SNAPSHOT_RESTORE.md`](docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md) |
| **T6** | `R2`, `R3` | Network boundaries (2 allowed + 3 blocked paths) & IAM allowed/denied + IMDSv2 | [`M2_VPC_EC2_PROVISIONING.md`](docs/07-verification/M2_VPC_EC2_PROVISIONING.md) | **`PASS`** — [`M3_T6_SECURITY_BOUNDARY_IAM.md`](docs/07-verification/M3_T6_SECURITY_BOUNDARY_IAM.md) |
| **T7** | `R7`, `R8` | AWS CLI v2 repeatable ops (6–7 ops across EC2/EBS/S3) & teardown audit | [`M2_VPC_EC2_PROVISIONING.md`](docs/07-verification/M2_VPC_EC2_PROVISIONING.md) · [`M2_TERRAFORM_IAC.md`](docs/07-verification/M2_TERRAFORM_IAC.md) | **`PASS`** — [`M3_T7_AWS_CLI_AUTOMATION.md`](docs/07-verification/M3_T7_AWS_CLI_AUTOMATION.md) · [`COST_ESTIMATE.md` §6.5](docs/06-operations/COST_ESTIMATE.md#65-ordered-cleanup-checklist-and-executed-teardown-evidence) |
| **T8** | `R8` | Simulated failure diagnosis & recovery within 5 minutes | — | **`PASS`** — [`M3_T8_FAILURE_RECOVERY.md`](docs/07-verification/M3_T8_FAILURE_RECOVERY.md) |

- **Additional End-to-End Milestone C Records:**
  - Fresh-clone README redeploy (`19m12s` `[measured]`): [`M3_FRESH_CLONE_REDEPLOY.md`](docs/07-verification/M3_FRESH_CLONE_REDEPLOY.md)
  - Organizer browser workflow (including CSP S3 upload fix): [`M3_ORGANIZER_BROWSER_WORKFLOW.md`](docs/07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md)
  - Attendee roster CSV export & S3 versioning: [`M3_ROSTER_EXPORT_S3_VERSIONING.md`](docs/07-verification/M3_ROSTER_EXPORT_S3_VERSIONING.md)
  - Master `T1`–`T8` matrix: [`docs/07-verification/TEST_RECORD_TEMPLATE.md`](docs/07-verification/TEST_RECORD_TEMPLATE.md) · M2 checkpoint summary: [`docs/07-verification/M2_TECHNICAL_CHECKPOINT.md`](docs/07-verification/M2_TECHNICAL_CHECKPOINT.md).

### Troubleshooting

Real issues encountered and resolved during Milestone C (`#55`–`#64`):

- **Docker Hub `429 Too Many Requests` rate limit during image builds:** UniCircle Dockerfiles (`infra/caddy/Dockerfile`, `src/web/Dockerfile`) use **ECR Public** mirrors (`public.ecr.aws/docker/library/...`) to avoid anonymous Docker Hub pull limits. If staging `postgres:16-alpine` hits a rate limit on a workstation, pull `public.ecr.aws/docker/library/postgres:16-alpine` and re-tag it to `postgres:16-alpine` before `docker save`.
- **Local / WSL DNS stub resolver returns `NXDOMAIN` right after creating or updating the Cloudflare A record:** A local stub resolver can retain a negative cache entry even after public DNS propagates (causing `update_dns.sh --wait` to time out after 180s). Confirm public resolution via Cloudflare DoH (`curl -fsS -H 'accept: application/dns-json' "https://cloudflare-dns.com/dns-query?name=$APP_DOMAIN&type=A"`), and pass `--resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP"` (or `:80:`) to `curl` until the local cache expires.
- **SSH `Host key verification failed` or commands hanging in scripts / non-interactive terminals:** After every stop/start or redeploy, refresh `~/.ssh/known_hosts` (`ssh-keygen -R "$APP_PUBLIC_IP"` + `ssh-keyscan -H "$APP_PUBLIC_IP" >> ~/.ssh/known_hosts`) and pass `-n -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new` with an explicit `ProxyCommand` for two-hop DB access.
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
- Itemized AWS Pricing Calculator breakdown, hidden-charge checklist, and executed teardown evidence: [`docs/06-operations/COST_ESTIMATE.md` §6](docs/06-operations/COST_ESTIMATE.md#6-m3-final-estimate--us-east-1-read-2026-12-17) (executed teardown record in [§6.5](docs/06-operations/COST_ESTIMATE.md#65-ordered-cleanup-checklist-and-executed-teardown-evidence)).

---

## Optional Bonus: Remote MCP Server & In-App AI Agent (M4)

UniCircle extends the Core cloud deployment with an authenticated **Remote MCP Server** (`src/mcp`, [`ADR-005`](docs/04-adr/ADR-005-remote-mcp-server.md)) and an **In-App AI Agent** (`src/agent`, [`ADR-007`](docs/04-adr/ADR-007-in-app-ai-agent.md)) exposed over standard HTTPS port `443` through Caddy 2. Both services run on `app_net` only with `read_only` root filesystems, zero published host ports, and zero database drivers or credentials — every MCP tool call is forwarded exclusively to the Application HTTP API (`http://api:8080/api`) using the caller's own scoped Bearer token.

### Bonus Architecture (3 Clients & Auth Boundaries)

![UniCircle M4 Bonus Architecture](docs/05-diagrams/architecture-hld-bonus.png)

*(Source: [`docs/05-diagrams/architecture-hld-bonus.puml`](docs/05-diagrams/architecture-hld-bonus.puml) · Component details: [`src/mcp/README.md`](src/mcp/README.md) · ADRs: [`ADR-005`](docs/04-adr/ADR-005-remote-mcp-server.md), [`ADR-006`](docs/04-adr/ADR-006-public-dns-cloudflare.md), [`ADR-007`](docs/04-adr/ADR-007-in-app-ai-agent.md))*

### Prerequisites

| Requirement | Purpose |
| :--- | :--- |
| **Docker Engine & Compose** (`>= v2.24.4`) | Runs the 5-service stack (`proxy`, `api`, `mcp`, `agent`, `db`) locally and the 4-service App tier on `unicircle-app-ec2` |
| **Node.js 22** *(optional, local dev/tests)* | Runs `npm test` (Vitest) and `npm run typecheck` inside `src/mcp/` and `src/agent/` |
| **Cloudflare DNS-Only Domain (`ADR-006`)** | Stable public HTTPS hostname (`https://${APP_DOMAIN}/mcp`) via `proxied=false` A record synced by [`infra/dns/update_dns.sh`](infra/dns/update_dns.sh) |
| **OpenAI-Compatible LLM API Key** *(for in-app agent)* | Passed **only** to the `agent` container via `LLM_API_KEY` (supports Gemini, Groq, OpenRouter, OpenAI, or local Ollama); not required for `/mcp` direct clients |
| **Claude or Codex Account** *(optional, external portability)* | Verifies external MCP client connectivity over HTTPS `:443` against `https://${APP_DOMAIN}/mcp` |

### Environment Variables (`MCP_*`, `AGENT_*`, `LLM_*`)

All Bonus configuration is parameterized in [`.env.example`](.env.example). **Never commit `.env`, personal Bearer tokens (`uc_pat_*`), or `LLM_API_KEY` to Git.** In `compose.yaml`, `LLM_API_KEY` is passed strictly to the `agent` service (never to `api`, `mcp`, or the browser).

| Variable | Default (`.env.example`) | Service | Purpose |
| :--- | :--- | :---: | :--- |
| `MCP_PORT` | `8090` | `mcp` | Internal listen port behind Caddy (`/mcp`) |
| `MCP_API_BASE_URL` | `http://api:8080/api` | `mcp` | Application HTTP API base URL (API-only boundary; never DB) |
| `MCP_REQUEST_TIMEOUT_MS` | `10000` | `mcp` | Upstream API timeout in milliseconds |
| `MCP_MAX_BODY_BYTES` | `65536` | `mcp` | Max JSON request body size accepted on `/mcp` |
| `MCP_RATE_LIMIT_PER_MIN` | `60` | `mcp` | Per-IP `/mcp` rate limit (`429` when exceeded) |
| `AGENT_PORT` | `8091` | `agent` | Internal listen port behind Caddy (`/api/agent/*`) |
| `MCP_SERVER_URL` | `http://mcp:8090/mcp` | `agent` | Internal Streamable HTTP MCP URL used for runtime `tools/list` & `tools/call` |
| `LLM_BASE_URL` | `https://generativelanguage.googleapis.com/v1beta/openai` | `agent` | OpenAI-compatible `/v1/chat/completions` base URL |
| `LLM_MODEL` | `gemini-2.5-flash` | `agent` | Model identifier sent to the LLM endpoint |
| `LLM_API_KEY` | `replace_with_local_key_if_needed` | `agent` | Provider API key (**isolated to `agent` only**; never logged or committed) |
| `MAX_AGENT_STEPS` | `6` | `agent` | Max tool-calling iterations per chat turn (bounded `1..10`) |
| `AGENT_REQUEST_TIMEOUT_MS` | `25000` | `agent` | Per-request timeout for upstream MCP and LLM calls (ms) |
| `AGENT_RATE_LIMIT_PER_MIN` | `20` | `agent` | Per-client `/api/agent/chat` rate limit per minute |

### How to Run Locally

1. Copy `.env.example` to `.env`, set `DB_PASSWORD`, `SEED_SAMPLE_DATA=true`, `SEED_USER_PASSWORD`, and (if testing the in-app assistant) your untracked `LLM_API_KEY`.
2. Build and start all five services (`proxy`, `api`, `mcp`, `agent`, `db`):
   ```bash
   docker compose up -d --build
   docker compose ps
   ```
3. Verify health checks and confirm unauthenticated `/mcp` requests are rejected with `401`:
   ```bash
   curl -ksS https://localhost/health                         # Expected: 200 {"status":"ok"}
   curl -sk -i -X POST https://localhost/mcp                  # Expected: HTTP/1.1 401 (UNAUTHENTICATED)
   docker compose exec mcp wget -qO- http://127.0.0.1:8090/health    # Expected: 200 {"status":"ok"}
   docker compose exec agent wget -qO- http://127.0.0.1:8091/health  # Expected: 200 {"status":"ok"}
   ```
4. Open `https://localhost`, sign in as `student1@example.test`, mint a token on **`/tokens`**, and open **`/assistant`** to test the In-App AI Assistant panel (the token is held in React memory only and never written to `localStorage`).

### How to Deploy on EC2

On the 2-EC2 Learner Lab topology (`unicircle-app-ec2` + `unicircle-db-ec2`), `infra/compose.app-ec2.yaml` runs `proxy`, `api`, `mcp`, and `agent` together on `app_net`:

1. After every 4-hour Learner Lab stop/start cycle, boot instances and refresh the Cloudflare DNS-only A record (`ADR-006`):
   ```bash
   ./infra/ec2/manage_instances.sh start    # Refreshes APP_PUBLIC_IP & sg-app /32 SSH
   ./infra/dns/update_dns.sh --wait         # Syncs <APP_DOMAIN> -> <EC2_APP_PUBLIC_IP> (proxied=false)
   ```
2. On `unicircle-app-ec2`, add `LLM_BASE_URL`, `LLM_MODEL`, and `LLM_API_KEY` (untracked, `chmod 600`) to `~/unicircle/.env`, then rebuild and start the app-tier containers:
   ```bash
   docker compose -f compose.yaml -f infra/compose.app-ec2.yaml up -d --build
   docker compose -f compose.yaml -f infra/compose.app-ec2.yaml ps
   ```
3. Verify public TLS routing and auth rejection:
   ```bash
   curl -sS -i -X POST "https://${APP_DOMAIN}/mcp"   # Expected: HTTP/2 401 (UNAUTHENTICATED)
   ```

### MCP Endpoint URL

```text
https://${APP_DOMAIN}/mcp
```

- **Transport:** MCP Streamable HTTP (`POST` over standard HTTPS port `443`; Caddy proxies `/mcp` to `mcp:8090` with `flush_interval -1`).
- **Authentication:** `Authorization: Bearer <token>` required on every request (`401` if missing, malformed, expired, or revoked).

### MCP Tool Table (5 Student Core Tools)

All 5 tools are defined in [`src/mcp/src/tools.ts`](src/mcp/src/tools.ts) with strict `zod` schemas (`additionalProperties: false`), bounded untrusted-output framing, and redacted JSON audit logs.

| Tool Name | Description | Typed Input Schema (`zod`, strict) | Read / Write | Required Role & Token Scope |
| :--- | :--- | :--- | :---: | :--- |
| `search_activities` | Search published UniCircle activities via `GET /api/activities` | `{ q?: string(1–100), category?: string(1–50), family_id?: uuid, status?: "draft"\|"published"\|"archived", from?: iso8601, to?: iso8601, limit?: int(1–50), offset?: int(0–10000) }` | Read | Student / Organizer / Admin (`read_only` or `read_write`) |
| `get_activity_availability` | Fetch one activity's capacity, registered count, and remaining seats via `GET /api/activities/{activityId}` | `{ activity_id: uuid }` | Read | Student / Organizer / Admin (`read_only` or `read_write`) |
| `list_my_registrations` | List the caller's own registrations and embedded activity summaries via `GET /api/users/me/registrations` | `{}` *(no arguments)* | Read | Student (`read_only` or `read_write`) |
| `register_for_activity` | Register the caller for an activity via `POST /api/activities/{activityId}/registrations` (`409` on `ACTIVITY_FULL` / `DUPLICATE_REGISTRATION`) | `{ activity_id: uuid }` | Write *(Mutating)* | Student (`read_write` only) |
| `cancel_registration` | Cancel one of the caller's own registrations via `DELETE /api/registrations/{registrationId}` (`403` on other users' IDs, `404` if unknown) | `{ registration_id: uuid }` | Write *(Mutating)* | Student owner (`read_write` only) |

### Token Setup (Per-User Scoped Bearer Tokens)

Tokens (`uc_pat_<random>`, `ADR-004`/`ADR-005`) are stored server-side as SHA-256 hashes only, expire in at most 30 days, and can **only** be minted, listed, or revoked from an authenticated browser cookie session (a Bearer token cannot mint new tokens):

1. **Sign in** to UniCircle (`https://${APP_DOMAIN}` or `https://localhost`) as a synthetic student (e.g., `student1@example.test`).
2. **Create a token** in the Web UI at **`/tokens`** (or via cookie + CSRF `POST /api/auth/tokens` with `{"name":"claude-demo","scope":"read_only"}` or `"scope":"read_write"`). Copy the plaintext token immediately — it is shown **once**.
   - Use **`read_only`** for discovery/read-only testing (any mutating tool call returns `403 INSUFFICIENT_TOKEN_SCOPE`).
   - Use **`read_write`** when testing `register_for_activity` and `cancel_registration`.
3. **Rotate or revoke** a token at any time from **`/tokens`** (or `DELETE /api/auth/tokens/{tokenId}`). Revocation takes effect immediately on the next `/mcp` call (`401`).
4. **Secret hygiene:** Never store tokens in `localStorage`, Git-tracked files, or `~/.codex/config.toml`. Use React memory for the in-app assistant and environment variables for CLI clients.

### Connecting Claude as a Custom Connector

1. Open **Claude** (web or desktop) and navigate to **Settings → Connectors → Add custom connector**.
2. Give the connector a name (e.g., `UniCircle Campus Hub`) and enter the Remote MCP URL: `https://${APP_DOMAIN}/mcp`.
3. Configure authentication by adding a fixed HTTP header: `Authorization: Bearer <your-uc_pat-token>` (minted at `/tokens` for a synthetic student account).
4. Save and enable the connector, then verify Claude discovers all 5 UniCircle Student Core tools (`search_activities`, `get_activity_availability`, `list_my_registrations`, `register_for_activity`, `cancel_registration`).
5. Test with a read prompt first (*"List available UniCircle activities and check seat availability"*), then test registration/cancellation with a `read_write` token; revoke the token at `/tokens` after your demo.

### Connecting Codex as an MCP Client

Configure Codex in `~/.codex/config.toml` using **`bearer_token_env_var`** so the raw token is never written to the config file:

```toml
[mcp_servers.unicircle]
url = "https://<APP_DOMAIN>/mcp"
bearer_token_env_var = "UNICIRCLE_MCP_TOKEN"
```

Export the token in your shell session and verify the connection inside Codex with `/mcp`:

```bash
export UNICIRCLE_MCP_TOKEN="<your-uc_pat-token>"
codex
# Inside Codex, run: /mcp
# Confirm "unicircle" is connected and lists the 5 Student Core tools.
```

### MCP & Agent Troubleshooting

- **4-hour Learner Lab IP reset / DNS TTL propagation:** After restarting EC2 instances, run `./infra/ec2/manage_instances.sh start` and `./infra/dns/update_dns.sh --wait` so `<APP_DOMAIN>` points to the new ephemeral `APP_PUBLIC_IP`. If your local resolver caches the old IP for up to 60s (TTL `60`), verify public resolution with Cloudflare DoH (`https://cloudflare-dns.com/dns-query?name=${APP_DOMAIN}&type=A`) before reconnecting Claude/Codex.
- **`401 UNAUTHENTICATED` on `/mcp` or `/api/agent/chat`:** The `Authorization: Bearer <token>` header is missing, malformed, expired, or revoked. Mint a fresh token at `/tokens`, re-export `UNICIRCLE_MCP_TOKEN` (for Codex) or update the Claude connector header, and retry.
- **`403 INSUFFICIENT_TOKEN_SCOPE` when registering or cancelling:** You are using a `read_only` token for a mutating tool (`register_for_activity` / `cancel_registration`). Mint a `read_write` token at `/tokens` (this `403` is expected and proves least-privilege scope enforcement).
- **TLS / Let's Encrypt certificate failure on `/mcp`:** Caddy requires inbound TCP port `80` (for ACME HTTP-01) and port `443` open in `sg-app`, and Cloudflare DNS must be **DNS-only (`proxied=false`)** pointing to `APP_PUBLIC_IP`. External MCP clients (Claude/Codex) require a valid public CA certificate on port `443` (self-signed certificates are rejected).
