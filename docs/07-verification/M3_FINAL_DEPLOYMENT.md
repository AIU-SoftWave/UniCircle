# Milestone C Verification Record — Final Full-Stack EC2 Deployment (Proxy + UI + API + DB on EBS)

- **Owner / Executor:** `@Omaral-Mukhtar`, `@yomnaElmenawy` (Issue `#55` assignees, Milestone C)
- **Date (UTC):** `PENDING` *(planned live run in an AWS Academy Learner Lab `us-east-1` session; replace with the real window)*
- **Linked Architecture & Infra Docs:** [`VPC_NETWORKING.md`](../03-architecture/VPC_NETWORKING.md) · [`STORAGE.md`](../03-architecture/STORAGE.md) · [`ADR-000`](../04-adr/ADR-000-tech-stack.md) · [`ADR-001`](../04-adr/ADR-001-compute-ec2-vs-managed.md) · [`ADR-002`](../04-adr/ADR-002-storage-ebs-vs-s3.md) · [`ADR-003`](../04-adr/ADR-003-iac-strategy.md) · [`ADR-006`](../04-adr/ADR-006-public-dns-cloudflare.md) · [`infra/README.md`](../../infra/README.md)
- **Prerequisite Evidence:** [`M2_APP_EC2_DEPLOYMENT.md`](./M2_APP_EC2_DEPLOYMENT.md) (`#26`) · [`M2_VPC_EC2_PROVISIONING.md`](./M2_VPC_EC2_PROVISIONING.md) (`#21`) · [`M2_EBS_S3_STORAGE.md`](./M2_EBS_S3_STORAGE.md) (`#22`) · [`M3_DOCKER_IMAGE_IMPROVEMENTS.md`](./M3_DOCKER_IMAGE_IMPROVEMENTS.md)
- **Deployment Configs Used:** [`compose.yaml`](../../compose.yaml) · [`infra/compose.app-ec2.yaml`](../../infra/compose.app-ec2.yaml) · [`infra/compose.db-ec2.yaml`](../../infra/compose.db-ec2.yaml) · [`infra/compose.ebs.yaml`](../../infra/compose.ebs.yaml) · [`infra/caddy/Caddyfile`](../../infra/caddy/Caddyfile) · [`infra/scripts/ec2-bootstrap.sh`](../../infra/scripts/ec2-bootstrap.sh) · [`infra/dns/update_dns.sh`](../../infra/dns/update_dns.sh)
- **CSE363 Scope:** `R1` (EC2 Application Delivery & Public HTTPS Endpoint), `R2` (VPC/SG Isolation), `R4` (EBS Persistence on `/mnt/db-data`), `R5` (S3 Bucket + CORS for browser uploads), `R6` (Multi-Container Compose Health & Logging), `R8` (Cost Awareness, Credit Hygiene & Teardown) · Milestone C acceptance evidence for `T1`, `T2`, `T3`, `T4`, `T7`
- **Overall Status:** **`PENDING`** *(skeleton only: no live run has been executed for this record yet; every result cell below is `PENDING` until a real Learner Lab deployment is captured and redacted)*

> **Credit Hygiene Note (`PENDING`):** Immediately after capturing the verified evidence below, stop both EC2 instances (`unicircle-app-ec2`, `unicircle-db-ec2`) via `./infra/ec2/manage_instances.sh stop` and confirm `stopped` state with `manage_instances.sh status`. Attach the real redacted timestamp and output.
>
> **Security & Redaction Audit (`PENDING`):** Replace public EC2 IPv4 (`<EC2_APP_PUBLIC_IP>`), private EC2 IPv4s (`<EC2_APP_PRIVATE_IP>`, `<EC2_DB_PRIVATE_IP>`), AWS Account IDs (`<AWS_ACCOUNT_ID>`), operator CIDRs (`<OPERATOR_IP>/32`), the real domain (`<APP_DOMAIN>`), instance/volume/bucket IDs as needed, and Cloudflare zone/record IDs with placeholders. Zero passwords, `.env` contents, `cloudflare.env` contents, API tokens, `.pem` keys, or session tokens may appear in this document.

---

## 1. Deployment Summary & `[measured]` Metrics

**All values are `PENDING`** until the planned command sequence in §3 is executed and the real (redacted) output is pasted into §2/§4.

| Metric / Parameter | Recorded Value | Evidence Tag | Notes |
| :--- | :--- | :---: | :--- |
| **Execution Window (UTC)** | `PENDING` | `PENDING` | Live AWS Academy Learner Lab session (`us-east-1` / `us-east-1a`) |
| **Topology** | `PENDING` | `PENDING` | Planned: 2-EC2 split (`unicircle-app-ec2` public + `unicircle-db-ec2` private); single-EC2 fallback documented in `infra/README.md` §5 |
| **App AMI / Instance Type / AZ** | `PENDING` | `PENDING` | From `provision_ec2.sh` output and `describe-instances` (§3.10); AMI ID is resolved dynamically from SSM (`AL2023_AMI_ID`) |
| **DB AMI / Instance Type / AZ** | `PENDING` | `PENDING` | Planned `t3.micro`, private subnet, no public IPv4 |
| **DNS A Record (`APP_DOMAIN`)** | `PENDING` | `PENDING` | Planned: Cloudflare DNS-only (`proxied=false`), TTL `60`, content `<EC2_APP_PUBLIC_IP>`, updated by `infra/dns/update_dns.sh --wait` (`ADR-006`) |
| **TLS Certificate (Caddy / Let's Encrypt HTTP-01)** | `PENDING` | `PENDING` | Wait for ACME issuance in `proxy` logs, then `curl -I https://<APP_DOMAIN>/health` |
| **Public Liveness (`GET https://<APP_DOMAIN>/health`)** | `PENDING` | `PENDING` | Expected `200` via Caddy (`§3.8`) |
| **Blocked Readiness (`GET https://<APP_DOMAIN>/health/ready`)** | `PENDING` | `PENDING` | Expected `404` via Caddy (`§3.8`); direct check on host loopback `127.0.0.1:8080` via SSH tunnel expected `200` |
| **`sg-app` Inbound Rules** | `PENDING` | `PENDING` | Expected: `80/tcp` and `443/tcp` from `0.0.0.0/0`, `22/tcp` from `<OPERATOR_IP>/32` only; no `8080/tcp` or `5432/tcp` |
| **EBS Persistence Mount** | `PENDING` | `PENDING` | Expected `/mnt/db-data` ext4 (`mount_data_volume.sh`), `/mnt/db-data/postgres` `0700` `70:70` |
| **S3 Bucket + CORS** | `PENDING` | `PENDING` | Private versioned bucket, Block Public Access ON, CORS `AllowedOrigins` = `https://<APP_DOMAIN>` (`provision_storage.sh`) |
| **`docker ps` / Health (App EC2)** | `PENDING` | `PENDING` | Expected `proxy` (`caddy:2-alpine`) + `api` (`unicircle-api`, healthy) |
| **`docker ps` / Health (DB EC2)** | `PENDING` | `PENDING` | Expected `db` (`postgres:16-alpine`, healthy) bound to `<EC2_DB_PRIVATE_IP>:5432` |
| **Post-Verification Credit Hygiene** | `PENDING` | `PENDING` | `./infra/ec2/manage_instances.sh stop` then read-only `status`; redacted output in §3.11 |

---

## 2. Master Verification Matrix (Milestone C Final Deployment)

| Test ID | CSE363 Scope | Test Title | Status | Executed Date (UTC) | Executed By | Evidence Ref |
| :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| **`M3-FIN-1`** | `R1`, `R2`, `R4`, `R5` | Provision VPC → EC2 → Storage (EBS + S3 + CORS) from a fresh clone/config | **`PENDING`** | `PENDING` | `PENDING` | §3.1–§3.4, §4 |
| **`M3-FIN-2`** | `R2`, `R4` | Mount EBS data volume at `/mnt/db-data` on the DB host (`mount_data_volume.sh`) | **`PENDING`** | `PENDING` | `PENDING` | §3.5, §4 |
| **`M3-FIN-3`** | `R1` | Cloudflare DNS-only A record synced to the refreshed `APP_PUBLIC_IP` (`update_dns.sh --wait`) | **`PENDING`** | `PENDING` | `PENDING` | §3.6, §4 |
| **`M3-FIN-4`** | `R1`, `R4`, `R5`, `R6` | Clean bootstrap of both hosts + `docker compose up -d --build`; both containers healthy | **`PENDING`** | `PENDING` | `PENDING` | §3.7, §4 |
| **`M3-FIN-5`** | `R1`, `R5` | HTTPS certificate issued; `curl -I https://<APP_DOMAIN>/health` → `200`, `/health/ready` → `404` | **`PENDING`** | `PENDING` | `PENDING` | §3.8, §4 |
| **`M3-FIN-6`** | `R2`, `R3` | `sg-app` inbound limited to `80/443` public + `22/tcp` from `<OPERATOR_IP>/32` only | **`PENDING`** | `PENDING` | `PENDING` | §3.9, §4 |
| **`M3-FIN-7`** | `R1`, `R8` | Record AMI ID / instance type / AZ for both hosts from live AWS output | **`PENDING`** | `PENDING` | `PENDING` | §3.10, §4 |
| **`M3-FIN-8`** | `R8` | Credit hygiene: stop both EC2 instances and confirm `stopped` state | **`PENDING`** | `PENDING` | `PENDING` | §3.11, §4 |

*(Note: full `T1`–`T8` sign-off rows live in `docs/07-verification/TEST_RECORD_TEMPLATE.md`; this document supplies deployment evidence that the coordinator consolidates there.)*

---

## 3. Planned Command Sequence (`PENDING` — fill with real redacted captures)

> Run from the repository root on the operator workstation after `git clone` / `git switch infra/55-final-ec2-deploy` (or `main` once merged). Every command below is **planned**; none of the outputs exist yet.

### 3.1 Preconditions & Local Preparation (`PENDING`)

```bash
cp infra/config.env.example infra/config.env
chmod 600 infra/config.env
# Edit infra/config.env: KEY_NAME, OPERATOR_CIDR="<OPERATOR_IP>/32", AWS_REGION="us-east-1",
# APP_DOMAIN="<APP_DOMAIN>" (bare hostname under CF_ZONE_NAME), UPDATE_DNS="false" (or "true" after §3.6).

mkdir -p ~/.config/unicircle
cp infra/dns/cloudflare.env.example ~/.config/unicircle/cloudflare.env
chmod 600 ~/.config/unicircle/cloudflare.env
# Edit ~/.config/unicircle/cloudflare.env: CF_API_TOKEN=<scoped Zone:Read + Zone.DNS:Edit token>,
# CF_ZONE_NAME="<ZONE_NAME>", APP_DOMAIN="<APP_DOMAIN>" (never commit this file).

aws sts get-caller-identity --query Account --output text   # expect <AWS_ACCOUNT_ID> (redact)
```

### 3.2 Provision VPC, Subnets, Route Tables, `vpce-s3` & Security Groups (`PENDING`)

```bash
./infra/vpc/provision_vpc.sh
```

**Expected:** idempotent creation/reuse of `unicircle-vpc`, IGW, public/private subnets, route tables, `vpce-s3`, `unicircle-sg-app`, `unicircle-sg-db`; resource IDs written to gitignored `infra/state.env`.

### 3.3 Provision EC2 Compute (`PENDING`)

```bash
./infra/ec2/provision_ec2.sh
source infra/state.env
printf 'APP_PUBLIC_IP=%s\nAPP_PRIVATE_IP=%s\nDB_PRIVATE_IP=%s\n' "$APP_PUBLIC_IP" "$APP_PRIVATE_IP" "$DB_PRIVATE_IP"  # redact before pasting
```

**Expected:** latest Amazon Linux 2023 AMI resolved via SSM, `unicircle-app-ec2` (`t3.small`) and `unicircle-db-ec2` (`t3.micro`) running in `us-east-1a`; `APP_PUBLIC_IP` and private IPs saved in `infra/state.env`.

### 3.4 Provision Storage: EBS + S3 Bucket + CORS (`PENDING`)

```bash
./infra/storage/provision_storage.sh
```

**Expected:** 10 GiB encrypted `gp3` EBS volume attached to the DB host; private versioned SSE-S3 bucket with Block Public Access ON; CORS `AllowedOrigins` limited to `https://<APP_DOMAIN>` (re-run `./infra/storage/provision_storage.sh --cors-only` if `APP_DOMAIN` changes).

### 3.5 Mount the EBS Data Volume on the DB Host (`PENDING`)

```bash
source infra/state.env
KEY_PATH="<PATH_TO_KEY.pem>"
scp -i "$KEY_PATH" -o ProxyJump="ec2-user@$APP_PUBLIC_IP" \
    infra/storage/mount_data_volume.sh "ec2-user@$DB_PRIVATE_IP:~/"
ssh -i "$KEY_PATH" -o ProxyJump="ec2-user@$APP_PUBLIC_IP" \
    "ec2-user@$DB_PRIVATE_IP" "bash ~/mount_data_volume.sh $EBS_DATA_VOLUME_ID"
ssh -i "$KEY_PATH" -o ProxyJump="ec2-user@$APP_PUBLIC_IP" \
    "ec2-user@$DB_PRIVATE_IP" "findmnt /mnt/db-data && df -hT /mnt/db-data && grep '/mnt/db-data' /etc/fstab"
```

**Expected:** volume formatted `ext4` only if empty, mounted at `/mnt/db-data`, UUID entry with `nofail` in `/etc/fstab`; do **not** pre-create `/mnt/db-data/postgres` (the bootstrap script creates it).

### 3.6 Publish / Refresh the Cloudflare DNS-Only A Record (`PENDING`)

```bash
./infra/dns/update_dns.sh --dry-run          # read-only plan; IPs redacted
./infra/dns/update_dns.sh --wait             # create/update A record (proxied=false, TTL 60), wait for resolution
```

**Expected:** `DRY RUN ... CREATE|UPDATE A record <APP_DOMAIN> ... (TTL 60, proxied=false)` followed by a real log line `Created/Updated DNS-only A record <APP_DOMAIN> -> <EC2_APP_PUBLIC_IP>` and `DNS propagation confirmed: <APP_DOMAIN> resolves to <EC2_APP_PUBLIC_IP>.` After each later lab restart, enable `UPDATE_DNS="true"` in `infra/config.env` so `./infra/ec2/manage_instances.sh start` runs `update_dns.sh --wait` automatically. At teardown, run `./infra/dns/update_dns.sh --delete`.

### 3.7 Bootstrap Both Hosts and Start the Full Stack (`PENDING`)

Prepare the private DB host (Git/Docker/Compose checkout + staged `postgres:16-alpine` image, or a prebuilt Golden AMI) exactly as described in `infra/README.md` §6, because the private subnet has no NAT egress. Prepare the untracked `~/.unicircle.env` (`chmod 600`) on each host from `.env.example` with `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `S3_BUCKET` (from `S3_BUCKET_NAME`), `AWS_REGION`, `APP_DOMAIN=<APP_DOMAIN>`, `AUTH_COOKIE_SECURE=true`, `SEED_SAMPLE_DATA=false`; never paste its contents into this record.

```bash
# Stage the bootstrap script to the app host and the DB host (via the app host as bastion):
scp -i "$KEY_PATH" infra/scripts/ec2-bootstrap.sh "ec2-user@$APP_PUBLIC_IP:~/"
scp -i "$KEY_PATH" -o ProxyJump="ec2-user@$APP_PUBLIC_IP" \
    infra/scripts/ec2-bootstrap.sh "ec2-user@$DB_PRIVATE_IP:~/"

# 1) Private DB EC2 first (uses compose.yaml + infra/compose.ebs.yaml + infra/compose.db-ec2.yaml):
ssh -i "$KEY_PATH" -o ProxyJump="ec2-user@$APP_PUBLIC_IP" "ec2-user@$DB_PRIVATE_IP" \
  "bash ~/ec2-bootstrap.sh --branch infra/55-final-ec2-deploy --role db --db-ip $DB_PRIVATE_IP --offline --env-file ~/.unicircle.env"

# 2) Public App EC2 (uses compose.yaml + infra/compose.app-ec2.yaml; builds the API image):
ssh -i "$KEY_PATH" "ec2-user@$APP_PUBLIC_IP" \
  "bash ~/ec2-bootstrap.sh --branch infra/55-final-ec2-deploy --role app --db-ip $DB_PRIVATE_IP --env-file ~/.unicircle.env"
```

Equivalent explicit Compose commands (what the bootstrap runs; `docker compose up -d --build` on the app host):

```bash
# On unicircle-db-ec2 (private):
sudo env EC2_DB_IP="$DB_PRIVATE_IP" docker compose --env-file ~/.unicircle.env \
  -f compose.yaml -f infra/compose.ebs.yaml -f infra/compose.db-ec2.yaml up -d
# On unicircle-app-ec2 (public):
sudo env EC2_DB_IP="$DB_PRIVATE_IP" APP_BIND_IP=127.0.0.1 docker compose --env-file ~/.unicircle.env \
  -f compose.yaml -f infra/compose.app-ec2.yaml up -d --build
```

**Expected:** `ec2-bootstrap.sh` exits `0` on both hosts after `pg_isready` (DB) and the loopback `/health/ready` probe (App); `docker compose ps` shows DB `healthy` on `<EC2_DB_PRIVATE_IP>:5432->5432/tcp` and on the app host `proxy` + `api` (healthy, API bound to `127.0.0.1:8080`).

### 3.8 Wait for the Certificate and Probe the Public HTTPS Endpoints (`PENDING`)

```bash
# Wait for Caddy / Let's Encrypt HTTP-01 issuance (watch proxy logs on the app host):
ssh -i "$KEY_PATH" "ec2-user@$APP_PUBLIC_IP" \
  "sudo docker compose -f compose.yaml -f infra/compose.app-ec2.yaml logs --tail=80 proxy"
# Poll until the certificate is issued and the endpoint answers:
curl -sS -o /dev/null -w '%{http_code}\n' "https://<APP_DOMAIN>/health"

# Required captures:
curl -I "https://<APP_DOMAIN>/health"        # expect HTTP/2 200
curl -I "https://<APP_DOMAIN>/health/ready"  # expect HTTP/2 404 (blocked at Caddy)
curl -fsS "https://<APP_DOMAIN>/health"      # expect {"status":"ok"}
```

**Expected (`[measured]` once run):** valid Let's Encrypt certificate for `<APP_DOMAIN>` (TLS handshake succeeds over DNS-only Cloudflare record), `GET /health` → `200`, `GET /health/ready` → `404` through the proxy (readiness stays internal; verify `200` on the host via `SSH -L 8080:127.0.0.1:8080` or `docker compose exec`).

### 3.9 Verify `sg-app` Inbound Rules (`PENDING`)

```bash
aws ec2 describe-security-groups --region us-east-1 \
  --filters "Name=tag:Project,Values=CSE363" "Name=group-name,Values=unicircle-sg-app" \
  --query 'SecurityGroups[].IpPermissions[?IpProtocol==`tcp`].[FromPort,ToPort,IpRanges[].CidrIp]' --output table
```

**Expected (`[measured]` once run):** only `80/tcp` and `443/tcp` open to `0.0.0.0/0`, and `22/tcp` open to `<OPERATOR_IP>/32` only; no `8080/tcp`, no `5432/tcp`, no `0.0.0.0/0` SSH rule (redact operator IP before pasting).

### 3.10 Record AMI ID / Instance Type / AZ (`PENDING`)

```bash
aws ec2 describe-instances --region us-east-1 \
  --filters "Name=tag:Project,Values=CSE363" "Name=instance-state-name,Values=running" \
  --query 'Reservations[].Instances[].[Tags[?Key==`Name`]|[0].Value,InstanceId,InstanceType,Placement.AvailabilityZone,ImageId,Architecture,PublicIpAddress]' \
  --output table
```

**Expected table (`PENDING` — paste redacted output):**

| Host (`Name` tag) | Instance ID | Instance Type | AZ | AMI ID | Architecture | Public IPv4 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `unicircle-app-ec2` | `PENDING` | `PENDING` | `PENDING` | `PENDING` | `PENDING` | `<EC2_APP_PUBLIC_IP>` |
| `unicircle-db-ec2` | `PENDING` | `PENDING` | `PENDING` | `PENDING` | `PENDING` | `None` (private) |

### 3.11 Credit Hygiene Stop (`PENDING`)

```bash
./infra/ec2/manage_instances.sh stop
./infra/ec2/manage_instances.sh status   # read-only proof both instances are stopped, PublicIpAddress None
```

**Expected:** both `unicircle-app-ec2` and `unicircle-db-ec2` report `stopped` with `PublicIpAddress: None`; the EBS volume and Cloudflare record remain in place (delete the record at teardown with `./infra/dns/update_dns.sh --delete`).

---

## 4. Individual Test Records (`TEST_RECORD_TEMPLATE.md` Format) — ALL `PENDING`

### Test Record: `M3-FIN-1 — Provision VPC, EC2, EBS, and S3/CORS`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R2`/`R4`/`R5`: the full 2-EC2 topology (custom VPC, public app EC2, private DB EC2, EBS data volume, private versioned SSE-S3 bucket with CORS for `https://<APP_DOMAIN>`) provisions cleanly from the documented scripts. |
| **Input / Steps** | Run `./infra/vpc/provision_vpc.sh`, `./infra/ec2/provision_ec2.sh`, `./infra/storage/provision_storage.sh` (§3.2–§3.4). |
| **Expected Output** | All three scripts exit `0`; `infra/state.env` records VPC/subnet/SG/instance/EBS/bucket IDs; no NAT Gateway or Elastic IP created. |
| **Actual Result** | `PENDING` |
| **Pass / Fail** | `PENDING` |
| **Date** | `PENDING` |
| **Evidence Ref** | `docs/07-verification/M3_FINAL_DEPLOYMENT.md` §3.2–§3.4 |

### Test Record: `M3-FIN-2 — EBS Data Volume Mount on DB Host`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R4`: the dedicated EBS volume is formatted `ext4` (only if empty) and mounted persistently at `/mnt/db-data`. |
| **Input / Steps** | Copy and run `infra/storage/mount_data_volume.sh $EBS_DATA_VOLUME_ID` on `unicircle-db-ec2`; check `findmnt`, `df -hT`, `/etc/fstab` (§3.5). |
| **Expected Output** | `/mnt/db-data` mounted from the EBS volume, UUID `/etc/fstab` entry with `nofail`. |
| **Actual Result** | `PENDING` |
| **Pass / Fail** | `PENDING` |
| **Date** | `PENDING` |
| **Evidence Ref** | `docs/07-verification/M3_FINAL_DEPLOYMENT.md` §3.5 |

### Test Record: `M3-FIN-3 — Cloudflare DNS-Only A Record Sync`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`: `APP_DOMAIN` resolves to the current app EC2 public IPv4 through a DNS-only Cloudflare record (TTL 60, `proxied=false`). |
| **Input / Steps** | Run `./infra/dns/update_dns.sh --dry-run` then `./infra/dns/update_dns.sh --wait` (§3.6); confirm record type `A`, TTL `60`, proxied off, and resolution from the workstation. |
| **Expected Output** | Script creates/updates the record and confirms `APP_DOMAIN` resolves to `<EC2_APP_PUBLIC_IP>`; token never printed. |
| **Actual Result** | `PENDING` |
| **Pass / Fail** | `PENDING` |
| **Date** | `PENDING` |
| **Evidence Ref** | `docs/07-verification/M3_FINAL_DEPLOYMENT.md` §3.6 |

### Test Record: `M3-FIN-4 — Clean Bootstrap of Both Hosts and Compose Health`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R4`/`R5`/`R6`: `ec2-bootstrap.sh` deploys the DB host (`compose.yaml` + `infra/compose.ebs.yaml` + `infra/compose.db-ec2.yaml`) and the app host (`compose.yaml` + `infra/compose.app-ec2.yaml`, `docker compose up -d --build`) from a clean checkout. |
| **Input / Steps** | Run `ec2-bootstrap.sh --role db` then `--role app` (§3.7); capture `sudo docker compose ps` / `docker ps` on both hosts and the redacted bootstrap tails. |
| **Expected Output** | Both hosts exit `0`; DB healthy bound to `<EC2_DB_PRIVATE_IP>:5432`, `proxy` + `api` healthy on the app host with API on `127.0.0.1:8080`; migration `001_initial_schema.sql` (and later migrations) applied. |
| **Actual Result** | `PENDING` |
| **Pass / Fail** | `PENDING` |
| **Date** | `PENDING` |
| **Evidence Ref** | `docs/07-verification/M3_FINAL_DEPLOYMENT.md` §3.7 |

### Test Record: `M3-FIN-5 — Public HTTPS Endpoint via Caddy`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R5`: Caddy obtains a Let's Encrypt certificate over HTTP-01 for `APP_DOMAIN` and serves `/health` while blocking `/health/ready`. |
| **Input / Steps** | Watch `proxy` logs for ACME issuance, then `curl -I https://<APP_DOMAIN>/health` (expect `200`) and `curl -I https://<APP_DOMAIN>/health/ready` (expect `404`) (§3.8). |
| **Expected Output** | Valid certificate; `/health` → `200` (`{"status":"ok"}`); `/health/ready` → `404` through the proxy; host-loopback `/health/ready` → `200`. |
| **Actual Result** | `PENDING` |
| **Pass / Fail** | `PENDING` |
| **Date** | `PENDING` |
| **Evidence Ref** | `docs/07-verification/M3_FINAL_DEPLOYMENT.md` §3.8 |

### Test Record: `M3-FIN-6 — sg-app Inbound Rules Limited to 80/443 + Operator SSH /32`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R2`/`R3`: `unicircle-sg-app` exposes only `80/tcp` and `443/tcp` to the Internet and `22/tcp` from `<OPERATOR_IP>/32` only. |
| **Input / Steps** | Run the read-only `aws ec2 describe-security-groups` command in §3.9. |
| **Expected Output** | Exactly `80/tcp` + `443/tcp` from `0.0.0.0/0`, `22/tcp` from `<OPERATOR_IP>/32`; no other public ports. |
| **Actual Result** | `PENDING` |
| **Pass / Fail** | `PENDING` |
| **Date** | `PENDING` |
| **Evidence Ref** | `docs/07-verification/M3_FINAL_DEPLOYMENT.md` §3.9 |

### Test Record: `M3-FIN-7 — Host Identity (AMI ID / Instance Type / AZ)`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`: record the exact AMI ID, instance type and Availability Zone for both hosts from live AWS output. |
| **Input / Steps** | Run the read-only `aws ec2 describe-instances` command in §3.10 and fill the table. |
| **Expected Output** | Both hosts listed in `us-east-1a` with their resolved AL2023 AMI IDs and configured instance types (`t3.small` app, `t3.micro` db); DB host has no public IPv4. |
| **Actual Result** | `PENDING` |
| **Pass / Fail** | `PENDING` |
| **Date** | `PENDING` |
| **Evidence Ref** | `docs/07-verification/M3_FINAL_DEPLOYMENT.md` §3.10 |

### Test Record: `M3-FIN-8 — Post-Verification Credit Hygiene`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R8`: stop both EC2 hosts immediately after capturing evidence so Learner Lab credits are not consumed while idle. |
| **Input / Steps** | Run `./infra/ec2/manage_instances.sh stop` and read-only `./infra/ec2/manage_instances.sh status` (§3.11). |
| **Expected Output** | Both instances `stopped` with `PublicIpAddress: None`; EBS volume and DNS record preserved. |
| **Actual Result** | `PENDING` |
| **Pass / Fail** | `PENDING` |
| **Date** | `PENDING` |
| **Evidence Ref** | `docs/07-verification/M3_FINAL_DEPLOYMENT.md` §3.11 |

---

## 5. Acceptance Criteria → Evidence Section Map (Issue `#55`)

| # | Acceptance Criterion (`#55`) | Planned Evidence (Section / Test ID) | Status |
| :-: | :--- | :--- | :---: |
| 1 | **App reachable at the public endpoint during the lab session** | §3.6 + §3.8 `curl -I https://<APP_DOMAIN>/health` (`200`) and `/health/ready` (`404`); certificate issuance in `proxy` logs; `M3-FIN-3`, `M3-FIN-5` | `PENDING` |
| 2 | **Redacted deploy logs, `docker ps`, health status committed** | §3.7 bootstrap tails + `docker ps`/`docker compose ps` on both hosts (DB healthy, `proxy` + `api` healthy); §3.8 `/health` payload; §3.10 host table; `M3-FIN-1`, `M3-FIN-4`, `M3-FIN-5`, `M3-FIN-7` | `PENDING` |
| 3 | **SG inbound limited to 80/443 + SSH from operator `/32`** | §3.9 `describe-security-groups` redacted table showing only `80/tcp`, `443/tcp` from `0.0.0.0/0` and `22/tcp` from `<OPERATOR_IP>/32`; `M3-FIN-6` | `PENDING` |

---

## 6. Pre-Commit Redaction Checklist

- [ ] Ephemeral public EC2 IPv4 replaced with `<EC2_APP_PUBLIC_IP>` (and the real domain with `<APP_DOMAIN>`)
- [ ] Private EC2 IPv4s replaced with `<EC2_APP_PRIVATE_IP>` and `<EC2_DB_PRIVATE_IP>`
- [ ] Zero 12-digit AWS Account IDs, operator CIDRs, `.env`/`cloudflare.env` contents, Cloudflare API tokens, passwords, AWS keys, session tokens, or `.pem` contents
- [ ] Only synthetic test data checked (zero real student PII or user accounts)
- [ ] Raw capture logs removed and `gitleaks detect --source . --redact --no-banner` passed with 0 leaks
