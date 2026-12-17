# UniCircle Operational Verification Scripts (`infra/ops/`)

- **Owner:** Role 3 Identity & Storage / Role 2 Compute
- **Issues:** [#58](https://github.com/AIU-SoftWave/UniCircle/issues/58) (T5), [#60](https://github.com/AIU-SoftWave/UniCircle/issues/60) (T7), [#62](https://github.com/AIU-SoftWave/UniCircle/issues/62) (teardown / zero orphans)
- **Related docs:** [`infra/README.md`](../README.md) · [`STORAGE.md`](../../docs/03-architecture/STORAGE.md) · [`COST_ESTIMATE.md`](../../docs/06-operations/COST_ESTIMATE.md) · [`.agents/rules/aws-learner-lab-guardrails.md`](../../.agents/rules/aws-learner-lab-guardrails.md)
- **Skill followed:** [`.agents/skills/cse363-aws-ops/SKILL.md`](../../.agents/skills/cse363-aws-ops/SKILL.md)

These scripts produce the **T5** (EBS snapshot/restore), **T7** (AWS CLI automation) and **R8** (zero-orphan teardown) evidence. They follow the same conventions as `infra/vpc/`, `infra/ec2/`, `infra/storage/` and `infra/teardown.sh`: `config.env`/`state.env` loading, `log`/`die` helpers, region validation, `Project=${PROJECT_TAG}` tag lookups, and redacted output.

> **Safety:** Every script refuses to modify a volume, snapshot or instance whose `Project` tag is not `CSE363`. The original data volume (`unicircle-db-data`) is only read and snapshotted. Nothing named or tagged `aspirra` is ever queried for mutation or reported by name.

---

## 1. Scripts

| Script | Test | What it does | Mutates AWS? |
| :--- | :---: | :--- | :--- |
| `ebs_snapshot_restore.sh create` | T5 | Snapshots the tagged data volume, restores a `gp3` volume in the same AZ, attaches it to the DB-bearing host as `/dev/sdg`, prints host-side read-only checks | Yes (creates snapshot + restore volume) |
| `ebs_snapshot_restore.sh verify` | T5 | SSHs to the DB-bearing host (through the app bastion in `2-ec2` mode) and runs the read-only mount + `PG_VERSION` checksum + file-count comparison | No |
| `ebs_snapshot_restore.sh cleanup` | T5 | Detaches/deletes the restore volume, deletes the snapshot, clears the state keys. Idempotent | Yes (deletes T5 resources) |
| `verify_no_orphans.sh` | R8 / T7 | Lists every `Project=CSE363` resource that costs money or blocks teardown; exits `0` only when none remain | No |
| `t7_cli_demo.sh` | T7 | Runs 6 operations across EC2, EBS and S3 (7 with `--health`); only mutation is the `LastVerified` tag on the data volume | Yes (one tag) |

---

## 2. Inputs

### `infra/config.env` (gitignored; copy from `infra/config.env.example`)

| Key | Used by | Purpose |
| :--- | :--- | :--- |
| `AWS_REGION` | all | Must be `us-east-1` or `us-west-2` |
| `PROJECT_TAG` | all | Tag filter, default `CSE363` |
| `DEPLOY_MODE` | T5 `create`/`verify` | `2-ec2` (bastion jump) or `single-ec2` (direct SSH) |
| `KEY_PATH` | T5 `verify` | Local SSH private key path (never commit it) |

### `infra/state.env` (gitignored, written by the provisioning scripts)

| Key | Used by | Purpose |
| :--- | :--- | :--- |
| `EBS_DATA_VOLUME_ID`, `EBS_DATA_AZ` | T5, T7 | Data volume lookup |
| `APP_INSTANCE_ID`, `DB_INSTANCE_ID` | T5 | DB-bearing host fallback when the volume is detached |
| `APP_PUBLIC_IP`, `DB_PRIVATE_IP` | T5 `verify` | Bastion + target hosts |
| `S3_BUCKET_NAME` | T7, orphan audit | App bucket name |
| `T5_SNAPSHOT_ID`, `T5_VOLUME_ID` | T5 | Written by `create`, read by `verify`/`cleanup`, cleared by `cleanup` |

### Environment overrides (T5)

| Variable | Default | Purpose |
| :--- | :--- | :--- |
| `T5_RESTORE_DEVICE` | `/dev/sdg` | Guest attach device |
| `T5_RESTORE_MOUNT` | `/mnt/t5-restore` | Read-only mount point |
| `T5_SNAPSHOT_TIMEOUT_SECONDS` | `1800` | Bounded `aws ec2 wait snapshot-completed` |
| `T5_VOLUME_TIMEOUT_SECONDS` | `900` | Bounded `aws ec2 wait volume-available` |
| `T5_ATTACH_TIMEOUT_SECONDS` | `600` | Bounded `aws ec2 wait volume-in-use` |

---

## 3. Order of use

1. **Pre-drill orphan check (optional):**
   ```bash
   ./infra/ops/verify_no_orphans.sh --allow-running
   ```
   Live instances, the data volume, the bucket and the VPC are expected here; only T5 leftovers and Elastic IPs fail the audit.

2. **T5 snapshot/restore drill:**
   ```bash
   ./infra/ops/ebs_snapshot_restore.sh create
   # Option A: run the printed host-side commands manually over SSH.
   # Option B: run the same checks automatically:
   ./infra/ops/ebs_snapshot_restore.sh verify
   # Capture the redacted output in the T5 record, then always clean up:
   ./infra/ops/ebs_snapshot_restore.sh cleanup
   ```
   `create` prints `[measured]` seconds for snapshot completion and for restore-volume availability.

3. **T7 CLI demo:**
   ```bash
   ./infra/ops/t7_cli_demo.sh --dry-run   # inspect the planned calls, no AWS contact
   ./infra/ops/t7_cli_demo.sh             # 6 operations across EC2, EBS, S3
   ./infra/ops/t7_cli_demo.sh --health    # adds ec2 describe-instance-status
   ```
   Copy the redacted output into the T7 record. Add one advantage (repeatable, scriptable, auditable) and one limitation (no interactive visual context; state must be resolved with queries) of CLI vs Console.

4. **Post-teardown strict audit (after `./infra/teardown.sh`):**
   ```bash
   ./infra/ops/verify_no_orphans.sh
   ```
   Must print `RESULT: PASS` and exit `0`.

---

## 4. Expected results

### T5 `create`

- Snapshot tagged `Name=unicircle-t5-snapshot`, `Project=CSE363`, `Purpose=t5-drill`.
- Restore volume tagged `Name=unicircle-t5-restore`, `Project=CSE363`, `Purpose=t5-drill`, in the same AZ as the DB host.
- `infra/state.env` gains `T5_SNAPSHOT_ID` and `T5_VOLUME_ID`.
- The printed/`verify` check shows matching `PG_VERSION` checksums and a consistent file count between `/mnt/t5-restore/postgres` and `/mnt/db-data/postgres`.

### T5 `cleanup`

- Restore volume detached and deleted, snapshot deleted, `T5_*` state keys removed.
- Re-running prints `Nothing to clean up; T5 resources are already absent.` and exits `0`.

### T7

- EC2 table: instance name, ID, state, type, AZ.
- EBS table: volume ID, size, type, state, AZ, attached instance.
- Data volume gains `LastVerified=<UTC date>`.
- S3: versioning status, all four Block Public Access flags, and up to five object versions.
- Final line: `[measured] Executed 6 AWS CLI operations across EC2, EBS, S3`.

### Orphan audit

| Mode | Passes when |
| :--- | :--- |
| `--allow-running` | Only live stack resources exist (instances, data volume, bucket, VPC); no T5 leftovers, no Elastic IPs |
| strict (default) | No `Project=CSE363` instances, volumes, snapshots, EIPs, ENIs, VPC, buckets or VPC endpoints remain |

Both modes print a redacted table and one line confirming how many non-`CSE363` resources were ignored (count only, no names or IDs).

---

## 5. Error handling and exit codes

| Script | Code | Meaning |
| :--- | :---: | :--- |
| `ebs_snapshot_restore.sh` | `1` | Missing config/state, AWS CLI not v2, invalid region, expired credentials, missing data volume, non-running DB host, or wait timeout |
| `verify_no_orphans.sh` | `0` | No orphans |
| `verify_no_orphans.sh` | `1` | Orphans remain (or invalid usage/prerequisites) |
| `t7_cli_demo.sh` | `0` | Success, `--dry-run`, or `--help` |
| `t7_cli_demo.sh` | `1` | Usage, AWS CLI v2, region, or credential problem |
| `t7_cli_demo.sh` | `2` | No `Project=CSE363` EC2 instances |
| `t7_cli_demo.sh` | `3` | No `Project=CSE363` EBS data volume |
| `t7_cli_demo.sh` | `4` | App S3 bucket missing/inaccessible |

On failure, T5 `create` prints the IDs it already created and the exact `cleanup` command; partial resources stay tagged `Project=CSE363` so `cleanup` can always find them. `--help` and `--dry-run` work without AWS credentials.

---

## 6. Redaction

Before pasting any output into `docs/07-verification/`:

- 12-digit account IDs → `<AWS_ACCOUNT_ID>` (also inside bucket names).
- Public/private IPv4 addresses → `<EC2_APP_PUBLIC_IP>`-style placeholders.
- The real domain → `<APP_DOMAIN>`.
- Operator CIDR → `<OPERATOR_IP>/32`.

`verify_no_orphans.sh` and `t7_cli_demo.sh` already redact account IDs and IPv4 addresses; `ebs_snapshot_restore.sh` prints only resource IDs, regions and AZs.

> **Live evidence status:** The scripts in this directory were statically checked (`bash -n` and ShellCheck) but have **not** been run against AWS in this change. T5/T7/orphan results remain `PENDING` until the live Milestone C runs are captured.
