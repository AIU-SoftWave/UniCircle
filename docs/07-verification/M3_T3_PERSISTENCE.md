# Milestone C Verification Record — T3: Data Persistence Across Container Recreation & EC2 Stop/Start (`R4`, `R6`, `#53`)

- **Issue:** `Closes #56` (completes `T1` + `T2` + `T3` on `test/56-t1-t3-core-verification`; also provides live proof for `#53` IP-change resilience)
- **Requirement(s):** `R4` (EBS Persistent Block Storage), `R6` (Docker Multi-Container Solution & Restart Policies), plus `#53` (keeps working after Learner Lab EC2 public IP change with zero code/Compose edits)
- **Status:** **`PASS`** *(both container recreation without `-v` and full EC2 stop/start with ephemeral IPv4 rotation passed with zero manual recovery)*
- **Executed At (UTC):** `2026-12-17T07:22:57Z – 2026-12-17T07:31:42Z`
- **Environment / Commit:** AWS Academy Learner Lab (`us-east-1` / `us-east-1a`), 2-EC2 split stack (`unicircle-app-ec2` `i-06521d3f265c044db` `t3.small` + `unicircle-db-ec2` `i-09e81f11115a89f80` `t3.micro`) | Git SHA `7c18cf5`
- **Evidence Files:**
  - [`docs/07-verification/evidence/m3/56/05-t3-sentinel-and-recreation.txt`](./evidence/m3/56/05-t3-sentinel-and-recreation.txt)
  - [`docs/07-verification/evidence/m3/56/06-t3-ec2-stop-start.txt`](./evidence/m3/56/06-t3-ec2-stop-start.txt)

---

## 1. Individual Test Record (`TEST_RECORD_TEMPLATE.md` §2 Format)

### Test Record: `T3 — Persistence: Sentinel DB Records & S3 Poster Survive Container Recreation and EC2 Stop/Start`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R4` & `R6` (and `#53`): a newly created database record (activity + student registration on EBS `/mnt/db-data`) and a newly uploaded S3 poster file survive (a) full `docker compose down` (without `-v`) + `up -d` container recreation on both hosts, and (b) a full AWS EC2 stop/start cycle with ephemeral public IPv4 rotation and automatic Cloudflare DNS update, with zero code or Compose changes. |
| **Input / Steps** | 1. **Create sentinel data:** Signed in as `organizer1@example.test`, created & published activity `T3 persistence sentinel 2026-12-17T07:22:57Z` (`999ceb58-2398-40aa-9bc2-b56eee32e44c`), uploaded & confirmed a `1874`-byte synthetic PNG poster (`02819436-9e48-4964-9fc6-88d3eb5182c5`, SHA-256 `173af0b4f6d48c1abd007b33b51c5318c95f1674b4379e362ec7e20a696182b3`), and registered `student1@example.test` (`670c5f75-d4e3-4db9-a915-fbae709b5c7f`).<br>2. **Container recreation:** On `unicircle-db-ec2` and `unicircle-app-ec2`, ran `docker compose ... down` (no `-v`) followed by `up -d --wait`, verified new container IDs & `healthy` status, and re-checked activity, registration, and downloaded poster SHA-256 over HTTPS.<br>3. **EC2 stop/start:** Ran `bash infra/ec2/manage_instances.sh stop`, confirmed both instances `stopped`, ran `bash infra/ec2/manage_instances.sh start` (with `UPDATE_DNS=true`), confirmed new public IP via Cloudflare DoH, verified `/mnt/db-data` auto-mount (`findmnt`) and auto-started `healthy` containers on both hosts, verified the existing Let's Encrypt certificate remained valid without re-issue, and re-checked activity, registration, and poster SHA-256 over HTTPS against `<EC2_APP_PUBLIC_IP_AFTER>`. |
| **Expected Output** | - After container recreation (new container IDs), sentinel activity, registration (`status: registered`), and poster download (identical SHA-256) all return `HTTP 200`.<br>- After EC2 stop/start, ephemeral public IP rotates, Cloudflare DNS updates automatically, `/mnt/db-data` auto-mounts via `/etc/fstab`, all 3 containers auto-start (`restart: unless-stopped`) to `healthy`, the persisted Caddy Let's Encrypt certificate validates without re-issue, and all sentinel records + poster SHA-256 match identically. |
| **Actual Result** | `[measured]` All persistence and IP-change resilience checks passed with zero manual recovery:<br>- **Container recreation (`07:23:43Z – 07:24:39Z`):** `unicircle-db-1` recreated (`7bdb6206a664` → `078d9629f1c2`, `healthy`), `unicircle-proxy-1` (`29581b1344aa` → `e668fd6642c9`, `healthy`), `unicircle-api-1` (`62bfd1fc49e9` → `285f0925f20d`, `healthy`). Activity `999ceb58-2398-40aa-9bc2-b56eee32e44c` (`registered_count: 1`), registration `670c5f75-d4e3-4db9-a915-fbae709b5c7f` (`registered`), and poster SHA-256 (`173af0b4f6d48c1abd007b33b51c5318c95f1674b4379e362ec7e20a696182b3`) all matched.<br>- **EC2 stop/start (`07:25:15Z – 07:31:42Z`):** Stop completed in `38s`; start + 2/2 status checks completed in `239s`; Cloudflare DNS-only A record updated & propagated in `66s` (`total start+DNS = 319s`); `IP_CHANGED=YES`; Cloudflare DoH returned `<EC2_APP_PUBLIC_IP_AFTER>`.<br>- **Auto-recovery:** `/mnt/db-data` (`/dev/nvme1n1`, `ext4`) auto-mounted via `/etc/fstab`; all 3 containers (`unicircle-db-1`, `unicircle-api-1`, `unicircle-proxy-1`) auto-started to `healthy`; loopback `127.0.0.1:8080/health/ready` returned `HTTP 200` (`{"status":"ready","database":"ok"}`).<br>- **TLS & data on new IP:** Same Let's Encrypt cert (`issuer=C=US, O=Let's Encrypt, CN=YE2`, `notBefore=Dec 17 05:52:32 2026 GMT`, serial `06151D225A17B5B4A33B19589C256D293A74`) served from the persisted Caddy volume with no re-issue; sentinel activity, registration, and poster SHA-256 matched `100%`. This also satisfies `#53` (keeps working after an IP change with only DNS/state refreshed and zero code or Compose changes). |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17` (`07:22:57Z – 07:31:42Z`) |
| **Evidence Ref** | [`05-t3-sentinel-and-recreation.txt`](./evidence/m3/56/05-t3-sentinel-and-recreation.txt), [`06-t3-ec2-stop-start.txt`](./evidence/m3/56/06-t3-ec2-stop-start.txt) |

---

## 2. `[measured]` Persistence & Lifecycle Timings

| Phase | Measured Value | Evidence Tag | Notes |
| :--- | :--- | :---: | :--- |
| **Sentinel Poster Size / SHA-256** | `1874 B` · `173af0b4f6d48c1abd007b33b51c5318c95f1674b4379e362ec7e20a696182b3` | `[measured]` | Matched baseline, post-recreate, and post-EC2-restart |
| **Container Recreation (DB + App/Proxy)** | `56s` total (`07:23:43Z – 07:24:39Z`) | `[measured]` | New container IDs on both hosts; zero `-v` used |
| **EC2 Stop (`manage_instances.sh stop`)** | `38s` (`07:25:17Z – 07:25:53Z`) | `[measured]` | Both instances reached `stopped`; public IPv4 released |
| **EC2 Start (`2/2` status checks)** | `239s` (`07:26:01Z – 07:30:00Z`) | `[measured]` | Private DB EC2 started first, then Public App EC2 |
| **Cloudflare DNS Sync + Propagation** | `66s` (`07:30:12Z – 07:31:18Z`; total `start` = `319s`) | `[measured]` | Automatic via `UPDATE_DNS=true`; confirmed via DoH |
| **Manual Recovery Actions Required** | `0` | `[measured]` | `/mnt/db-data` auto-mounted; all 3 containers auto-started `healthy` |

---

## 3. Pre-Commit Redaction Checklist

- [x] Old and new ephemeral public IPs replaced with `<EC2_APP_PUBLIC_IP_BEFORE>` / `<EC2_APP_PUBLIC_IP_AFTER>`; private IPs replaced with `<EC2_APP_PRIVATE_IP>` / `<EC2_DB_PRIVATE_IP>`; operator CIDR replaced with `<OPERATOR_IP>/32`
- [x] Real domain replaced with `<APP_DOMAIN>` and Cloudflare zone replaced with `<CF_ZONE_NAME>`
- [x] Zero 12-digit AWS Account IDs, passwords, cookies, CSRF tokens, presigned query strings, or `.pem` contents committed
- [x] Only synthetic users (`organizer1@example.test`, `student1@example.test`) and synthetic sentinel data used
