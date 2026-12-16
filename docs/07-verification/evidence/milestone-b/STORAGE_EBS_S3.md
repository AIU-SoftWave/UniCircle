# Milestone B Evidence Snapshot — EBS Persistent Volume & Private Versioned S3 (`R3`, `R4`, `R5`, `R8`)

- **Source:** Merged Issue [#22](https://github.com/AIU-SoftWave/UniCircle/issues/22) / PR [#44](https://github.com/AIU-SoftWave/UniCircle/pull/44) verification record [`../../M2_EBS_S3_STORAGE.md`](../../M2_EBS_S3_STORAGE.md)
- **Executor / Date:** `@Slim-Hady` · `2026-12-16` (`14:29`–`15:34 UTC`; live AWS Academy Learner Lab `us-east-1` / `us-east-1a`)
- **Canonical Record:** [`../../M2_EBS_S3_STORAGE.md`](../../M2_EBS_S3_STORAGE.md)
- **Status:** **`Passed`** for EBS provisioning/mount/reboot/stop-start persistence (`EBS-1`–`EBS-4`), S3 configuration/role access/deny controls (`S3-1`–`S3-4`), and isolated storage teardown drill (`S3-5`); `T4` presigned URLs and `T5` snapshot-restore remain pending Milestone C

> **Snapshot & Redaction Note:** Extracted from the merged canonical record; AWS resource IDs, bucket name/ARN, filesystem UUID, and private IPv4 addresses are normalized to placeholders. No credentials, `.env` values, or real data. Only synthetic probe text was uploaded to S3. This snapshot is not a new live run by Issue #27.

---

## 1. Provisioning Summary (`[measured]`)

| Item | Recorded Result | Evidence Tag |
| :--- | :--- | :---: |
| EBS data volume | `<EBS_VOLUME_ID>` · `10 GiB` · `gp3` · `Encrypted: true` · `State: in-use` · `us-east-1a` · attached at `/dev/sdf`; guest `/dev/nvme1n1` | `[measured]` |
| Filesystem / mount | `ext4`, label `unicircle-dbdata`, UUID `<FS_UUID>`, mounted at `/mnt/db-data` (`9.8G`, `9.3G` free) | `[measured]` |
| `/etc/fstab` entry | `UUID=<FS_UUID> /mnt/db-data ext4 defaults,nofail,x-systemd.device-timeout=10 0 2` | `[measured]` |
| Reboot persistence | Probe file on `/mnt/db-data` survived full `aws ec2 reboot-instances`; mount restored automatically | `[measured]` |
| Stop/start persistence | After `manage_instances.sh start` (`236s`), `/mnt/db-data` auto-mounted from `/dev/nvme1n1` (`ext4`, UUID `<FS_UUID>`); DB host `uptime` ~3 min; instances stopped again `15:34:24Z` | `[measured]` |
| S3 bucket | `<S3_BUCKET_NAME>` · Block Public Access all 4 flags `true` · Versioning `Enabled` · default encryption `AES256` (SSE-S3, bucket key enabled) · ownership `BucketOwnerEnforced` · tags `Project=CSE363`, `ManagedBy=cli`, `Role=storage` | `[measured]` |
| Credential source | App EC2 uses IMDSv2 role `LabInstanceProfile` -> `arn:aws:sts::<REDACTED_ACCOUNT_ID>:assumed-role/LabRole/<APP_INSTANCE_ID>`; no static AWS env vars; no `~/.aws/credentials` | `[measured]` |
| S3 put/get/versioning | Two versions of `health/probe.txt` (50 bytes each); `GetObject` returned v2; `list-object-versions` showed 2 versions | `[measured]` |
| IAM deny proof | `aws iam create-user --user-name unicircle-should-fail` -> `AccessDenied` | `[measured]` |
| Public ACL deny proof | `aws s3api put-bucket-acl --acl public-read` -> `AccessDenied` (Block Public Access) | `[measured]` |
| Isolated teardown drill | Disposable versioned bucket (2 versions + 1 delete marker) and disposable 1 GiB volume deleted; real bucket/volume untouched | `[measured]` |

---

## 2. Redacted AWS CLI / Host Excerpts (from Canonical Record)

### 2.1 EBS Volume Configuration

```json
[
  {
    "VolumeId": "<EBS_VOLUME_ID>",
    "Size": 10,
    "VolumeType": "gp3",
    "Encrypted": true,
    "State": "in-use",
    "AvailabilityZone": "us-east-1a",
    "Attachments": [{ "InstanceId": "<DB_INSTANCE_ID>", "Device": "/dev/sdf", "State": "attached" }],
    "Tags": [
      { "Key": "Name", "Value": "unicircle-db-data" },
      { "Key": "Role", "Value": "storage" },
      { "Key": "Project", "Value": "CSE363" },
      { "Key": "ManagedBy", "Value": "cli" }
    ]
  }
]
```

### 2.2 Mount, fstab, and Stop/Start Persistence

```text
$ findmnt --fstab --mountpoint /mnt/db-data
TARGET       SOURCE                                    FSTYPE OPTIONS
/mnt/db-data UUID=<FS_UUID>                            ext4   defaults,nofail,x-systemd.device-timeout=10

$ sudo blkid /dev/nvme1n1
/dev/nvme1n1: LABEL="unicircle-dbdata" UUID="<FS_UUID>" TYPE="ext4"

# After reboot:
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
```

### 2.3 S3 Settings

```json
{
  "PublicAccessBlockConfiguration": {
    "BlockPublicAcls": true,
    "IgnorePublicAcls": true,
    "BlockPublicPolicy": true,
    "RestrictPublicBuckets": true
  }
}
{ "Status": "Enabled" }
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
{ "OwnershipControls": { "Rules": [ { "ObjectOwnership": "BucketOwnerEnforced" } ] } }
```

### 2.4 Role-Based Read/Write & Versioning (on App EC2)

```text
$ aws --version
aws-cli/2.38.0 Python/3.9.25 Linux/6.18.65-133.195.amzn2023.x86_64 source/x86_64.amzn.2023

# IMDSv2 role (temporary credentials, no keys on disk)
IMDSv2 role: LabRole
$ aws sts get-caller-identity --query Arn --output text
arn:aws:sts::<REDACTED_ACCOUNT_ID>:assumed-role/LabRole/<APP_INSTANCE_ID>

# Zero static keys
OK: no AWS_* static credential env vars
OK: no ~/.aws/credentials on host

# Two versions uploaded
$ aws s3api head-object --bucket <S3_BUCKET_NAME> --key health/probe.txt
{
  "ContentLength": 50,
  "ServerSideEncryption": "AES256",
  "VersionId": "<S3_VERSION_V2>"
}
$ aws s3 cp s3://<S3_BUCKET_NAME>/health/probe.txt -
unicircle synthetic probe v2 2026-12-16T14:48:12Z
$ aws s3api list-object-versions --bucket <S3_BUCKET_NAME> --prefix health/probe.txt
[
  { "VersionId": "<S3_VERSION_V2>", "IsLatest": true,  "Size": 50 },
  { "VersionId": "<S3_VERSION_V1>", "IsLatest": false, "Size": 50 }
]
```

### 2.5 Deny Controls

```text
# On App EC2 (LabRole)
$ aws iam create-user --user-name unicircle-should-fail
aws: [ERROR]: An error occurred (AccessDenied) when calling the CreateUser operation:
User: arn:aws:sts::<REDACTED_ACCOUNT_ID>:assumed-role/LabRole/<APP_INSTANCE_ID>
is not authorized to perform: iam:CreateUser ...

# From workstation (public ACL attempt)
$ aws s3api put-bucket-acl --bucket <S3_BUCKET_NAME> --acl public-read
aws: [ERROR]: An error occurred (AccessDenied) when calling the PutBucketAcl operation:
... because public ACLs are prevented by the BlockPublicAcls setting in S3 Block Public Access
```

### 2.6 Isolated Storage Teardown Drill

```text
# Disposable versioned bucket: 2 versions + 1 delete marker; disposable 1 GiB gp3 volume <TEST_VOLUME_ID>
$ S3_BUCKET_NAME=unicircle-cse363-teardown-test-<ts> EBS_DATA_VOLUME_ID=<TEST_VOLUME_ID> \
  bash infra/storage/teardown_storage.sh
[14:51:03Z] Deleting all object versions in s3://unicircle-cse363-teardown-test-<ts>...
[14:51:06Z] Deleting all delete markers in s3://unicircle-cse363-teardown-test-<ts>...
[14:51:09Z] Deleting empty S3 bucket unicircle-cse363-teardown-test-<ts>...
[14:51:10Z] Deleted S3 bucket unicircle-cse363-teardown-test-<ts>.
[14:51:13Z] Waiting for EBS volume <TEST_VOLUME_ID> to become available...
[14:51:14Z] Deleting EBS volume <TEST_VOLUME_ID>...
[14:51:15Z] Deleted EBS volume <TEST_VOLUME_ID>.
[14:51:15Z] Storage teardown complete.

OK: test bucket deleted
OK: test volume deleted
# Real volume still in-use and real bucket still present with its 2 versions (verified after drill)
```

---

## 3. Interpretation & Limitations

- **Measured (`[measured]`):** Dedicated encrypted gp3 volume attached/mounted/fstab-persisted; survives reboot and EC2 stop/start; private bucket configured with BPA/versioning/SSE/ownership; app role accesses S3 with zero static keys; versioning stores multiple versions; IAM create-user and public ACL attempts are denied; isolated storage teardown helper deletes versioned bucket + EBS volume cleanly.
- **Not claimed:** Snapshot/restore `T5` and presigned URL `T4` workflows are not yet executed; full `T7-NET` teardown of the main stack remains pending post-demo.
- **Learner Lab restriction shown:** IAM user/role creation blocked (`AccessDenied`) and only `LabInstanceProfile`/`LabRole` is used; private DB host accesses S3 via `$0/hr` Gateway VPC Endpoint `vpce-s3` instead of Internet/NAT.
