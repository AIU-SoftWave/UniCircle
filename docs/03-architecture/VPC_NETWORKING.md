# VPC, Compute & Network Isolation Architecture (`unicircle-vpc`)

- **Owner / Author:** `@Omaral-Mukhtar` (Area 2: AWS Compute & Networking)
- **Reviewers:** `@AbooSalh`, `@Slim-Hady`, `@yomnaElmenawy`, `@muhammedhanii`
- **Date:** `2026-12-10`
- **Status:** `Milestone 2 Architecture Specification (Pre-Scripting)`
- **Scope:** Core `R1` (EC2 Compute), `R2` (Custom VPC, Network & Security-Group Isolation), `R3` (IAM Access Control) · Planned Verification: `T1`, `T6`
- **Related Artifacts:**
  - [Detailed M2/M3 AWS Network & Security Diagram (LLD)](../05-diagrams/architecture-detailed-m2.png) ([PlantUML source](../05-diagrams/architecture-detailed-m2.puml))
  - [High-Level Cloud Architectures (HLD — Core & Bonus)](../05-diagrams/README.md) (`architecture-hld-core.png`, `architecture-hld-bonus.png`)
  - [ADR-000: Application Tech Stack (Proposed)](../04-adr/ADR-000-tech-stack.md)
  - [ADR-001: Compute Hosting Model (Proposed)](../04-adr/ADR-001-compute-ec2-vs-managed.md)
  - [ADR-002: Storage Split — EBS vs. S3 (Proposed)](../04-adr/ADR-002-storage-ebs-vs-s3.md)
  - [IAM Permission Matrix (`LabInstanceProfile`)](./IAM_MATRIX.md)
  - [Preliminary AWS Cost Estimate](../06-operations/COST_ESTIMATE.md)

> **Stack-Agnostic & Security Notice:** All technology selections in `ADR-000`–`ADR-002` are currently `Proposed`. This specification remains stack-agnostic (using `<DB_PORT>` for the database engine port, finalized upon `ADR-000` acceptance) and contains **zero real IPs, AWS Account IDs, credentials, or secrets**. Replace placeholders (`<OPERATOR_IP>/32`, `<EC2_APP_PUBLIC_IP>`, `<EC2_DB_PRIVATE_IP>`, `<S3_BUCKET>`, `<DB_PORT>`) only in untracked local environment files during live lab execution.

---

## 1. Architecture Overview & Topology Selection

UniCircle deploys inside a custom Amazon VPC (`unicircle-vpc`) in **`us-east-1`** (single Availability Zone **`us-east-1a`**; `us-west-2` permitted as the Learner Lab alternative) following [AWS Academy Learner Lab guardrails](../../.agents/rules/aws-learner-lab-guardrails.md). Placing both tiers in one Availability Zone eliminates cross-AZ data transfer charges, keeps App-to-DB latency minimal, and ensures AZ affinity for the EBS `gp3` data volume (`/mnt/db-data`) and `T5` snapshot restore drills.

![UniCircle Detailed AWS Network & Security Architecture (M2/M3 LLD)](../05-diagrams/architecture-detailed-m2.png)

### 1.1 Primary Topology: 2-EC2 Bonus Isolation Design

| Component | Host Name | Subnet & Placement | Instance & OS | Storage & IAM | Role in Architecture |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Public App Host** | `unicircle-app-ec2` | `unicircle-public-subnet` (`10.0.1.0/24`, `us-east-1a`) | `t3.small` (`CpuCredits=standard`), Amazon Linux 2023 | 8 GiB `gp3` root · **`LabInstanceProfile`** (`LabRole`) · IMDSv2 (`HttpTokens=required`, `HttpPutResponseHopLimit=2` for container SDK access) | Runs Docker Compose (`edge_net`): Reverse Proxy (`443`/`80`), Application Tier (Web UI + HTTP API), and optional M4 Bonus Remote MCP Server (`mcp_net`, `internal: true`). Also serves as on-demand SSH bastion. |
| **Private DB Host** | `unicircle-db-ec2` | `unicircle-private-subnet` (`10.0.2.0/24`, `us-east-1a`) | `t3.micro` (`CpuCredits=standard`), Amazon Linux 2023 | 8 GiB `gp3` root + **10 GiB `gp3` data volume** mounted at `/mnt/db-data` · IMDSv2 required · Optional `LabInstanceProfile` only if pulling staged artifacts via `vpce-s3` | Runs the Primary Database tier bound strictly to private IPv4 (`10.0.2.x:<DB_PORT>`). **No public IPv4**, no IGW route, reachable exclusively from `sg-app`. |

- **Cost Alignment (`[estimated]`):** Per [COST_ESTIMATE.md](../06-operations/COST_ESTIMATE.md), the 2-EC2 design totals **\$6.88** over 80 runtime hours / 1.5 months (`~$0.15` per 4-hour Learner Lab session), with `$0` NAT Gateway and `$0` Elastic IP charges.

### 1.2 Single-EC2 Core Fallback Topology

If AWS Academy Learner Lab restrictions block private-subnet provisioning, the architecture falls back cleanly to a **Single-EC2 Core Topology** while preserving every CSE363 network isolation invariant:

- **Placement:** Both the Application stack and the Primary Database container run on `unicircle-app-ec2` (`t3.small`, public subnet `10.0.1.0/24`) with the 10 GiB `gp3` EBS volume mounted at `/mnt/db-data`.
- **Container Isolation:** The Database container is attached **exclusively** to an internal Docker Compose network (`data_net` with `internal: true`) with **zero `ports:` published to the host** (`0.0.0.0`) and **zero inbound DB rules** on `sg-app`. The optional M4 MCP container remains on `mcp_net` (`internal: true`) and never attaches to `data_net`.
- **Private Subnet Retention (`R2`):** `unicircle-private-subnet` (`10.0.2.0/24`) and its local-only route table (`rtb-private`) are still provisioned in `unicircle-vpc` and documented as reserved internal-tier placement with zero route to `unicircle-igw`.
- **Cost Alignment (`[estimated]`):** **\$5.09** over 80 runtime hours / 1.5 months (`~$0.10` per 4-hour session).
- **Trigger Condition:** Activate this fallback **only if** live Milestone 2 testing in the Learner Lab proves that (a) **both** `vpce-s3` creation (`ec2:CreateVpcEndpoint`) **and** private-subnet golden AMI creation/launch (`ec2:CreateImage`) are blocked by Learner Lab SCPs, or (b) account credit limits require consolidating to a single running EC2 instance.

---

## 2. Custom VPC, Subnets & Route Tables (`unicircle-vpc`)

### 2.1 VPC Configuration & Mandatory Tagging

| Attribute | Value | Rationale |
| :--- | :--- | :--- |
| **VPC Name / CIDR** | `unicircle-vpc` · `10.0.0.0/16` | Dedicated RFC 1918 block providing 65,536 private IPs with clean `/24` tier separation. |
| **Region & AZ** | `us-east-1` (primary) · `us-east-1a` | Learner Lab allowed region; single AZ avoids cross-AZ charges and simplifies EBS attachment. |
| **DNS Settings** | `enableDnsSupport = true`, `enableDnsHostnames = true` | Required for VPC-internal DNS resolution, AWS service endpoints, and S3 Gateway VPC Endpoint routing. |
| **Internet Gateway** | `unicircle-igw` (attached to `unicircle-vpc`) | Enables public ingress/egress exclusively for `unicircle-public-subnet`. |
| **Mandatory Tags** | `Project=CSE363`, `ManagedBy=cli`, `Name=<resource-name>`, `Role=<vpc\|app\|db\|network>` | Enables deterministic discovery, IP refresh, and zero-orphan `R8`/`T7` teardown audits. |

### 2.2 Subnet Allocation

| Subnet Name | CIDR Block | Usable IPs | AZ | Auto-Assign Public IPv4 | Associated Route Table | Hosted Tier |
| :--- | :--- | :---: | :--- | :---: | :--- | :--- |
| `unicircle-public-subnet` | `10.0.1.0/24` | 251 | `us-east-1a` | **Enabled** (`true`) | `rtb-public` | `unicircle-app-ec2` (Reverse Proxy, App, optional M4 MCP, Bastion entry) |
| `unicircle-private-subnet` | `10.0.2.0/24` | 251 | `us-east-1a` | **Disabled** (`false`) | `rtb-private` | `unicircle-db-ec2` (Primary Database + EBS `/mnt/db-data`; reserved internal tier in fallback) |

### 2.3 Explicit Route Tables

#### `rtb-public` (Associated with `unicircle-public-subnet`)
| Destination | Target | Purpose |
| :--- | :--- | :--- |
| `10.0.0.0/16` | `local` | Private VPC routing between `10.0.1.0/24` (App) and `10.0.2.0/24` (DB) |
| `0.0.0.0/0` | `unicircle-igw` | Public HTTPS/HTTP ingress, restricted operator SSH, and outbound AWS API / update traffic |

#### `rtb-private` (Associated with `unicircle-private-subnet`)
| Destination | Target | Purpose |
| :--- | :--- | :--- |
| `10.0.0.0/16` | `local` | Private VPC communication exclusively with `unicircle-public-subnet` |
| `pl-63a5400a` *(S3 prefix list, `us-east-1`)* | `vpce-s3` *(Optional Gateway VPC Endpoint)* | Private `$0/hr` S3 access for offline container archive pulls and backups *(discover dynamically via `aws ec2 describe-prefix-lists` if deploying in `us-west-2`)* |
| `0.0.0.0/0` | **None (Explicitly Absent)** | Guarantees zero direct Internet ingress or egress from the private database tier |

### 2.4 Why NAT Gateways and Elastic IPs Are Intentionally Excluded

Per [.agents/rules/aws-learner-lab-guardrails.md](../../.agents/rules/aws-learner-lab-guardrails.md) and [COST_ESTIMATE.md](../06-operations/COST_ESTIMATE.md):

1. **No NAT Gateway:** A single zonal AWS NAT Gateway costs `$0.045/hour` (`~$32.85/month` idle) plus `$0.045/GB` data processing and a public IPv4 charge—nearly **5×** UniCircle's entire project budget (`$6.88`). Offline provisioning (Section 3) achieves full private-subnet isolation at **`$0`**.
2. **No Elastic IPs (EIPs):** Unassociated EIPs accrue idle charges (`$0.005/hour`) and are easy to orphan across 4-hour Learner Lab stop/start resets. Instead, `unicircle-app-ec2` uses an auto-assigned ephemeral public IPv4 (charged only while running) discovered dynamically via AWS CLI (Section 5).

---

## 3. Private Subnet Offline Provisioning & S3 Gateway VPC Endpoint

Because `unicircle-db-ec2` has **no public IPv4**, **no IGW route**, and **no NAT Gateway**, it cannot run `dnf install` or `docker pull` from the public Internet while in `10.0.2.0/24`. Two complementary `$0` Learner Lab-safe patterns solve this:

### 3.1 S3 Gateway VPC Endpoint (`vpce-s3` — `$0/hr`)

- **Mechanism:** Attach a **Gateway** VPC Endpoint (`com.amazonaws.<region>.s3`, type `Gateway`, **not** a paid Interface Endpoint) to `unicircle-vpc` and associate it with `rtb-private`. AWS automatically injects the regional S3 managed prefix list (`pl-63a5400a` in `us-east-1`) into `rtb-private`.
- **Offline Container Image & Artifact Workflow:**
  1. On a developer workstation or `unicircle-app-ec2` (which has Internet access), pull the pinned database container image approved by `ADR-000`, export it with `docker save <image>:<tag> | gzip > db-image.tar.gz`, and upload it to a private prefix in `s3://<S3_BUCKET>/infra/images/`.
  2. On `unicircle-db-ec2` (via Bastion SSH), pull the archive directly over the private AWS backbone using `aws s3 cp s3://<S3_BUCKET>/infra/images/db-image.tar.gz - | gunzip | docker load` (requires `LabInstanceProfile` attached and `sg-db` outbound `443/tcp -> pl-63a5400a`).
  3. The same endpoint also supports optional logical DB dump uploads to private S3 alongside `T5` EBS snapshots—without traffic ever touching the public Internet.
- **Learner Lab Check:** Verify `aws ec2 create-vpc-endpoint` permissions early in Milestone 2; if restricted by Learner Lab SCPs, rely exclusively on the Pre-Built Golden AMI workflow below.

### 3.2 Pre-Built Golden AMI Workflow

1. **Stage in Public Subnet:** Launch a temporary Amazon Linux 2023 `t3.micro` staging instance in `unicircle-public-subnet` (`10.0.1.0/24`) with a temporary SG allowing only `<OPERATOR_IP>/32` SSH and outbound `443/tcp`.
2. **Bake Runtime Dependencies:** Install OS security patches, Docker Engine + Compose plugin, and pull the pinned database image locally; configure `/mnt/db-data` mount directories and systemd/Docker auto-start; clear shell history and temporary files (zero secrets baked into the AMI).
3. **Create Tagged Golden AMI:** Stop the staging instance cleanly and run `aws ec2 create-image` tagged `Project=CSE363`, `Name=unicircle-db-golden-ami`, `ManagedBy=cli`.
4. **Launch Privately & Clean Up Staging:** Launch `unicircle-db-ec2` in `unicircle-private-subnet` (`10.0.2.0/24`) from the Golden AMI with `--no-associate-public-ip-address`, attach `sg-db` and the 10 GiB `gp3` EBS volume, then **terminate the staging instance immediately**. Record the Golden AMI and its backing EBS snapshot in the `R8` teardown inventory so they are deregistered/deleted after grading.

### 3.3 Two-Hop Bastion SSH Administrative Path (`ssh -J`)

Direct SSH from the Internet to `unicircle-db-ec2` is impossible (no public IP, no IGW route, `sg-db` rejects external sources). Administrative access (e.g., mounting `/mnt/db-data`, inspecting DB logs, executing `T5` restore drills) uses **OpenSSH `ProxyJump` (`-J`)** through `unicircle-app-ec2`:

```text
Cloud Operator (<OPERATOR_IP>/32)
  ──[22/tcp via IGW -> sg-app]──> unicircle-app-ec2 (10.0.1.x)
    ──[22/tcp via VPC local -> sg-db]──> unicircle-db-ec2 (10.0.2.x)
```

```bash
# Parameterized ProxyJump command — keeps the SSH private key on the operator workstation
# (NEVER copy *.pem private keys onto unicircle-app-ec2)
ssh -i "<PATH_TO_KEY.pem>" \
    -J "ec2-user@<EC2_APP_PUBLIC_IP>" \
    "ec2-user@<EC2_DB_PRIVATE_IP>"

# Tip when using -o IdentitiesOnly=yes without ssh-agent:
# Pass ProxyCommand explicitly so the identity file applies to both the bastion jump and private DB target
ssh -i "<PATH_TO_KEY.pem>" -o IdentitiesOnly=yes \
    -o ProxyCommand="ssh -i <PATH_TO_KEY.pem> -o IdentitiesOnly=yes -W %h:%p ec2-user@<EC2_APP_PUBLIC_IP>" \
    "ec2-user@<EC2_DB_PRIVATE_IP>"
```

- **Key Hygiene:** Using `ssh -J` (with `-i` resolved locally on the operator machine) ensures no `.pem` private key is ever stored on `unicircle-app-ec2`.
- **Hardening Option:** Between maintenance windows, the `22/tcp` rule on `sg-db` may be temporarily revoked via AWS CLI and re-authorized only when administrative access is needed.

---

## 4. Security Group Matrices (`sg-app` & `sg-db`) & Traffic Flows

AWS Security Groups are **stateful** (return traffic for any allowed inbound/outbound session is automatically permitted). Both Security Groups enforce least privilege with zero public database exposure. Because AWS reserves the `sg-*` prefix for Security Group IDs and forbids it in `--group-name`, provisioning scripts use AWS GroupNames `unicircle-sg-app` and `unicircle-sg-db` while applying `Name=sg-app` and `Name=sg-db` tags to match [`architecture-detailed-m2.puml`](../05-diagrams/architecture-detailed-m2.puml).

### 4.1 `sg-app` (AWS GroupName: `unicircle-sg-app`) — Public App EC2 (`unicircle-app-ec2`)

#### Inbound Rules (`sg-app`)
| Rule | Protocol / Port | Source | Purpose & Security Rationale |
| :--- | :--- | :--- | :--- |
| **HTTPS Ingress** | `TCP / 443` | `0.0.0.0/0` | Primary public entry point terminated by the Reverse Proxy (End User Web UI/API + optional M4 Bonus `/mcp` clients). |
| **HTTP Redirect** | `TCP / 80` | `0.0.0.0/0` | Redirects plaintext HTTP `301/308` to HTTPS `443` and supports automated TLS ACME HTTP-01 challenges. |
| **Operator SSH** | `TCP / 22` | `<OPERATOR_IP>/32` | Strictly scoped single-IP operator administration and Bastion entry; updated dynamically when operator IP changes. |
| **Database Port** | **NONE** | **DENIED (Implicit)** | **Invariant:** Zero DB port rules exist on `sg-app`; no database port is ever published on the public host. |

#### Outbound Rules (`sg-app`)
| Rule | Protocol / Port | Destination | Purpose & Security Rationale |
| :--- | :--- | :--- | :--- |
| **App-to-DB Traffic** | `TCP / <DB_PORT>` | **`sg-db`** *(SG-to-SG)* | Permits Application container queries to the Private DB EC2 over private VPC routing. |
| **Bastion SSH Jump** | `TCP / 22` | **`sg-db`** *(SG-to-SG)* | Permits two-hop `ssh -J` administrative sessions to `unicircle-db-ec2` when required. |
| **AWS APIs & Updates** | `TCP / 443` | `0.0.0.0/0` | Outbound HTTPS for Amazon S3 API (`LabInstanceProfile`), CloudWatch (`R8`), container registry pulls, ACME directory/certificate issuance, and OS security updates. |
| **VPC DNS Resolution** | `UDP/TCP / 53` | `10.0.0.2/32` | AWS VPC Route 53 Resolver for resolving S3, CloudWatch, container registries, and ACME endpoints. |

*(Note: Restricting outbound traffic on `sg-app` to the explicit rules above—rather than leaving the default `All traffic -> 0.0.0.0/0` rule—tightens egress posture. ACME HTTP-01 challenge validation arrives **inbound** on `80/tcp`, whereas outbound ACME registration/issuance uses `443/tcp` plus VPC DNS `53`. Optionally allow `UDP / 123 -> 169.254.169.123/32` (Amazon Time Sync Service) for AWS SigV4 clock accuracy, and scope outbound `80/tcp` narrowly only if a specific OS package mirror requires HTTP during bootstrap, documented in `infra/vpc/`.)*

### 4.2 `sg-db` (AWS GroupName: `unicircle-sg-db`) — Private DB EC2 (`unicircle-db-ec2`)

#### Inbound Rules (`sg-db`)
| Rule | Protocol / Port | Source | Purpose & Security Rationale |
| :--- | :--- | :--- | :--- |
| **Private DB Access** | `TCP / <DB_PORT>` | **`sg-app`** *(SG-to-SG ONLY)* | Accepts database connections strictly from instances holding `sg-app`. **Zero `0.0.0.0/0` or `::/0` rules.** |
| **Bastion SSH** | `TCP / 22` | **`sg-app`** *(SG-to-SG ONLY)* | Accepts on-demand `ssh -J` maintenance jumps strictly from `unicircle-app-ec2`. |

#### Outbound Rules (`sg-db`)
| Rule | Protocol / Port | Destination | Purpose & Security Rationale |
| :--- | :--- | :--- | :--- |
| **Offline S3 Gateway** *(Optional)* | `TCP / 443` | **`pl-63a5400a`** *(via `vpce-s3`)* | Allows pulling staged container archives or pushing backups to private S3 over the `$0/hr` Gateway VPC Endpoint without Internet access. |
| **VPC DNS Resolution** *(Optional)* | `UDP/TCP / 53` | `10.0.0.2/32` | Required when `vpce-s3` is enabled so `aws s3 cp` can resolve `s3.us-east-1.amazonaws.com` via the AWS VPC Route 53 Resolver. |
| **Public Internet** | **NONE** | **DENIED (Implicit + No Route)** | Zero `0.0.0.0/0` outbound rules; stateful responses to `sg-app` are allowed automatically. |

### 4.3 End-to-End Traffic Flows & Trust Boundaries

| # | Flow Name | Complete Path | Security & Isolation Controls |
| :---: | :--- | :--- | :--- |
| **1** | **End User HTTPS** | `End User Browser` → `unicircle-igw` → `sg-app (443/tcp; 80→443)` → `Reverse Proxy` → `edge_net` → `Application Tier` | TLS terminated at Reverse Proxy; internal app HTTP port is never exposed in `sg-app`. |
| **2** | **Operator SSH & Bastion** | `Operator (<OPERATOR_IP>/32)` → `unicircle-igw` → `sg-app (22/tcp)` → `unicircle-app-ec2` → *(optional `ssh -J`)* → `sg-db (22/tcp)` → `unicircle-db-ec2` | Restricted to `/32` operator IP; private key stays on operator machine (`ProxyJump`). |
| **3** | **App-to-DB (Private Tier)** | `Application Tier (10.0.1.x)` → `VPC local route (10.0.0.0/16)` → `sg-db (<DB_PORT>/tcp, SG-to-SG)` → `Primary Database (10.0.2.x)` → `EBS gp3 (/mnt/db-data)` | Traffic never leaves the private VPC; DB has no public IP, no IGW route, and rejects all non-`sg-app` sources. |
| **4** | **App-to-S3 & Presigned URLs** | **4a:** `Application Tier` → `IMDSv2 (LabInstanceProfile)` → `S3 API (443/tcp)` → `<S3_BUCKET>`<br>**4b:** `End User Browser` → short-lived **Presigned HTTPS URL** → `<S3_BUCKET>` | Zero static AWS keys in Git/Compose; S3 Block Public Access ON, Versioning ON, SSE enabled (`IAM_MATRIX.md`, `ADR-002`). |
| **5** | **Optional M4 Bonus MCP** *(Dashed)* | `AI Agent / Claude / Codex` → `unicircle-igw` → `sg-app (443/tcp)` → `Reverse Proxy (/mcp)` → `Remote MCP Server (mcp_net, internal: true)` → `Application HTTP API ONLY` | **Strict M4 Boundary ([mcp-security-standards.md](../../.agents/rules/mcp-security-standards.md)):** Even though the MCP container resides on `unicircle-app-ec2` (`sg-app`), placing it on a Docker network with **`internal: true`** strips its default gateway so it **has zero Layer-3 route out of the host to `10.0.2.0/24` or `sg-db`**. It receives **zero DB credentials** and enforces per-user Bearer token auth against the Application HTTP API exclusively. |
| **6** | **Offline DB Provisioning** *(Optional)* | `unicircle-db-ec2 (10.0.2.x)` → `rtb-private (pl-63a5400a)` → `vpce-s3 ($0/hr)` → `<S3_BUCKET>` | Private AWS network path; complements pre-built Golden AMI with zero NAT Gateway. |
| **7** | **Backups & Observability** | **7a:** `EBS gp3 (/mnt/db-data)` → `EBS Snapshots` (`R4`/`T5`)<br>**7b:** `unicircle-app-ec2` → `Amazon CloudWatch` (`R8` Operations/Observability, via `LabInstanceProfile`) | Short retention, tagged `Project=CSE363` for verified `R8` teardown. |

---

## 5. AWS Academy Learner Lab Reset & IP Refresh Runbook

AWS Academy Learner Lab automatically stops EC2 instances after each **~4-hour session**, invalidates local STS CLI credentials, and assigns a **new ephemeral public IPv4** to `unicircle-app-ec2` on restart. Execute this runbook at the start of every session (never commit live IPs or credentials to Git):

### Step 1: Refresh Local AWS CLI v2 Session & Validate Region
```bash
export AWS_REGION="us-east-1"   # Allowed: us-east-1 or us-west-2 only
# Paste fresh Learner Lab STS credentials into local untracked ~/.aws/credentials first
aws sts get-caller-identity --output table
```

### Step 2: Start Both Instances (DB First, Then App) & Wait for Health
```bash
DB_INSTANCE_ID="$(aws ec2 describe-instances --region "$AWS_REGION" \
  --filters 'Name=tag:Project,Values=CSE363' 'Name=tag:Name,Values=unicircle-db-ec2' \
            'Name=instance-state-name,Values=stopped,running' \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)"

APP_INSTANCE_ID="$(aws ec2 describe-instances --region "$AWS_REGION" \
  --filters 'Name=tag:Project,Values=CSE363' 'Name=tag:Name,Values=unicircle-app-ec2' \
            'Name=instance-state-name,Values=stopped,running' \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)"

# Start Private DB EC2 first so the database boots before the App host
aws ec2 start-instances --region "$AWS_REGION" --instance-ids "$DB_INSTANCE_ID"
aws ec2 wait instance-running --region "$AWS_REGION" --instance-ids "$DB_INSTANCE_ID"

# Start Public App EC2 and wait for full status checks on both hosts
aws ec2 start-instances --region "$AWS_REGION" --instance-ids "$APP_INSTANCE_ID"
aws ec2 wait instance-running --region "$AWS_REGION" --instance-ids "$APP_INSTANCE_ID"
aws ec2 wait instance-status-ok --region "$AWS_REGION" --instance-ids "$DB_INSTANCE_ID" "$APP_INSTANCE_ID"
```

### Step 3: Retrieve New Ephemeral Public IPv4 (App) & Verify Stable Private IPv4 (DB)
```bash
APP_PUBLIC_IP="$(aws ec2 describe-instances --region "$AWS_REGION" \
  --instance-ids "$APP_INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"

DB_PRIVATE_IP="$(aws ec2 describe-instances --region "$AWS_REGION" \
  --instance-ids "$DB_INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)"

echo "App Public IPv4 (ephemeral): ${APP_PUBLIC_IP}"
echo "DB Private IPv4 (stable):    ${DB_PRIVATE_IP}"
```
- **Private IP Stability Check:** In Amazon VPC, a private IPv4 address (`10.0.2.x`) attached to an instance's primary ENI **persists across stop/start cycles**, so the App's untracked `.env` `DB_HOST` value remains valid. Still verify `DB_PRIVATE_IP` matches the configured value after every start.

### Step 4: Refresh `<OPERATOR_IP>/32` SSH Rule on `sg-app` (If Operator IP Changed)
```bash
SG_APP_ID="$(aws ec2 describe-security-groups --region "$AWS_REGION" \
  --filters 'Name=tag:Project,Values=CSE363' 'Name=group-name,Values=unicircle-sg-app' \
  --query 'SecurityGroups[0].GroupId' --output text)"

MY_IP="$(curl -fsS https://checkip.amazonaws.com)/32"

# 1. Inspect existing TCP/22 rules on sg-app
EXISTING_SSH_CIDRS="$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_APP_ID" \
  --query 'SecurityGroups[0].IpPermissions[?FromPort==`22`].IpRanges[].CidrIp' --output text)"
echo "Existing TCP/22 CIDRs on sg-app: ${EXISTING_SSH_CIDRS:-<none>}"

# 2. Revoke stale <OLD_OPERATOR_IP>/32 (if different) and authorize current MY_IP idempotently
if [[ "<OLD_OPERATOR_IP>/32" != "$MY_IP" ]]; then
  aws ec2 revoke-security-group-ingress --region "$AWS_REGION" \
    --group-id "$SG_APP_ID" --protocol tcp --port 22 --cidr "<OLD_OPERATOR_IP>/32" 2>/dev/null || true
fi
if ! grep -qwF "$MY_IP" <<< "$EXISTING_SSH_CIDRS"; then
  aws ec2 authorize-security-group-ingress --region "$AWS_REGION" \
    --group-id "$SG_APP_ID" --protocol tcp --port 22 --cidr "$MY_IP"
fi
```

### Step 5: Verify Stack Recovery & Endpoint Health
1. Update any untracked local SSH config, DNS record (`${APP_DOMAIN}`), and client config with `${APP_PUBLIC_IP}`.
2. Verify `/mnt/db-data` is mounted and the DB container is healthy on `unicircle-db-ec2` via `ssh -J`.
3. Verify `docker compose ps` on `unicircle-app-ec2` (`restart: unless-stopped` should restore services automatically; run `docker compose up -d` if needed).
4. Confirm HTTPS reachability: `curl -fsSI "https://${APP_DOMAIN}/health"` (or `https://${APP_PUBLIC_IP}/health` with TLS verification flags matching the chosen cert strategy).

---

## 6. Planned `T6` Security & Network Isolation Verification Matrix

> **Execution Status:** All test cases below are **`Pending`** live AWS Academy Learner Lab deployment in Milestone 2/3. Per the [CSE363 Verification Evidence Skill](../../.agents/skills/cse363-verification-evidence/SKILL.md), **never fabricate command outputs**—execute each test against the live VPC, record UTC timestamps and redacted raw outputs in `docs/07-verification/`, and scrub all AWS Account IDs, tokens, keys, and personal IPs before committing.

| Test ID | Category & Goal | Source → Target | Parameterized Command Template | Expected Result | Planned Evidence Artifact |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **`T6-A1`** | **Allowed Path 1:** End-user HTTPS (`443/tcp`) reachability to App host + live App-to-DB connectivity over `<DB_PORT>/tcp` (`sg-app -> sg-db`) | External Client → `<EC2_APP_PUBLIC_IP>:443` → `unicircle-app-ec2` → `<EC2_DB_PRIVATE_IP>:<DB_PORT>` | `curl -fsS -i "https://${APP_DOMAIN}/health"`<br>*(plus authenticated read/write API check verifying DB round-trip)* | HTTP `200 OK` over TLS (`443/tcp`); HTTP `80/tcp` returns `301`/`308` redirect to HTTPS; health/API payload confirms DB connectivity. | `docs/07-verification/evidence/T6-A1-https-and-db-path.txt` |
| **`T6-A2`** | **Allowed Path 2:** Authorized operator SSH (`22/tcp`) from `<OPERATOR_IP>/32` and two-hop Bastion jump to Private DB EC2 | Operator (`<OPERATOR_IP>/32`) → `<EC2_APP_PUBLIC_IP>:22` → `<EC2_DB_PRIVATE_IP>:22` | `ssh -i "<KEY.pem>" -J "ec2-user@${APP_PUBLIC_IP}" "ec2-user@${DB_PRIVATE_IP}" "hostname && ip -4 -br addr && mountpoint /mnt/db-data"` | SSH login succeeds cleanly; output shows private subnet IP (`10.0.2.x`), zero public IP, and active `/mnt/db-data` EBS mount. | `docs/07-verification/evidence/T6-A2-bastion-ssh.txt` |
| **`T6-B1`** | **Blocked Path 1:** External DB port probe against both Public App EC2 and Private DB EC2 | External Client (`0.0.0.0/0`) → `<EC2_APP_PUBLIC_IP>:<DB_PORT>` & `<EC2_DB_PRIVATE_IP>:<DB_PORT>` | `nc -zv -w 5 "${APP_PUBLIC_IP}" "${DB_PORT}"`<br>`nmap -Pn -p "${DB_PORT}" "${APP_PUBLIC_IP}"`<br>`aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "${DB_INSTANCE_ID}" --query 'Reservations[0].Instances[0].PublicIpAddress'` | `nc` times out (`Operation timed out` / filtered); `nmap` reports `<DB_PORT>/tcp filtered`; DB instance `PublicIpAddress` is `None`. | `docs/07-verification/evidence/T6-B1-db-port-blocked.txt` |
| **`T6-B2`** | **Blocked Path 2:** Unauthorized SSH (`22/tcp`) from a source IP outside `<OPERATOR_IP>/32` | External Host (different public IP / mobile tether / teammate IP not in `sg-app`) → `<EC2_APP_PUBLIC_IP>:22` | `nc -zv -w 5 "${APP_PUBLIC_IP}" 22`<br>*(or `ssh -o ConnectTimeout=5 -i "<KEY.pem>" "ec2-user@${APP_PUBLIC_IP}"` from non-allowlisted IP)* | Connection drops / times out (`Connection timed out`); `sg-app` rejects all non-`<OPERATOR_IP>/32` SSH attempts. | `docs/07-verification/evidence/T6-B2-unauthorized-ssh-blocked.txt` |
| **`T6-B3`** | **Blocked Path 3:** Direct outbound public Internet attempt (`0.0.0.0/0`) from Private DB EC2 | `unicircle-db-ec2` (`10.0.2.x`) → Public Internet (`https://example.com:443`) | `ssh -i "<KEY.pem>" -J "ec2-user@${APP_PUBLIC_IP}" "ec2-user@${DB_PRIVATE_IP}" "curl -I --max-time 5 https://example.com; ip route"` | `curl` fails (`Connection timed out` / `Could not resolve host` — exit code non-zero); `rtb-private` inspection confirms zero `0.0.0.0/0` IGW/NAT route. | `docs/07-verification/evidence/T6-B3-private-egress-blocked.txt` |

### Supporting AWS CLI Audit Snapshot (Attached with `T6` Evidence)
When executing `T6`, also capture redacted JSON/table outputs of:
- `aws ec2 describe-route-tables --region "$AWS_REGION" --filters 'Name=tag:Project,Values=CSE363'` (proving `rtb-private` has no `0.0.0.0/0` route)
- `aws ec2 describe-security-groups --region "$AWS_REGION" --filters 'Name=tag:Project,Values=CSE363'` (proving `sg-db` references `sg-app` only, zero `0.0.0.0/0` DB rules, and `sg-app` SSH is `/32`-restricted)
- `aws ec2 describe-nat-gateways --region "$AWS_REGION"` and `aws ec2 describe-addresses --region "$AWS_REGION"` (proving zero NAT Gateways and zero Elastic IPs)
