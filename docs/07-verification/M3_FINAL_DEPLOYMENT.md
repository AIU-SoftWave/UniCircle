# Milestone C Verification Record — Final Full-Stack EC2 Deployment (Proxy + UI + API + DB on EBS)

- **Owner / Executor:** `@AbooSalh` (Issue `#55`, Milestone C live deployment)
- **Date (UTC):** `2026-12-17T06:34Z – 2026-12-17T06:53Z` *(live AWS Academy Learner Lab `us-east-1` / `us-east-1a` session)*
- **Linked Architecture & Infra Docs:** [`VPC_NETWORKING.md`](../03-architecture/VPC_NETWORKING.md) · [`STORAGE.md`](../03-architecture/STORAGE.md) · [`ADR-000`](../04-adr/ADR-000-tech-stack.md) · [`ADR-001`](../04-adr/ADR-001-compute-ec2-vs-managed.md) · [`ADR-002`](../04-adr/ADR-002-storage-ebs-vs-s3.md) · [`ADR-003`](../04-adr/ADR-003-iac-strategy.md) · [`ADR-006`](../04-adr/ADR-006-public-dns-cloudflare.md) · [`infra/README.md`](../../infra/README.md)
- **Prerequisite Evidence:** [`M2_APP_EC2_DEPLOYMENT.md`](./M2_APP_EC2_DEPLOYMENT.md) (`#26`) · [`M2_VPC_EC2_PROVISIONING.md`](./M2_VPC_EC2_PROVISIONING.md) (`#21`) · [`M2_EBS_S3_STORAGE.md`](./M2_EBS_S3_STORAGE.md) (`#22`) · [`M3_DOCKER_IMAGE_IMPROVEMENTS.md`](./M3_DOCKER_IMAGE_IMPROVEMENTS.md)
- **Deployment Configs Used:** [`compose.yaml`](../../compose.yaml) · [`infra/compose.app-ec2.yaml`](../../infra/compose.app-ec2.yaml) · [`infra/compose.db-ec2.yaml`](../../infra/compose.db-ec2.yaml) · [`infra/compose.ebs.yaml`](../../infra/compose.ebs.yaml) · [`infra/caddy/Caddyfile`](../../infra/caddy/Caddyfile) · [`infra/scripts/ec2-bootstrap.sh`](../../infra/scripts/ec2-bootstrap.sh) · [`infra/dns/update_dns.sh`](../../infra/dns/update_dns.sh)
- **Redacted Evidence Captures:** [`evidence/m3/55/01-instances-and-sgs.txt`](./evidence/m3/55/01-instances-and-sgs.txt) · [`02-ebs-mount-and-db-bootstrap.txt`](./evidence/m3/55/02-ebs-mount-and-db-bootstrap.txt) · [`03-dns-and-app-bootstrap.txt`](./evidence/m3/55/03-dns-and-app-bootstrap.txt) · [`04-https-tls-and-login.txt`](./evidence/m3/55/04-https-tls-and-login.txt) · [`05-verify-no-orphans.txt`](./evidence/m3/55/05-verify-no-orphans.txt)
- **CSE363 Scope:** `R1` (EC2 Application Delivery & Public HTTPS Endpoint), `R2` (VPC/SG Isolation), `R4` (EBS Persistence on `/mnt/db-data`), `R5` (S3 Bucket + CORS for browser uploads), `R6` (Multi-Container Compose Health & Logging), `R8` (Cost Awareness, Credit Hygiene & Teardown) · Milestone C acceptance evidence for `T1`, `T2`, `T3`, `T4`, `T7`
- **Overall Status:** **`PASS`** *(M3-FIN-1 through M3-FIN-7 passed live; M3-FIN-8 intentionally deferred because both instances are left running for the immediately following Milestone C verification tests)*

> **Credit Hygiene Note (`DEFERRED`):** Per the Milestone C test sequence, both EC2 instances (`unicircle-app-ec2` and `unicircle-db-ec2`) remain **running** at the end of this record so the next verification tests can execute immediately without an extra stop/start cycle. `infra/ops/verify_no_orphans.sh --allow-running` passed with zero orphaned resources (`05-verify-no-orphans.txt`).
>
> **Security & Redaction Audit (`PASS`):** Public EC2 IPv4 (`<EC2_APP_PUBLIC_IP>`), private EC2 IPv4s (`<EC2_APP_PRIVATE_IP>`, `<EC2_DB_PRIVATE_IP>`), AWS Account IDs (`<AWS_ACCOUNT_ID>`), operator CIDRs (`<OPERATOR_IP>/32`), the real domain (`<APP_DOMAIN>`), and Cloudflare zone name/ID (`<CF_ZONE_NAME>`, `<CF_ZONE_ID>`) are replaced with placeholders. Zero passwords, cookies, `.env` contents, `cloudflare.env` contents, API tokens, `.pem` keys, or session tokens appear in this document or its evidence files.

---

## 1. Deployment Summary & `[measured]` Metrics

| Metric / Parameter | Recorded Value | Evidence Tag | Notes |
| :--- | :--- | :---: | :--- |
| **Execution Window (UTC)** | `2026-12-17T06:34Z – 2026-12-17T06:53Z` | `[measured]` | Live AWS Academy Learner Lab session (`us-east-1` / `us-east-1a`); full stack up at `06:52:26Z` |
| **Topology** | 2-EC2 split (`unicircle-app-ec2` public + `unicircle-db-ec2` private) | `[measured]` | Custom VPC `vpc-04ead064ffb627d72` + `$0/hr` `vpce-08862f8971d304a28`; zero NAT Gateways, zero Elastic IPs |
| **App AMI / Instance Type / AZ** | `ami-0b371e9137cb26847` (`x86_64`) · `t3.small` · `us-east-1a` | `[measured]` | `i-06521d3f265c044db`, launched `2026-12-17T06:34:19+00:00` (`01-instances-and-sgs.txt`) |
| **DB AMI / Instance Type / AZ** | `ami-0b371e9137cb26847` (`x86_64`) · `t3.micro` · `us-east-1a` | `[measured]` | `i-09e81f11115a89f80`, launched `2026-12-17T06:34:24+00:00`, `PublicIpAddress: None` (`01-instances-and-sgs.txt`) |
| **Build & Bootstrap Timings** | DB `dnf`: `75s`; DB bootstrap: `13s`; App image build: `172s`; App bootstrap: `35s` | `[measured]` | DB packages installed over `vpce-s3` (`75 MB/s`); Compose healthy on both hosts (`02`, `03`) |
| **DNS A Record (`APP_DOMAIN`)** | Cloudflare DNS-only (`proxied=false`), TTL `60`, content `<EC2_APP_PUBLIC_IP>` | `[measured]` | Created via `infra/dns/update_dns.sh`; verified via Cloudflare DoH and `--dry-run` (`03-dns-and-app-bootstrap.txt`) |
| **TLS Certificate (Caddy / Let's Encrypt)** | `issuer=C=US, O=Let's Encrypt, CN=YE2` (`Dec 17 2026 – Mar 17 2027`) | `[measured]` | Automatic ACME issuance confirmed in `unicircle-proxy-1` logs and `openssl s_client` (`04-https-tls-and-login.txt`) |
| **Public Liveness (`GET https://<APP_DOMAIN>/health`)** | `HTTP 200` · `{"status":"ok"}` | `[measured]` | HTTP `http://<APP_DOMAIN>/health` returns `308 Permanent Redirect` to `https://<APP_DOMAIN>/health` (`04`) |
| **Blocked Readiness (`GET https://<APP_DOMAIN>/health/ready`)** | `HTTP 404` via Caddy; `HTTP 200` (`{"status":"ready","database":"ok"}`) on `127.0.0.1:8080` | `[measured]` | Readiness stays internal-only (`03`, `04`) |
| **Seeded Login & SPA Root** | `GET /` → `200`; `POST /api/auth/login` (`student1@example.test`) → `200`; `GET /api/users/me` → `200` | `[measured]` | Synthetic student user verified end-to-end across Caddy → API → private DB (`04-https-tls-and-login.txt`) |
| **`sg-app` & `sg-db` Inbound Rules** | `sg-app`: `80/443` from `0.0.0.0/0`, `22` from `<OPERATOR_IP>/32`; `sg-db`: `5432` & `22` from `sg-app` only | `[measured]` | Zero `8080/tcp`, zero `0.0.0.0/0` SSH, zero public DB rules (`01-instances-and-sgs.txt`) |
| **EBS Persistence Mount** | `/mnt/db-data` (`/dev/nvme1n1`, `ext4`, `9.8G`), `nofail` UUID in `/etc/fstab`; `/mnt/db-data/postgres` `0700` `70:70` | `[measured]` | Verified on `unicircle-db-ec2` (`02-ebs-mount-and-db-bootstrap.txt`) |
| **S3 Bucket + CORS** | `unicircle-cse363-<AWS_ACCOUNT_ID>-us-east-1`: Versioning `Enabled`, Block Public Access all `true`, CORS `AllowedOrigins: ["https://<APP_DOMAIN>"]` | `[measured]` | Verified via `aws s3api` (`01-instances-and-sgs.txt`) |
| **`docker ps` / Health (App EC2)** | `unicircle-api-1` (`healthy`, `127.0.0.1:8080->8080/tcp`) + `unicircle-proxy-1` (`healthy`, `80/443`) | `[measured]` | Verified via `docker compose ps` and `docker ps` (`03-dns-and-app-bootstrap.txt`) |
| **`docker ps` / Health (DB EC2)** | `unicircle-db-1` (`postgres:16-alpine`, `healthy`, `<EC2_DB_PRIVATE_IP>:5432->5432/tcp`) | `[measured]` | Verified via `docker compose ps` and `docker ps` (`02-ebs-mount-and-db-bootstrap.txt`) |
| **Orphan Audit (`verify_no_orphans.sh --allow-running`)** | `RESULT: PASS` (2 EC2, 3 EBS, 1 VPC, 1 S3, 1 VPCE, 0 EIPs, 0 T5 leftovers) | `[measured]` | Verified via `bash infra/ops/verify_no_orphans.sh --allow-running` (`05-verify-no-orphans.txt`) |
| **Post-Verification Credit Hygiene** | `DEFERRED` — instances intentionally left running for the next Milestone C test suite | `[measured]` | Will be stopped/torn down after T1–T8 tests finish |

---

## 2. Master Verification Matrix (Milestone C Final Deployment)

| Test ID | CSE363 Scope | Test Title | Status | Executed Date (UTC) | Executed By | Evidence Ref |
| :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| **`M3-FIN-1`** | `R1`, `R2`, `R4`, `R5` | Provision VPC → EC2 → Storage (EBS + S3 + CORS) from a fresh clone/config | **`PASS`** | `2026-12-17T06:34Z` | `@AbooSalh` | [`01-instances-and-sgs.txt`](./evidence/m3/55/01-instances-and-sgs.txt), [`05-verify-no-orphans.txt`](./evidence/m3/55/05-verify-no-orphans.txt) |
| **`M3-FIN-2`** | `R2`, `R4` | Mount EBS data volume at `/mnt/db-data` on the DB host (`mount_data_volume.sh`) | **`PASS`** | `2026-12-17T06:38Z` | `@AbooSalh` | [`02-ebs-mount-and-db-bootstrap.txt`](./evidence/m3/55/02-ebs-mount-and-db-bootstrap.txt) |
| **`M3-FIN-3`** | `R1` | Cloudflare DNS-only A record synced to the refreshed `APP_PUBLIC_IP` (`update_dns.sh`) | **`PASS`** | `2026-12-17T06:43Z` | `@AbooSalh` | [`03-dns-and-app-bootstrap.txt`](./evidence/m3/55/03-dns-and-app-bootstrap.txt) |
| **`M3-FIN-4`** | `R1`, `R4`, `R5`, `R6` | Clean bootstrap of both hosts + `docker compose up -d --build`; all containers healthy | **`PASS`** | `2026-12-17T06:52Z` | `@AbooSalh` | [`02-ebs-mount-and-db-bootstrap.txt`](./evidence/m3/55/02-ebs-mount-and-db-bootstrap.txt), [`03-dns-and-app-bootstrap.txt`](./evidence/m3/55/03-dns-and-app-bootstrap.txt) |
| **`M3-FIN-5`** | `R1`, `R5` | HTTPS certificate issued; `/health` → `200`, `/health/ready` → `404`, HTTP → `308`, seeded login → `200` | **`PASS`** | `2026-12-17T06:53Z` | `@AbooSalh` | [`04-https-tls-and-login.txt`](./evidence/m3/55/04-https-tls-and-login.txt) |
| **`M3-FIN-6`** | `R2`, `R3` | `sg-app` inbound limited to `80/443` public + `22/tcp` from `<OPERATOR_IP>/32`; `sg-db` from `sg-app` only | **`PASS`** | `2026-12-17T06:46Z` | `@AbooSalh` | [`01-instances-and-sgs.txt`](./evidence/m3/55/01-instances-and-sgs.txt) |
| **`M3-FIN-7`** | `R1`, `R8` | Record AMI ID / instance type / AZ for both hosts and pass orphan audit | **`PASS`** | `2026-12-17T06:47Z` | `@AbooSalh` | [`01-instances-and-sgs.txt`](./evidence/m3/55/01-instances-and-sgs.txt), [`05-verify-no-orphans.txt`](./evidence/m3/55/05-verify-no-orphans.txt) |
| **`M3-FIN-8`** | `R8` | Credit hygiene: stop both EC2 instances and confirm `stopped` state | **`DEFERRED`** | `N/A` | `@AbooSalh` | Left running intentionally for subsequent Milestone C tests (T1–T8) |

*(Note: full `T1`–`T8` sign-off rows live in `docs/07-verification/TEST_RECORD_TEMPLATE.md`; this document supplies deployment evidence that the coordinator consolidates there.)*

---

## 3. Executed Summary & Key Observations

1. **VPC, EC2, EBS, and S3 Provisioning (`M3-FIN-1`, `M3-FIN-2`):**
   - `provision_vpc.sh`, `provision_ec2.sh`, and `provision_storage.sh` provisioned custom VPC `vpc-04ead064ffb627d72` (`us-east-1a`), S3 Gateway VPC Endpoint `vpce-08862f8971d304a28`, `unicircle-app-ec2` (`t3.small`, `ami-0b371e9137cb26847`), `unicircle-db-ec2` (`t3.micro`, private, no public IPv4), 10 GiB encrypted `gp3` EBS volume mounted at `/mnt/db-data` (`ext4`, `nofail` UUID in `/etc/fstab`), and private versioned S3 bucket `unicircle-cse363-<AWS_ACCOUNT_ID>-us-east-1` with Block Public Access enabled and CORS restricted to `https://<APP_DOMAIN>`.
2. **Cloudflare DNS-Only A Record (`M3-FIN-3`):**
   - `infra/dns/update_dns.sh` created the DNS-only (`proxied=false`, TTL `60`) A record for `<APP_DOMAIN>` pointing to `<EC2_APP_PUBLIC_IP>`.
   - Public DNS-over-HTTPS (`cloudflare-dns.com`) confirmed `<APP_DOMAIN> -> <EC2_APP_PUBLIC_IP>`. Because the WSL workstation's local stub resolver retained a negative cache entry during the session, workstation `curl` probes used `--resolve <APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>` and `--resolve <APP_DOMAIN>:80:<EC2_APP_PUBLIC_IP>`.
   - `UPDATE_DNS="true"` was enabled in the local operator `config.env`, and `update_dns.sh` was updated to omit Cloudflare zone IDs from stdout logs (`--dry-run` verified clean).
3. **Private DB Host & App Host Bootstrap (`M3-FIN-4`):**
   - On `unicircle-db-ec2` (private subnet, zero NAT Gateway), `sudo dnf install -y docker git` completed in `75s` over `vpce-s3`. Docker Compose `v2.39.4`, a Git bundle of `main`, and `postgres:16-alpine` were staged via bastion SSH, and `ec2-bootstrap.sh --branch main --role db --db-ip <EC2_DB_PRIVATE_IP> --offline --env-file ~/.unicircle.env` brought `unicircle-db-1` to `healthy` in `13s` bound strictly to `<EC2_DB_PRIVATE_IP>:5432->5432/tcp` with `/mnt/db-data/postgres` (`0700`, `70:70`).
   - On `unicircle-app-ec2`, `unicircle-api:0.1` and `unicircle-proxy:0.1` built in `172s`, and `ec2-bootstrap.sh --branch main --role app --db-ip <EC2_DB_PRIVATE_IP> --env-file ~/.unicircle.env` brought both `unicircle-api-1` (`127.0.0.1:8080->8080/tcp`) and `unicircle-proxy-1` (`80/443`) to `healthy` in `35s`, confirming loopback `http://127.0.0.1:8080/health/ready` → `200` (`{"status":"ready","database":"ok"}`).
4. **Public HTTPS, TLS Certificate & Seeded Login (`M3-FIN-5`):**
   - Caddy automatically obtained a valid Let's Encrypt certificate (`issuer=C=US, O=Let's Encrypt, CN=YE2`, valid `Dec 17 2026 – Mar 17 2027`).
   - `GET https://<APP_DOMAIN>/health` → `200` (`{"status":"ok"}`); `GET https://<APP_DOMAIN>/health/ready` → `404`; `GET http://<APP_DOMAIN>/health` → `308 Permanent Redirect` to `https://<APP_DOMAIN>/health`.
   - `GET https://<APP_DOMAIN>/` → `200`; `POST https://<APP_DOMAIN>/api/auth/login` as `student1@example.test` → `200`; `GET https://<APP_DOMAIN>/api/users/me` → `200` (`{"email": "student1@example.test", "role": "student"}`).
5. **Security Groups, Host Identity & Orphan Audit (`M3-FIN-6`, `M3-FIN-7`):**
   - `unicircle-sg-app` allows inbound `80/tcp` and `443/tcp` from `0.0.0.0/0` and `22/tcp` from `<OPERATOR_IP>/32` only. `unicircle-sg-db` allows inbound `5432/tcp` and `22/tcp` from `unicircle-sg-app` (`sg-082963ab805c708e3`) only.
   - `bash infra/ops/verify_no_orphans.sh --allow-running` exited `0` with `RESULT: PASS — no orphaned CSE363 resources remain in us-east-1.`

### Live Host Identity Table (`[measured]`)

| Host (`Name` tag) | Instance ID | Instance Type | AZ | AMI ID | Architecture | Public IPv4 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `unicircle-app-ec2` | `i-06521d3f265c044db` | `t3.small` | `us-east-1a` | `ami-0b371e9137cb26847` | `x86_64` | `<EC2_APP_PUBLIC_IP>` |
| `unicircle-db-ec2` | `i-09e81f11115a89f80` | `t3.micro` | `us-east-1a` | `ami-0b371e9137cb26847` | `x86_64` | `None` (private) |

---

## 4. Individual Test Records (`TEST_RECORD_TEMPLATE.md` Format)

### Test Record: `M3-FIN-1 — Provision VPC, EC2, EBS, and S3/CORS`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R2`/`R4`/`R5`: the full 2-EC2 topology (custom VPC, public app EC2, private DB EC2, EBS data volume, private versioned SSE-S3 bucket with CORS for `https://<APP_DOMAIN>`) provisions cleanly from the documented scripts. |
| **Input / Steps** | Ran `./infra/vpc/provision_vpc.sh`, `./infra/ec2/provision_ec2.sh`, `./infra/storage/provision_storage.sh`, and audited live state via `aws ec2 describe-instances`, `aws s3api`, and `verify_no_orphans.sh --allow-running`. |
| **Expected Output** | All three scripts exit `0`; `infra/state.env` records VPC/subnet/SG/instance/EBS/bucket IDs; no NAT Gateway or Elastic IP created. |
| **Actual Result** | `[measured]` Custom VPC `vpc-04ead064ffb627d72`, `vpce-08862f8971d304a28`, 2 EC2 instances, 3 EBS volumes (2 root + 10 GiB data), and 1 private versioned S3 bucket with CORS `https://<APP_DOMAIN>` provisioned; 0 Elastic IPs, 0 NAT Gateways. |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17T06:34Z` |
| **Evidence Ref** | [`docs/07-verification/evidence/m3/55/01-instances-and-sgs.txt`](./evidence/m3/55/01-instances-and-sgs.txt), [`05-verify-no-orphans.txt`](./evidence/m3/55/05-verify-no-orphans.txt) |

### Test Record: `M3-FIN-2 — EBS Data Volume Mount on DB Host`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R4`: the dedicated EBS volume is formatted `ext4` (only if empty) and mounted persistently at `/mnt/db-data`. |
| **Input / Steps** | Ran `mount_data_volume.sh` on `unicircle-db-ec2` via bastion SSH; verified `findmnt /mnt/db-data`, `df -hT /mnt/db-data`, `/etc/fstab`, and `/mnt/db-data/postgres` ownership/permissions. |
| **Expected Output** | `/mnt/db-data` mounted from the EBS volume, UUID `/etc/fstab` entry with `nofail`. |
| **Actual Result** | `[measured]` `/dev/nvme1n1` (`ext4`, `9.8G`) mounted at `/mnt/db-data` with `UUID=83207e92-e401-4876-b1cf-00c1c567ad42 /mnt/db-data ext4 defaults,nofail,x-systemd.device-timeout=10 0 2` and `/mnt/db-data/postgres` (`drwx------`, `70:70`). |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17T06:38Z` |
| **Evidence Ref** | [`docs/07-verification/evidence/m3/55/02-ebs-mount-and-db-bootstrap.txt`](./evidence/m3/55/02-ebs-mount-and-db-bootstrap.txt) |

### Test Record: `M3-FIN-3 — Cloudflare DNS-Only A Record Sync`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`: `APP_DOMAIN` resolves to the current app EC2 public IPv4 through a DNS-only Cloudflare record (TTL 60, `proxied=false`). |
| **Input / Steps** | Ran `./infra/dns/update_dns.sh`, verified public resolution via Cloudflare DoH (`cloudflare-dns.com/dns-query`), enabled `UPDATE_DNS="true"` in operator `config.env`, and verified `./infra/dns/update_dns.sh --dry-run`. |
| **Expected Output** | Script creates/updates the record and confirms DNS-only `A` record points to `<EC2_APP_PUBLIC_IP>`; token and zone ID never printed. |
| **Actual Result** | `[measured]` DNS-only A record created (`TTL 60`, `proxied=false`); Cloudflare DoH returned `<EC2_APP_PUBLIC_IP>`; `--dry-run` confirmed `NO CHANGE` without printing token or zone ID. (WSL local stub resolver had a temporary negative cache, so workstation `curl` used `--resolve`.) |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17T06:43Z` |
| **Evidence Ref** | [`docs/07-verification/evidence/m3/55/03-dns-and-app-bootstrap.txt`](./evidence/m3/55/03-dns-and-app-bootstrap.txt) |

### Test Record: `M3-FIN-4 — Clean Bootstrap of Both Hosts and Compose Health`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R4`/`R5`/`R6`: `ec2-bootstrap.sh` deploys the DB host (`compose.yaml` + `infra/compose.ebs.yaml` + `infra/compose.db-ec2.yaml`) and the app host (`compose.yaml` + `infra/compose.app-ec2.yaml`, `docker compose up -d --build`) from a clean checkout. |
| **Input / Steps** | Staged offline artifacts on `unicircle-db-ec2` and ran `ec2-bootstrap.sh --branch main --role db --offline`; built and ran `ec2-bootstrap.sh --branch main --role app` on `unicircle-app-ec2`; captured `docker compose ps` and `docker ps` on both hosts. |
| **Expected Output** | Both hosts exit `0`; DB healthy bound to `<EC2_DB_PRIVATE_IP>:5432`, `proxy` + `api` healthy on the app host with API on `127.0.0.1:8080`. |
| **Actual Result** | `[measured]` DB host healthy in `13s` (`unicircle-db-1`, `<EC2_DB_PRIVATE_IP>:5432->5432/tcp`); App host built in `172s` and healthy in `35s` (`unicircle-api-1` on `127.0.0.1:8080`, `unicircle-proxy-1` on `80/443`); loopback `/health/ready` returned `200` (`{"status":"ready","database":"ok"}`). |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17T06:52Z` |
| **Evidence Ref** | [`docs/07-verification/evidence/m3/55/02-ebs-mount-and-db-bootstrap.txt`](./evidence/m3/55/02-ebs-mount-and-db-bootstrap.txt), [`03-dns-and-app-bootstrap.txt`](./evidence/m3/55/03-dns-and-app-bootstrap.txt) |

### Test Record: `M3-FIN-5 — Public HTTPS Endpoint via Caddy & Seeded Login`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R5`: Caddy obtains a Let's Encrypt certificate for `APP_DOMAIN`, redirects HTTP → HTTPS, serves `/health` and the SPA while blocking `/health/ready`, and authenticates `student1@example.test`. |
| **Input / Steps** | Inspected `unicircle-proxy-1` ACME logs and `openssl s_client` issuer; probed `/health`, `/health/ready`, `http://` redirect, `GET /`, `POST /api/auth/login` (`student1@example.test`), and `GET /api/users/me`. |
| **Expected Output** | Valid Let's Encrypt certificate; `/health` → `200` (`{"status":"ok"}`); `/health/ready` → `404` through proxy; `http://` → redirect to `https://`; login + `/api/users/me` → `200`. |
| **Actual Result** | `[measured]` Let's Encrypt `CN=YE2` issued; `/health` → `200`, `/health/ready` → `404`, `http://` → `308 Permanent Redirect`, `GET /` → `200`, `POST /api/auth/login` → `200`, `GET /api/users/me` → `200` (`student1@example.test`, role `student`). |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17T06:53Z` |
| **Evidence Ref** | [`docs/07-verification/evidence/m3/55/04-https-tls-and-login.txt`](./evidence/m3/55/04-https-tls-and-login.txt) |

### Test Record: `M3-FIN-6 — sg-app & sg-db Inbound Rules`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R2`/`R3`: `unicircle-sg-app` exposes only `80/tcp` and `443/tcp` to the Internet and `22/tcp` from `<OPERATOR_IP>/32` only; `unicircle-sg-db` accepts traffic only from `unicircle-sg-app`. |
| **Input / Steps** | Ran `aws ec2 describe-security-groups` for `unicircle-sg-app` and `unicircle-sg-db`. |
| **Expected Output** | `sg-app`: `80/tcp` + `443/tcp` from `0.0.0.0/0`, `22/tcp` from `<OPERATOR_IP>/32`; `sg-db`: `5432/tcp` + `22/tcp` from `sg-app` only. |
| **Actual Result** | `[measured]` Exact match on both security groups; zero `8080/tcp`, zero `0.0.0.0/0` SSH, zero public DB rules. |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17T06:46Z` |
| **Evidence Ref** | [`docs/07-verification/evidence/m3/55/01-instances-and-sgs.txt`](./evidence/m3/55/01-instances-and-sgs.txt) |

### Test Record: `M3-FIN-7 — Host Identity (AMI ID / Instance Type / AZ) & Orphan Audit`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R8`: record the exact AMI ID, instance type, and AZ for both hosts from live AWS output and confirm zero orphaned `Project=CSE363` resources. |
| **Input / Steps** | Ran `aws ec2 describe-instances` and `bash infra/ops/verify_no_orphans.sh --allow-running`. |
| **Expected Output** | Both hosts listed in `us-east-1a` with resolved AL2023 AMI ID (`ami-0b371e9137cb26847`), `t3.small` / `t3.micro`, DB host private; orphan audit returns `PASS`. |
| **Actual Result** | `[measured]` Both hosts confirmed in `us-east-1a` with `ami-0b371e9137cb26847`; `verify_no_orphans.sh --allow-running` exited `0` (`RESULT: PASS`). |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17T06:47Z` |
| **Evidence Ref** | [`docs/07-verification/evidence/m3/55/01-instances-and-sgs.txt`](./evidence/m3/55/01-instances-and-sgs.txt), [`05-verify-no-orphans.txt`](./evidence/m3/55/05-verify-no-orphans.txt) |

### Test Record: `M3-FIN-8 — Post-Verification Credit Hygiene`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R8`: stop both EC2 hosts after capturing evidence so Learner Lab credits are not consumed while idle. |
| **Input / Steps** | Intentionally deferred at the end of Issue `#55` because subsequent Milestone C verification tests (`T1`–`T8`) execute immediately against this live stack. |
| **Expected Output** | Instances stopped when the Milestone C test window concludes. |
| **Actual Result** | `DEFERRED` — both instances left running as instructed for the next verification tasks; zero orphaned resources confirmed via `verify_no_orphans.sh --allow-running`. |
| **Pass / Fail** | **`DEFERRED`** |
| **Date** | `2026-12-17T06:53Z` |
| **Evidence Ref** | [`docs/07-verification/evidence/m3/55/05-verify-no-orphans.txt`](./evidence/m3/55/05-verify-no-orphans.txt) |

---

## 5. Acceptance Criteria → Evidence Section Map (Issue `#55`)

| # | Acceptance Criterion (`#55`) | Recorded Evidence (Section / Test ID) | Status |
| :-: | :--- | :--- | :---: |
| 1 | **App reachable at the public endpoint during the lab session** | `M3-FIN-3`, `M3-FIN-5`: Cloudflare DNS-only A record active; Let's Encrypt cert issued; `https://<APP_DOMAIN>/health` → `200`, `/health/ready` → `404`, `http://` → `308`, `GET /` → `200`, seeded login → `200` (`03`, `04`) | **`PASS`** |
| 2 | **Redacted deploy logs, `docker ps`, health status committed** | `M3-FIN-1`, `M3-FIN-2`, `M3-FIN-4`, `M3-FIN-7`: bootstrap logs, `docker compose ps` & `docker ps` on both hosts, loopback `/health/ready` → `200`, host identity table, and `verify_no_orphans.sh --allow-running` → `PASS` (`01`–`05`) | **`PASS`** |
| 3 | **SG inbound limited to 80/443 + SSH from operator `/32`** | `M3-FIN-6`: `describe-security-groups` showing `unicircle-sg-app` (`80/tcp`, `443/tcp` from `0.0.0.0/0`; `22/tcp` from `<OPERATOR_IP>/32`) and `unicircle-sg-db` (`5432/tcp`, `22/tcp` from `sg-app` only) (`01`) | **`PASS`** |

---

## 6. Pre-Commit Redaction Checklist

- [x] Ephemeral public EC2 IPv4 replaced with `<EC2_APP_PUBLIC_IP>` (and the real domain with `<APP_DOMAIN>`, Cloudflare zone with `<CF_ZONE_NAME>`)
- [x] Private EC2 IPv4s replaced with `<EC2_APP_PRIVATE_IP>` and `<EC2_DB_PRIVATE_IP>`
- [x] Zero 12-digit AWS Account IDs, operator CIDRs, `.env`/`cloudflare.env` contents, Cloudflare API tokens/zone IDs, cookies, passwords, AWS keys, session tokens, or `.pem` contents
- [x] Only synthetic test data checked (`student1@example.test`; zero real student PII or user accounts)
- [x] Raw capture logs kept outside Git (`/tmp/opencode/raw/`) and redaction grep check passed with 0 matches
