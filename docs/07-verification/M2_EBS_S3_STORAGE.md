# Milestone B Verification Record — EBS Persistent Volume & Private Versioned S3 (Issue #22)

- **Owner / Executor:** `@Slim-Hady` (Area 3: Identity & Storage)
- **Date:** `2026-12-16`
- **Linked Specs:** [STORAGE.md](../03-architecture/STORAGE.md) · [ADR-002](../04-adr/ADR-002-storage-ebs-vs-s3.md) · [IAM_MATRIX.md](../03-architecture/IAM_MATRIX.md) · [VPC_NETWORKING.md](../03-architecture/VPC_NETWORKING.md)
- **Automation Scripts:** `infra/storage/provision_storage.sh`, `infra/storage/mount_data_volume.sh`, `infra/storage/teardown_storage.sh`, `infra/teardown.sh`
- **CSE363 Scope:** `R4` (EBS persistent volume), `R5` (private versioned S3), `R3` (LabRole credential proof + deny tests), `R7` (CLI automation across EC2 + S3), `R8`/`T7` (teardown) · Tests: `T3`/`T4` storage groundwork, `T7` teardown drill
- **Overall Status:** **`Passed`** *(all storage checks executed in live AWS Academy Learner Lab `us-east-1` on `2026-12-16`; all outputs redacted)*

> **Cost Hygiene:** Both EC2 instances were stopped at `2026-12-16T15:34:24Z` with `./infra/ec2/manage_instances.sh stop` after the stop/start verification below (ephemeral public IPv4 released). Start them again with `./infra/ec2/manage_instances.sh start` when needed; use `./infra/teardown.sh --yes` only after final grading evidence is captured.

---

## 1. Provisioning Summary & `[measured]` Metrics

> Prerequisite note: read-only checks on `2026-12-16` showed no `Project=CSE363` VPC, EC2, EBS volume, or S3 bucket existed in this Learner Lab account, so Issue #21 scripts (`provision_vpc.sh`, `provision_ec2.sh`) were run first to create the required network and hosts.

| Metric / Parameter | Recorded Value | Evidence Tag | Notes |
| :--- | :--- | :---: | :--- |
| **Execution Date (UTC)** | `2026-12-16` (`14:29`–`15:34 UTC`) | `[measured]` | Live AWS Academy Learner Lab session (stop/start test added at `15:28`–`15:34 UTC`) |
| **AWS Region / AZ** | `us-east-1` / `us-east-1a` | `[measured]` | All storage in the same AZ as the DB host |
| **Deploy Mode** | `2-ec2` | `[measured]` | App EC2 public subnet + DB EC2 private subnet |
| **Resolved AL2023 AMI** | `ami-0b371e9137cb26847` | `[measured]` | Resolved dynamically via SSM Parameter Store |
| **App EC2** | `i-0545ee38672d8ec2b` (`t3.small`) | `[measured]` | `APP_PUBLIC_IP = <EC2_APP_PUBLIC_IP>` (redacted) |
| **DB EC2** | `i-0b62de2dd7f75f11c` (`t3.micro`, private only) | `[measured]` | `PublicIpAddress: null`; DB-bearing host for EBS |
| **EBS Data Volume** | `vol-001bc425f7906cfa3` · `10 GiB` · `gp3` · `Encrypted: true` | `[measured]` | State `in-use`, `us-east-1a`, tag `Name=unicircle-db-data` |
| **EBS Attachment** | Instance `i-0b62de2dd7f75f11c`, device `/dev/sdf`, state `attached` | `[measured]` | Guest device: `/dev/nvme1n1` via by-id link |
| **Filesystem** | `ext4` · label `unicircle-dbdata` · UUID `4b30cc63-97b0-492a-b2db-029f70a096e6` | `[measured]` | Formatted only because disk was empty |
| **Mount** | `/mnt/db-data` · `/dev/nvme1n1` · `ext4` · `9.8G` size, `9.3G` free | `[measured]` | `df -hT` and `findmnt` verified |
| **`/etc/fstab` entry** | `UUID=4b30cc63-97b0-492a-b2db-029f70a096e6 /mnt/db-data ext4 defaults,nofail,x-systemd.device-timeout=10 0 2` | `[measured]` | Verified with `findmnt --fstab --mountpoint /mnt/db-data` |
| **Reboot persistence** | Probe file `unicircle-ebs-persistence-probe 2026-12-16T14:47:31Z` survived a full DB EC2 reboot | `[measured]` | SSH returned ~15s after `aws ec2 reboot-instances`; mount restored automatically |
| **Stop/start persistence** | After `manage_instances.sh start` (`236s` start), `/mnt/db-data` was mounted automatically again (`/dev/nvme1n1`, `ext4`, UUID `4b30cc63-97b0-492a-b2db-029f70a096e6`) | `[measured]` | DB host uptime `up 3 minutes` at `2026-12-16T15:33:14Z`; ephemeral public IPv4 changed as expected; instances stopped again at `15:34:24Z` |
| **S3 Bucket** | `unicircle-cse363-<REDACTED_ACCOUNT_ID>-us-east-1` *(name redacted)* | `[measured]` | Region `us-east-1`, created by script |
| **Block Public Access** | All 4 settings `true` | `[measured]` | Public ACL attempt denied (`AccessDenied`, `BlockPublicAcls`) |
| **S3 Versioning** | `Status: Enabled` | `[measured]` | Two versions observed after overwrite |
| **S3 Default Encryption** | `AES256` (SSE-S3), `BucketKeyEnabled: true` | `[measured]` | `head-object` returned `ServerSideEncryption: AES256` |
| **S3 Ownership / Tags** | `BucketOwnerEnforced`; `Project=CSE363`, `ManagedBy=cli`, `Role=storage` | `[measured]` | ACLs disabled |
| **App EC2 Role Credential Source** | IMDSv2 role `LabRole`; ARN `arn:aws:sts::<REDACTED_ACCOUNT_ID>:assumed-role/LabRole/i-0545ee38672d8ec2b` | `[measured]` | No `AWS_*` static env vars; no `~/.aws/credentials` on host |
| **S3 Put/Get Proof** | Two versions of `health/probe.txt` (50 bytes each); `GetObject` returned v2 text | `[measured]` | Version IDs recorded in §2.4 |
| **IAM Deny Proof** | `aws iam create-user --user-name unicircle-should-fail` → `AccessDenied` | `[measured]` | Expected Learner Lab restriction |
| **Teardown Drill** | Disposable versioned bucket (2 versions + 1 delete marker) and 1 GiB volume deleted cleanly | `[measured]` | Real bucket/volume untouched; verified still present |

---

## 2. Redacted AWS CLI & Host Snapshots

### 2.1 EBS Volume Configuration (`describe-volumes`)

```json
[
    {
        "VolumeId": "vol-001bc425f7906cfa3",
        "Size": 10,
        "VolumeType": "gp3",
        "Encrypted": true,
        "State": "in-use",
        "AvailabilityZone": "us-east-1a",
        "Attachments": [
            {
                "InstanceId": "i-0b62de2dd7f75f11c",
                "Device": "/dev/sdf",
                "State": "attached"
            }
        ],
        "Tags": [
            { "Key": "Name", "Value": "unicircle-db-data" },
            { "Key": "Role", "Value": "storage" },
            { "Key": "Project", "Value": "CSE363" },
            { "Key": "ManagedBy", "Value": "cli" }
        ]
    }
]
```

### 2.2 Mount, fstab, Reboot & Stop/Start Persistence (on `unicircle-db-ec2`)

```text
$ findmnt --fstab --mountpoint /mnt/db-data
TARGET       SOURCE                                    FSTYPE OPTIONS
/mnt/db-data UUID=4b30cc63-97b0-492a-b2db-029f70a096e6 ext4   defaults,nofail,x-systemd.device-timeout=10

$ sudo blkid /dev/nvme1n1
/dev/nvme1n1: LABEL="unicircle-dbdata" UUID="4b30cc63-97b0-492a-b2db-029f70a096e6" BLOCK_SIZE="4096" TYPE="ext4"

$ grep '/mnt/db-data' /etc/fstab
UUID=4b30cc63-97b0-492a-b2db-029f70a096e6 /mnt/db-data ext4 defaults,nofail,x-systemd.device-timeout=10 0 2

# After aws ec2 reboot-instances:
$ findmnt -o SOURCE,TARGET,FSTYPE,OPTIONS /mnt/db-data
SOURCE       TARGET       FSTYPE OPTIONS
/dev/nvme1n1 /mnt/db-data ext4   rw,relatime,seclabel

$ sudo cat /mnt/db-data/lab-probe.txt
unicircle-ebs-persistence-probe 2026-12-16T14:47:31Z

# After stop -> start (manage_instances.sh start; SSH reached DB host at 2026-12-16T15:33:14Z):
$ uptime -p
up 3 minutes
$ findmnt -o SOURCE,TARGET,FSTYPE,OPTIONS /mnt/db-data
SOURCE       TARGET       FSTYPE OPTIONS
/dev/nvme1n1 /mnt/db-data ext4   rw,relatime,seclabel
$ df -hT /mnt/db-data
Filesystem     Type  Size  Used Avail Use% Mounted on
/dev/nvme1n1   ext4  9.8G   24K  9.3G   1% /mnt/db-data
$ lsblk -f /dev/nvme1n1
NAME    FSTYPE FSVER LABEL            UUID                                 FSAVAIL FSUSE% MOUNTPOINTS
nvme1n1 ext4   1.0   unicircle-dbdata 4b30cc63-97b0-492a-b2db-029f70a096e6    9.2G     0% /mnt/db-data
$ grep -F '/mnt/db-data' /etc/fstab
UUID=4b30cc63-97b0-492a-b2db-029f70a096e6 /mnt/db-data ext4 defaults,nofail,x-systemd.device-timeout=10 0 2
$ findmnt --fstab --mountpoint /mnt/db-data
TARGET       SOURCE                                    FSTYPE OPTIONS
/mnt/db-data UUID=4b30cc63-97b0-492a-b2db-029f70a096e6 ext4   defaults,nofail,x-systemd.device-timeout=10
```

### 2.3 S3 Bucket Settings (`get-*` API output)

```json
{
  "PublicAccessBlockConfiguration": {
    "BlockPublicAcls": true,
    "IgnorePublicAcls": true,
    "BlockPublicPolicy": true,
    "RestrictPublicBuckets": true
  }
}
```

```json
{ "Status": "Enabled" }
```

```json
{
  "ServerSideEncryptionConfiguration": {
    "Rules": [
      {
        "ApplyServerSideEncryptionByDefault": { "SSEAlgorithm": "AES256" },
        "BucketKeyEnabled": true
      }
    ]
  }
}
```

```json
{ "OwnershipControls": { "Rules": [ { "ObjectOwnership": "BucketOwnerEnforced" } ] } }
```

```json
{
  "TagSet": [
    { "Key": "Role", "Value": "storage" },
    { "Key": "Project", "Value": "CSE363" },
    { "Key": "ManagedBy", "Value": "cli" }
  ]
}
```

### 2.4 S3 Read/Write Through `LabInstanceProfile` (on `unicircle-app-ec2`)

```text
$ aws --version
aws-cli/2.38.0 Python/3.9.25 Linux/6.18.65-133.195.amzn2023.x86_64 source/x86_64.amzn.2023

# IMDSv2 role (temporary credentials from instance metadata — no keys on disk)
IMDSv2 role: LabRole

$ aws sts get-caller-identity --query Arn --output text
arn:aws:sts::<REDACTED_ACCOUNT_ID>:assumed-role/LabRole/i-0545ee38672d8ec2b

# Zero static keys
OK: no AWS_* static credential env vars
OK: no ~/.aws/credentials on host

# Put two versions (versioning proof)
upload: /tmp/probe-v1.txt to s3://<REDACTED_S3_BUCKET>/health/probe.txt
upload: /tmp/probe-v2.txt to s3://<REDACTED_S3_BUCKET>/health/probe.txt

$ aws s3api head-object --bucket <REDACTED_S3_BUCKET> --key health/probe.txt
{
    "ContentLength": 50,
    "ServerSideEncryption": "AES256",
    "VersionId": "fVsHo1hbrfBTaltXpEKfVg9loHperI3B"
}

$ aws s3 cp s3://<REDACTED_S3_BUCKET>/health/probe.txt -
unicircle synthetic probe v2 2026-12-16T14:48:12Z

$ aws s3api list-object-versions --bucket <REDACTED_S3_BUCKET> --prefix health/probe.txt
[
    { "VersionId": "fVsHo1hbrfBTaltXpEKfVg9loHperI3B", "IsLatest": true,  "Size": 50 },
    { "VersionId": "Inmzfefab9CR.UTS7XnfD1wCCnwafxsB", "IsLatest": false, "Size": 50 }
]
```

### 2.5 Deny Controls

```text
# On App EC2 (LabRole)
$ aws iam create-user --user-name unicircle-should-fail
aws: [ERROR]: An error occurred (AccessDenied) when calling the CreateUser operation:
User: arn:aws:sts::<REDACTED_ACCOUNT_ID>:assumed-role/LabRole/i-0545ee38672d8ec2b
is not authorized to perform: iam:CreateUser on resource:
arn:aws:iam::<REDACTED_ACCOUNT_ID>:user/unicircle-should-fail because no identity-based policy allows the iam:CreateUser action.

# From workstation (public bucket attempt)
$ aws s3api put-bucket-acl --bucket <REDACTED_S3_BUCKET> --acl public-read
aws: [ERROR]: An error occurred (AccessDenied) when calling the PutBucketAcl operation:
... because public ACLs are prevented by the BlockPublicAcls setting in S3 Block Public Access.
```

### 2.6 Isolated Teardown Drill (`infra/storage/teardown_storage.sh`)

```text
# Disposable versioned bucket: 2 versions + 1 delete marker
objects before teardown: { "Versions": 2, "DeleteMarkers": 1 }
# Disposable volume: vol-0906771eff71ab87b (1 GiB gp3, available)

$ S3_BUCKET_NAME=unicircle-cse363-teardown-test-<ts> \
  EBS_DATA_VOLUME_ID=vol-0906771eff71ab87b \
  bash infra/storage/teardown_storage.sh
[14:51:03Z] Deleting all object versions in s3://unicircle-cse363-teardown-test-<ts>...
[14:51:06Z] Deleting all delete markers in s3://unicircle-cse363-teardown-test-<ts>...
[14:51:09Z] Deleting empty S3 bucket unicircle-cse363-teardown-test-<ts>...
[14:51:10Z] Deleted S3 bucket unicircle-cse363-teardown-test-<ts>.
[14:51:13Z] Waiting for EBS volume vol-0906771eff71ab87b to become available...
[14:51:14Z] Deleting EBS volume vol-0906771eff71ab87b...
[14:51:15Z] Deleted EBS volume vol-0906771eff71ab87b.
[14:51:15Z] Storage teardown complete.

OK: test bucket deleted
OK: test volume deleted
# Real volume still in-use and real bucket still present with its 2 versions (verified after drill)
```

---

## 3. Individual Test Records

### Test Record: `EBS-1 — Create and Attach 10 GiB gp3 Data Volume`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify R4: a dedicated encrypted 10 GiB `gp3` EBS volume exists in the DB host's AZ and is attached to the DB host. |
| **Input / Steps** | `./infra/storage/provision_storage.sh`; then `aws ec2 describe-volumes --volume-ids vol-001bc425f7906cfa3`. |
| **Expected Output** | Volume size `10`, type `gp3`, encrypted `true`, AZ `us-east-1a`, state `in-use`, attached to `i-0b62de2dd7f75f11c` at `/dev/sdf`, tagged `Project=CSE363`/`ManagedBy=cli`. |
| **Actual Result** | All fields matched; see §2.1. Re-running the script reused the existing volume without duplicating it. |
| **Pass / Fail** | `Pass` |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_EBS_S3_STORAGE.md` §2.1 |

### Test Record: `EBS-2 — Format ext4, Mount /mnt/db-data, Persist in /etc/fstab`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify R4: volume is formatted `ext4`, mounted at `/mnt/db-data`, and has a UUID-based `/etc/fstab` entry compatible with `ec2-bootstrap.sh`. |
| **Input / Steps** | Copied `infra/storage/mount_data_volume.sh` to the DB host through the App bastion; ran `bash ~/mount_data_volume.sh vol-001bc425f7906cfa3`; ran `findmnt`, `df -hT`, `blkid`, and `findmnt --fstab`. |
| **Expected Output** | ext4 filesystem with UUID `4b30cc63-97b0-492a-b2db-029f70a096e6`; mounted on `/mnt/db-data`; fstab line includes UUID and `nofail`; `findmnt --fstab --mountpoint /mnt/db-data` succeeds. |
| **Actual Result** | Verified; see §2.2. `findmnt --fstab` returned the UUID entry required by `infra/scripts/ec2-bootstrap.sh`. |
| **Pass / Fail** | `Pass` |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_EBS_S3_STORAGE.md` §2.2 |

### Test Record: `EBS-3 — Mount Survives Reboot`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify R4: data on the EBS volume and the automatic mount survive an EC2 reboot. |
| **Input / Steps** | Wrote probe file to `/mnt/db-data/lab-probe.txt`, ran `aws ec2 reboot-instances --instance-ids i-0b62de2dd7f75f11c`, waited for SSH (~15s), then checked `findmnt` and `cat /mnt/db-data/lab-probe.txt`. |
| **Expected Output** | `/mnt/db-data` is mounted automatically and the probe file still exists with the same content. |
| **Actual Result** | Mount returned automatically via fstab; probe line `unicircle-ebs-persistence-probe 2026-12-16T14:47:31Z` was still present. |
| **Pass / Fail** | `Pass` |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_EBS_S3_STORAGE.md` §2.2 |

### Test Record: `EBS-4 — Mount Survives EC2 Stop → Start`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify R4: the EBS data mount returns automatically after a Learner Lab stop/start cycle when the ephemeral public IPv4 changes. |
| **Input / Steps** | With both instances in `stopped` state, ran `./infra/ec2/manage_instances.sh start` (236s session start). Connected through the refreshed App public IP to the DB host via bastion at `2026-12-16T15:33:14Z`; checked `uptime -p`, `findmnt /mnt/db-data`, `df -hT`, `lsblk -f /dev/nvme1n1`, `/etc/fstab`, and `findmnt --fstab --mountpoint /mnt/db-data`; then ran `./infra/ec2/manage_instances.sh stop` (`15:34:24Z`). |
| **Expected Output** | DB host has fresh uptime; `/mnt/db-data` is mounted automatically from `/dev/nvme1n1` with UUID `4b30cc63-97b0-492a-b2db-029f70a096e6`; fstab entry and `findmnt --fstab` check pass; volume stays attached. |
| **Actual Result** | All matched; DB uptime `up 3 minutes`; mount, df, lsblk, fstab, and `findmnt --fstab` were correct; `describe-volumes` showed state `in-use`, attachment `attached` to `i-0b62de2dd7f75f11c` in `us-east-1a`; instances stopped again cleanly. |
| **Pass / Fail** | `Pass` |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_EBS_S3_STORAGE.md` §2.2 |

### Test Record: `S3-1 — Private Versioned SSE-Enabled Bucket Configuration`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify R5: private bucket with Block Public Access ON, Versioning ON, and default SSE enabled. |
| **Input / Steps** | `./infra/storage/provision_storage.sh`; then `get-public-access-block`, `get-bucket-versioning`, `get-bucket-encryption`, `get-bucket-ownership-controls`, `get-bucket-tagging`. |
| **Expected Output** | All 4 BPA flags `true`; Versioning `Enabled`; encryption `AES256`; ownership `BucketOwnerEnforced`; tags `Project=CSE363`, `ManagedBy=cli`. |
| **Actual Result** | All settings matched; see §2.3. |
| **Pass / Fail** | `Pass` |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_EBS_S3_STORAGE.md` §2.3 |

### Test Record: `S3-2 — Zero Static Keys; Credentials from LabInstanceProfile via IMDSv2`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify R3/R5: App EC2 accesses S3 using its attached `LabInstanceProfile` role and not static keys. |
| **Input / Steps** | On `unicircle-app-ec2`: queried IMDSv2 metadata role name, ran `aws sts get-caller-identity`, checked `env` for AWS keys and checked `~/.aws/credentials` absence. |
| **Expected Output** | IMDSv2 role is `LabRole`; STS ARN is assumed-role `LabRole/i-0545ee38672d8ec2b`; no static AWS env vars; no credentials file. |
| **Actual Result** | Verified; see §2.4. |
| **Pass / Fail** | `Pass` |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_EBS_S3_STORAGE.md` §2.4 |

### Test Record: `S3-3 — PutObject, GetObject, Encryption Header & Two Versions`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify R5: instance role can write/read objects and versioning stores old versions. |
| **Input / Steps** | On App EC2: `aws s3 cp` v1 and v2 to `s3://<bucket>/health/probe.txt`; `head-object`; `aws s3 cp s3://... -`; `list-object-versions`. |
| **Expected Output** | Uploads succeed; `head-object` shows `ServerSideEncryption: AES256`; read-back returns v2 text; list shows 2 versions (one latest). |
| **Actual Result** | All matched; see §2.4. |
| **Pass / Fail** | `Pass` |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_EBS_S3_STORAGE.md` §2.4 |

### Test Record: `S3-4 — Deny Controls: Public ACL and IAM CreateUser Denied`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify R3/R5: public access stays blocked and IAM user creation is denied in Learner Lab. |
| **Input / Steps** | On App EC2: `aws iam create-user --user-name unicircle-should-fail`; from workstation: `aws s3api put-bucket-acl --bucket <bucket> --acl public-read`. |
| **Expected Output** | Both commands fail with `AccessDenied`; ACL denial cites `BlockPublicAcls`. |
| **Actual Result** | Both returned `AccessDenied` as expected; see §2.5. |
| **Pass / Fail** | `Pass` |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_EBS_S3_STORAGE.md` §2.5 |

### Test Record: `S3-5 / T7-STORAGE — Versioned Bucket & EBS Volume Teardown Drill`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `infra/storage/teardown_storage.sh` (used by `infra/teardown.sh`) removes all bucket versions + delete markers + bucket and deletes the EBS data volume. |
| **Input / Steps** | Created disposable bucket with 2 versions + 1 delete marker and disposable 1 GiB volume; ran teardown helper with explicit overrides; verified disposal and that real resources were untouched. |
| **Expected Output** | Disposable bucket and volume deleted; real bucket still exists with 2 versions; real volume still `in-use`. |
| **Actual Result** | Both disposable resources deleted; real resources intact; see §2.6. |
| **Pass / Fail** | `Pass` |
| **Date** | `2026-12-16` |
| **Evidence Ref** | `docs/07-verification/M2_EBS_S3_STORAGE.md` §2.6 |

---

## 4. Pre-Commit Redaction Checklist

- [x] All 12-digit AWS Account IDs replaced with `<REDACTED_ACCOUNT_ID>` (including inside bucket ARN/name outputs).
- [x] Bucket name containing account ID shown only as `<REDACTED_S3_BUCKET>` / `unicircle-cse363-<REDACTED_ACCOUNT_ID>-us-east-1`.
- [x] Operator public IP and EC2 public IPv4 masked (`<EC2_APP_PUBLIC_IP>`); not present in this document.
- [x] Zero AWS access keys (`AKIA*`/`ASIA*`), secret keys, `AWS_SESSION_TOKEN`, `.pem` contents, or passwords appear in this document.
- [x] `infra/config.env`, `infra/state.env`, `~/.aws/credentials`, and `.pem` files remain untracked/gitignored.
- [x] Only synthetic probe text (`unicircle synthetic probe ...`) was uploaded to S3.
