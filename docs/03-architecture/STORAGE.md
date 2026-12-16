# Persistent Storage Architecture & Mount Runbook (R4 EBS + R5 S3)

- **Owner / Author:** `@Slim-Hady` (Area 3: Identity & Storage)
- **Date:** `2026-12-16`
- **Status:** `Milestone B implemented (Issue #22)`
- **Related Artifacts:**
  - [ADR-002: Storage Split — EBS vs S3](../04-adr/ADR-002-storage-ebs-vs-s3.md)
  - [IAM Permission Matrix (`LabInstanceProfile`)](./IAM_MATRIX.md)
  - [VPC, Compute & Network Isolation](./VPC_NETWORKING.md)
  - [`infra/README.md`](../../infra/README.md) · [`infra/storage/provision_storage.sh`](../../infra/storage/provision_storage.sh) · [`infra/storage/mount_data_volume.sh`](../../infra/storage/mount_data_volume.sh) · [`infra/storage/teardown_storage.sh`](../../infra/storage/teardown_storage.sh)
  - [M2 EBS/S3 Verification Evidence](../07-verification/M2_EBS_S3_STORAGE.md)

> **Zero Secrets:** This document uses placeholders only (`<KEY_PATH>`, `<S3_BUCKET_NAME>`, `<APP_PUBLIC_IP>`, `<DB_PRIVATE_IP>`). Never paste real IP addresses, AWS Account IDs, credentials, or bucket names that contain an Account ID into Git.

---

## 1. Plain-English glossary (what every term means here)

| Term | Simple meaning |
| :--- | :--- |
| **EBS** (Elastic Block Store) | A virtual hard disk attached to one EC2 server; it works like a disk plugged into that server. |
| **EBS snapshot** | A saved point-in-time backup copy of an EBS disk (used later for R4/T5 restore drills). |
| **Availability Zone (AZ)** | One isolated datacenter zone inside a region; an EBS disk can attach only to an EC2 server in the **same AZ**. |
| **`gp3`** | A modern general-purpose SSD volume type (cheaper and faster than older `gp2`). |
| **UUID** | The unique identifier of a filesystem; Linux uses it so the disk is found even if device names change after reboot. |
| **`/etc/fstab`** | A Linux configuration file listing filesystems to mount automatically at boot. |
| **`nofail`** | An fstab option meaning "if this disk is missing, do not stop the server from booting". |
| **S3 bucket** | A cloud folder for storing files/objects (posters, rulebooks, CVs, CSV exports). |
| **Versioning** | Keeps every old version of an object, so overwriting a file does not destroy the previous one. |
| **SSE-S3 (AES256)** | Server-side encryption at rest managed by S3 itself (no KMS cost). |
| **Block Public Access (BPA)** | A safety lock that refuses any public ACL or public bucket policy for the bucket. |
| **`LabInstanceProfile` / `LabRole`** | The pre-provided EC2 IAM role that gives the server temporary AWS credentials. |
| **IMDSv2** | Instance Metadata Service v2 — a secure local web service on the EC2 server that hands out temporary role credentials (no static keys). |

---

## 2. Storage split (what goes where and why)

ADR-002 chose a **split storage** design:

```text
                   ┌──────────────────────────────────────────┐
                   │        unicircle-app-ec2 (public)        │
                   │  App API  ── S3 API over HTTPS ──┐       │
                   └──────────────────────────────────┼───────┘
                                                      ▼
                                      ┌──────────────────────────────┐
                                      │ Private versioned S3 bucket  │
                                      │ posters, rulebooks, CVs, CSV │
                                      └──────────────────────────────┘
                   ┌──────────────────────────────────────────┐
                   │        unicircle-db-ec2 (private)        │
                   │  PostgreSQL container ── /mnt/db-data    │
                   │                           │              │
                   └───────────────────────────┼──────────────┘
                                               ▼
                               ┌──────────────────────────────┐
                               │ 10 GiB gp3 EBS data volume   │
                               │ mounted at /mnt/db-data      │
                               └──────────────────────────────┘
```

| Storage | Holds | Why this storage |
| :--- | :--- | :--- |
| **Dedicated EBS volume at `/mnt/db-data`** | Live relational database files | Fast, attached to one server, survives container recreate and EC2 stop/start, supports snapshot/restore (R4/T3/T5). |
| **Private versioned S3 bucket** | Binary objects (posters, rulebooks, synthetic CVs, CSV exports) | Cheap, keeps history with Versioning, encrypted with SSE-S3, accessed through `LabInstanceProfile` with presigned URLs later (R5/T4). |

The dedicated EBS volume attaches to the **DB-bearing host**: `unicircle-db-ec2` in `2-ec2` mode, or `unicircle-app-ec2` in `single-ec2` fallback mode.

---

## 3. Provisioning automation

### 3.1 Configuration keys (`infra/config.env`)

Add these keys to your untracked `infra/config.env` if you want overrides (safe defaults are shown in `infra/config.env.example`):

```bash
EBS_DATA_SIZE_GB="10"
EBS_DATA_TYPE="gp3"
EBS_DATA_DEVICE="/dev/sdf"    # Nitro guest maps this to /dev/nvme1n1
S3_BUCKET_NAME=""              # blank = derive unicircle-cse363-<account-id>-<region>
APP_DOMAIN="<APP_DOMAIN>"      # bare HTTPS DNS hostname (no scheme, no *, no bare IPv4)
```

### 3.2 Provision the EBS volume and S3 bucket

Run from the repo root on your workstation (with Learner Lab credentials loaded in `~/.aws/credentials`):

```bash
./infra/storage/provision_storage.sh
```

What the script does (all idempotent — safe to re-run):

1. Resolves the target host (`unicircle-db-ec2` in `2-ec2` mode, else `unicircle-app-ec2`) and reads its **Availability Zone** dynamically.
2. Creates (or reuses) a **10 GiB encrypted `gp3` EBS volume** named `unicircle-db-data` in that same AZ, then attaches it as `/dev/sdf` and waits for `in-use`.
3. Creates (or reuses) the **private S3 bucket** and applies:
   - Block Public Access: `BlockPublicAcls`, `IgnorePublicAcls`, `BlockPublicPolicy`, `RestrictPublicBuckets` all **`true`**
   - Versioning: **`Enabled`**
   - Default encryption: **SSE-S3 `AES256`** (with Bucket Key enabled)
   - Object ownership: `BucketOwnerEnforced` (ACLs disabled)
   - Tags: `Project=CSE363`, `ManagedBy=cli`, `Role=storage`
   - CORS: allows only `https://${APP_DOMAIN}` for `GET` and `POST` with explicit presigned-POST headers and exposed `ETag` / `x-amz-version-id` (never `*`)
4. Saves IDs into the gitignored `infra/state.env`:
   `EBS_DATA_VOLUME_ID`, `EBS_DATA_AZ`, `EBS_DATA_HOST_ID`, `EBS_DATA_HOST_NAME`, `S3_BUCKET_NAME`, `S3_BUCKET_REGION`, `S3_BUCKET_ARN`, `S3_CORS_ALLOWED_ORIGIN`.

To refresh **only** the S3 CORS rule later (for example, after a 4-hour Learner Lab restart if `APP_DOMAIN` changed) without touching EC2 or EBS:

```bash
./infra/storage/provision_storage.sh --cors-only
```

> **Security note:** The default bucket name includes your AWS Account ID. It is derived at runtime and only stored in gitignored `infra/state.env` and redacted evidence — never commit it to Git.

---

## 4. Mount the EBS volume on the DB-bearing host (runbook)

The DB host is in the private subnet (no public IP). Reach it through the public App server using the two-hop bastion from `VPC_NETWORKING.md` §3.3:

```bash
source infra/state.env
KEY_PATH="<PATH_TO_YOUR_LAB_KEY.pem>"

# 1) Copy the mount helper to the private DB host through the App bastion
scp -i "$KEY_PATH" -o ProxyJump="ec2-user@$APP_PUBLIC_IP" \
    infra/storage/mount_data_volume.sh "ec2-user@$DB_PRIVATE_IP:~/"

# 2) Run it on the DB host (resolves volume ID -> /dev/nvme1n1, formats ext4 if empty, writes fstab, mounts)
ssh -i "$KEY_PATH" -o ProxyJump="ec2-user@$APP_PUBLIC_IP" \
    "ec2-user@$DB_PRIVATE_IP" "bash ~/mount_data_volume.sh $EBS_DATA_VOLUME_ID"
```

What `mount_data_volume.sh` does (idempotent; runs as `ec2-user`, uses `sudo`):

1. Finds the disk using the stable by-id path `/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_<volume-id-without-dash>` (Nitro instances show `/dev/nvme1n1`, not `/dev/xvdf`).
2. Checks for an existing filesystem: if empty, runs `mkfs.ext4 -L unicircle-dbdata`; if it already has `ext4`, skips formatting; if it has another filesystem, stops safely.
3. Reads the filesystem **UUID** and writes this line to `/etc/fstab` (only if no entry for this UUID exists):
   ```text
   UUID=<filesystem-uuid> /mnt/db-data ext4 defaults,nofail,x-systemd.device-timeout=10 0 2
   ```
4. Runs `systemctl daemon-reload` and mounts `/mnt/db-data`.
5. Verifies with `findmnt --fstab --mountpoint /mnt/db-data` and `findmnt /mnt/db-data`, then prints `lsblk -f` and `df -hT`.

Why these choices:

- **Use UUID in fstab, never `/dev/nvmeXn1`:** device numbers can change after reboot or attach order changes; the UUID always identifies the right filesystem.
- **`nofail`:** a missing data disk must not stop the server from booting.
- **Do not pre-create `/mnt/db-data/postgres`:** `infra/scripts/ec2-bootstrap.sh` already creates it with mode `0700` for the PostgreSQL container; pre-creating it as another user causes permission errors on database first start.

Verify it worked (on the DB host):

```bash
findmnt /mnt/db-data
df -hT /mnt/db-data
lsblk -f /dev/nvme1n1
grep '/mnt/db-data' /etc/fstab
```

Verify persistence across a reboot (this proves R4/T3 groundwork):

```bash
# On the DB host:
echo "probe $(date -u +%Y-%m-%dT%H:%M:%SZ)" | sudo tee /mnt/db-data/lab-probe.txt

# On your workstation:
aws ec2 reboot-instances --region "$AWS_REGION" --instance-ids "$DB_INSTANCE_ID"

# After ~15-60 seconds, SSH back in:
findmnt /mnt/db-data && sudo cat /mnt/db-data/lab-probe.txt
```

The mount must come back automatically and the probe file must still exist.

The same automatic mount is also verified across a full Learner Lab **stop → start** cycle (when the App public IPv4 changes): run `./infra/ec2/manage_instances.sh stop` and later `./infra/ec2/manage_instances.sh start`, then check `findmnt /mnt/db-data` on the DB host. See `EBS-4` in [`M2_EBS_S3_STORAGE.md`](../07-verification/M2_EBS_S3_STORAGE.md).

---

## 5. S3 bucket configuration & access model

| Setting | Value | Why |
| :--- | :--- | :--- |
| Block Public Access | All 4 flags `true` | Blocks public access at account/bucket level; a public ACL attempt is denied. |
| Versioning | `Enabled` | Overwriting a file creates a new version; old versions remain for recovery/history. |
| Default encryption | SSE-S3 `AES256` | Encrypts every object at rest with no KMS cost. |
| Object ownership | `BucketOwnerEnforced` | Disables ACLs entirely; bucket owner owns all objects. |
| CORS (`CORSRules`) | Origin `https://${APP_DOMAIN}` only; methods `GET`, `POST`; explicit presigned-POST headers; exposes `ETag`, `x-amz-version-id`; `MaxAgeSeconds: 3600` | Required for direct browser presigned POST uploads and presigned GET downloads from the React UI (SRS §4.2, Issue #90). Never uses `*`. |
| Tags | `Project=CSE363`, `ManagedBy=cli`, `Role=storage` | Clean discovery and teardown. |

### 5.1 Browser CORS rule & 4-hour lab refresh (SRS §4.2, Issue #90)

The React UI uploads posters, versioned rulebooks, and synthetic CVs directly from the browser to S3 via short-lived **presigned POST** policies and downloads attachments via **presigned GET** URLs. Without an S3 CORS rule, browsers block those cross-origin requests.

Both provisioning paths (`infra/storage/provision_storage.sh` via `aws s3api put-bucket-cors` and `infra/terraform/modules/storage/main.tf` via `aws_s3_bucket_cors_configuration`) apply the same tight rule:

- **`AllowedOrigins`:** `["https://${APP_DOMAIN}"]` — strictly HTTPS and strictly the application's DNS hostname (empty values, `*`, `http://`, and bare IPv4 addresses are rejected).
- **`AllowedMethods`:** `["GET", "POST"]`
- **`AllowedHeaders`:** `["Content-Type", "Content-Length", "Content-MD5", "x-amz-date", "x-amz-security-token", "x-amz-content-sha256"]`
- **`ExposeHeaders`:** `["ETag", "x-amz-version-id"]`
- **`MaxAgeSeconds`:** `3600`

Verify the live CORS rule (redacting the bucket name if it contains an Account ID):

```bash
aws s3api get-bucket-cors --bucket "$S3_BUCKET_NAME" --region "$AWS_REGION"
```

**4-hour Learner Lab IP-refresh runbook:** If `APP_DOMAIN` points to a stable DNS name whose A-record is updated to the new `APP_PUBLIC_IP`, the CORS rule does not need to change. If `APP_DOMAIN` itself changes after a lab restart, update `APP_DOMAIN` in `infra/config.env` and run `./infra/storage/provision_storage.sh --cors-only` (or update `app_domain` in `infra/terraform/terraform.tfvars` and run `terraform apply`) before testing browser uploads.

**How the App reaches S3 without keys:** The App EC2 has `LabInstanceProfile` attached. Inside the instance/container, the AWS SDK gets temporary credentials from **IMDSv2** (`http://169.254.169.254`). No `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` / `AWS_SESSION_TOKEN` exists in code, `.env`, Compose, or the host filesystem.

Quick sanity check from the App EC2:

```bash
aws sts get-caller-identity --query Arn --output text
aws s3 cp /tmp/test.txt "s3://$S3_BUCKET_NAME/health/probe.txt"
aws s3 cp "s3://$S3_BUCKET_NAME/health/probe.txt" -
aws s3api list-object-versions --bucket "$S3_BUCKET_NAME" --prefix health/probe.txt
```

The `sts` ARN should be the `LabRole` assumed-role for the App instance, and two version IDs should appear after overwriting the object.

---

## 6. Compatibility with bootstrap and teardown

- **`infra/scripts/ec2-bootstrap.sh`** already checks `findmnt --fstab --mountpoint /mnt/db-data` on DB/single hosts and refuses to continue if the fstab entry is missing. Our fstab entry satisfies that check; the script also creates `/mnt/db-data/postgres` (`0700`) and configures Docker to wait for the mount (`RequiresMountsFor=/mnt/db-data`). `infra/compose.ebs.yaml` bind-mounts `/mnt/db-data/postgres` to the database container. **No change was needed to `ec2-bootstrap.sh`.**
- **`infra/teardown.sh`** now calls `infra/storage/teardown_storage.sh` after EC2 termination. That helper:
  - deletes **all object versions** and **all delete markers** from the project bucket (required before `delete-bucket` can succeed on a versioned bucket), then deletes the bucket;
  - detaches (if attached) and deletes the dedicated EBS data volume.
  - The post-cleanup audit now also reports remaining project S3 buckets (`unicircle-cse363-*`).
- `teardown_storage.sh` supports explicit `S3_BUCKET_NAME` / `EBS_DATA_VOLUME_ID` environment overrides, so it was tested safely against a disposable versioned bucket and a 1 GiB disposable volume without touching live resources.

---

## 7. Cost & safety notes

- One 10 GiB `gp3` volume costs a few cents per day while running; an S3 bucket with a few synthetic test objects costs near $0. No NAT Gateway, EIP, or KMS key is created.
- **Stop instances** with `./infra/ec2/manage_instances.sh stop` after each lab session to conserve Learner Lab credits. Running `./infra/teardown.sh --yes` deletes storage too — do it only after final grading evidence is captured.
- A versioned bucket cannot be deleted while versions/markers remain; always use `teardown_storage.sh` (or `teardown.sh`) rather than a bare `aws s3api delete-bucket`.

---

## 8. Evidence

All live `[measured]` results (volume ID, AZ, UUID, reboot persistence, S3 config, role credential provenance, put/get versions, IAM deny test, isolated teardown drill) are recorded in [`docs/07-verification/M2_EBS_S3_STORAGE.md`](../07-verification/M2_EBS_S3_STORAGE.md).
