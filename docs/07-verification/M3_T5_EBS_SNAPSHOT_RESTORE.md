# Milestone C Verification Record — T5: EBS Snapshot, Restore to New Volume & Data Integrity (`R4`)

- **Issue:** `Closes #58`
- **Requirement(s):** `R4` (EBS Persistent Block Storage & Snapshot/Restore Recovery)
- **Status:** **`PASS`** *(live snapshot, restore to new `gp3` volume in `us-east-1a`, read-only mount + SHA-256 verification, cleanup, and zero-orphan audit all passed)*
- **Executed At (UTC):** `2026-12-17T07:34:03Z – 2026-12-17T07:37:47Z`
- **Environment / Commit:** AWS Academy Learner Lab (`us-east-1` / `us-east-1a`), `unicircle-db-ec2` (`i-09e81f11115a89f80`, `t3.micro`), live EBS data volume `vol-0f848abcb678c666c` (`/mnt/db-data`) | Branch `test/58-t5-live` (`42db4b6`)
- **Script Updated:** [`infra/ops/ebs_snapshot_restore.sh`](../../infra/ops/ebs_snapshot_restore.sh) (extended `verify` to compare `t5-sentinel.txt` SHA-256 between restored and live mounts when present, fixed `0700` `postgres` directory check to use `sudo test -f`, and switched bastion SSH from `-J` to `ProxyCommand` with `IdentitiesOnly=yes`; ShellCheck exit `0`)
- **Evidence Files:**
  - [`docs/07-verification/evidence/m3/58/01-t5-snapshot-restore-verify.txt`](./evidence/m3/58/01-t5-snapshot-restore-verify.txt)
  - [`docs/07-verification/evidence/m3/58/02-t5-cleanup-and-orphan-audit.txt`](./evidence/m3/58/02-t5-cleanup-and-orphan-audit.txt)

---

## 1. Individual Test Record (`TEST_RECORD_TEMPLATE.md` §2 Format)

### Test Record: `T5 — Recovery: EBS Snapshot Restored to New Volume & Data Integrity Verified`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R4`: snapshot the live `/mnt/db-data` EBS volume (`vol-0f848abcb678c666c`), restore it to a new `gp3` volume in the same Availability Zone (`us-east-1a`), mount it read-only on `unicircle-db-ec2`, verify byte-for-byte integrity of both PostgreSQL metadata (`PG_VERSION` + file count) and a freshly written sentinel file (`t5-sentinel.txt`), confirm the T3 sentinel row in live PostgreSQL, and clean up all temporary snapshot/volume resources with zero orphans. |
| **Input / Steps** | 1. On `unicircle-db-ec2`, wrote `/mnt/db-data/t5-sentinel.txt` (`t5-sentinel 2026-12-17T07:32:56Z`), ran `sudo sync`, and recorded its SHA-256 (`e1b77939f744a9a68c1ef73920fc0c884514ee114ccebefe210d72a9ca440a0f`).<br>2. Ran `bash infra/ops/ebs_snapshot_restore.sh create` to snapshot `vol-0f848abcb678c666c`, restore a new `gp3` volume in `us-east-1a`, and attach it as `/dev/sdg`.<br>3. Ran `bash infra/ops/ebs_snapshot_restore.sh verify` to mount the restored NVMe device read-only (`ro,noload`) at `/mnt/t5-restore` and compare `PG_VERSION`, file count, and `t5-sentinel.txt` SHA-256 against `/mnt/db-data`.<br>4. Ran read-only `psql` on `unicircle-db-1` to confirm the T3 persistence sentinel row.<br>5. Ran `bash infra/ops/ebs_snapshot_restore.sh cleanup`, then `bash infra/ops/verify_no_orphans.sh --allow-running`, and removed `/mnt/db-data/t5-sentinel.txt`. |
| **Expected Output** | - Snapshot completes and new `gp3` volume attaches in `us-east-1a` without touching the live data volume.<br>- `verify` confirms identical `PG_VERSION` (`16`), identical `PG_VERSION` SHA-256, consistent file count, and identical `t5-sentinel.txt` SHA-256, then cleanly unmounts `/mnt/t5-restore`.<br>- Live `psql` returns the `T3 persistence sentinel` row.<br>- `cleanup` deletes both restore volume and snapshot; `verify_no_orphans.sh --allow-running` exits `0` with `RESULT: PASS` (0 T5 leftovers). |
| **Actual Result** | `[measured]` All snapshot, restore, verification, and cleanup steps passed live:<br>- Snapshot `snap-0e6bec775fe519c86` created & completed in `65s`.<br>- Restore volume `vol-0eb809ee770f36129` (`gp3`, `us-east-1a`) created & became `available` in `4s`, attached as `/dev/sdg` (`/dev/nvme2n1`).<br>- `verify` passed: `restored_PG_VERSION=16` == `live_PG_VERSION=16` (SHA-256 `e6c21e8d260fe71882debdb339d2402a2ca7648529bc2303f48649bce0380017`), `restored_file_count=1303` == `live_file_count=1303`, and `t5-sentinel.txt` SHA-256 matched identically (`e1b77939f744a9a68c1ef73920fc0c884514ee114ccebefe210d72a9ca440a0f`, `t5_sentinel_sha256_match=YES`).<br>- Live `psql` confirmed row `999ceb58-2398-40aa-9bc2-b56eee32e44c` (`T3 persistence sentinel 2026-12-17T07:22:57Z`, `published`).<br>- `cleanup` detached/deleted `vol-0eb809ee770f36129` and deleted `snap-0e6bec775fe519c86` in `13s`; `verify_no_orphans.sh --allow-running` exited `0` (`RESULT: PASS`, 0 T5 restore volumes, 0 T5 snapshots); `/mnt/db-data/t5-sentinel.txt` removed.<br>- **Finding fixed in `ebs_snapshot_restore.sh`:** The original `verify` checked `[[ ! -f "${MOUNT_POINT}/postgres/PG_VERSION" ]]` as `ec2-user` without `sudo` (which failed because `postgres/` is `0700` owned by UID `70:70`) and used `ssh -J` without forwarding `-i`; both were fixed and passed ShellCheck cleanly. |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17` (`07:34:03Z – 07:37:47Z`) |
| **Evidence Ref** | [`01-t5-snapshot-restore-verify.txt`](./evidence/m3/58/01-t5-snapshot-restore-verify.txt), [`02-t5-cleanup-and-orphan-audit.txt`](./evidence/m3/58/02-t5-cleanup-and-orphan-audit.txt) |

---

## 2. `[measured]` Snapshot & Restore Timings

| Operation | Measured Duration / Value | Evidence Tag | Resource ID |
| :--- | :--- | :---: | :--- |
| **EBS Snapshot (`create-snapshot` + `wait`)** | `65s` | `[measured]` | `snap-0e6bec775fe519c86` (from `vol-0f848abcb678c666c`) |
| **Restore Volume (`create-volume` + `available`)** | `4s` | `[measured]` | `vol-0eb809ee770f36129` (`gp3`, `us-east-1a`) |
| **Read-Only Integrity Check (`verify`)** | `4s` (`1303` files, `PG_VERSION=16`, sentinel SHA-256 match) | `[measured]` | `/dev/nvme2n1` → `/mnt/t5-restore` |
| **Cleanup (`detach` + `delete-volume` + `delete-snapshot`)** | `13s` | `[measured]` | `0` T5 leftovers (`verify_no_orphans.sh` → `PASS`) |

---

## 3. Pre-Commit Redaction Checklist

- [x] Zero real IPs, domains, operator CIDRs, 12-digit AWS Account IDs (`<AWS_ACCOUNT_ID>`), passwords, or `.pem` contents committed
- [x] `infra/ops/ebs_snapshot_restore.sh` validated with `bash -n` and `koalaman/shellcheck:stable` (0 warnings/errors)
- [x] Zero temporary T5 EBS volumes, snapshots, or sentinel files left behind
