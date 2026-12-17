# Milestone C Verification Record — T7: AWS CLI v2 Automation & Reusable Scripts (`R7`)

- **Owner / Executor:** `@AbooSalh` (Issue `#60`, Milestone C live verification)
- **Date (UTC):** `2026-12-17T07:02Z – 2026-12-17T07:18Z` *(live AWS Academy Learner Lab `us-east-1` / `us-east-1a` session)*
- **Linked Architecture & Ops Docs:** [`infra/ops/README.md`](../../infra/ops/README.md) · [`ADR-003`](../04-adr/ADR-003-iac-strategy.md) · [`M3_FINAL_DEPLOYMENT.md`](./M3_FINAL_DEPLOYMENT.md) (`#55`)
- **Scripts Executed & Audited:** [`infra/ops/t7_cli_demo.sh`](../../infra/ops/t7_cli_demo.sh) · [`infra/ops/verify_no_orphans.sh`](../../infra/ops/verify_no_orphans.sh) · [`infra/ec2/manage_instances.sh`](../../infra/ec2/manage_instances.sh)
- **Redacted Evidence Captures:**
  - [`evidence/m3/60/01-t7-dry-run-and-live.txt`](./evidence/m3/60/01-t7-dry-run-and-live.txt)
  - [`evidence/m3/60/02-manage-status-and-orphans.txt`](./evidence/m3/60/02-manage-status-and-orphans.txt)
  - [`evidence/m3/60/03-error-handling-and-shellcheck.txt`](./evidence/m3/60/03-error-handling-and-shellcheck.txt)
- **CSE363 Scope:** `R7` (AWS CLI v2, ≥3 meaningful operations across ≥2 AWS services, reusable parameterized scripts, safe error handling, zero embedded credentials) · Mandatory Verification Test **`T7`**
- **Overall Status:** **`PASS`** *(including a 1-line fix to `t7_cli_demo.sh --health` discovered during live execution and `+x` executable bits added to `infra/ops/t7_cli_demo.sh` and `infra/ops/verify_no_orphans.sh`)*

> **Security & Redaction Audit (`PASS`):** Zero AWS credentials, session tokens, `.env` contents, or `.pem` keys appear in any script or evidence file. All 12-digit AWS Account IDs are redacted to `<AWS_ACCOUNT_ID>`, EC2 IPs to `<EC2_APP_PUBLIC_IP>` / `<EC2_APP_PRIVATE_IP>` / `<EC2_DB_PRIVATE_IP>`, and operator SSH CIDR to `<OPERATOR_IP>/32`.

---

## 1. Summary of `[measured]` T7 Operations & Checks

| Check ID | Script / Command | AWS Service(s) | Observed Outcome (`[measured]`) | Status | Evidence Ref |
| :---: | :--- | :--- | :--- | :---: | :--- |
| **`T7-1`** | `aws --version` & `./infra/ops/t7_cli_demo.sh --dry-run` | None (plan only) | `aws-cli/2.43.2`; printed 6 planned ops (7 with `--health`) across EC2, EBS, S3 without contacting AWS; exit `0` | **`PASS`** | [`01-t7-dry-run-and-live.txt`](./evidence/m3/60/01-t7-dry-run-and-live.txt) |
| **`T7-2`** | `bash infra/ops/t7_cli_demo.sh` | **EC2, EBS, S3** (6 ops) | Listed 2 running instances, 3 `gp3` volumes, tagged `vol-0f848abcb678c666c` with `LastVerified=2026-12-17`, verified S3 Versioning `Enabled`, Block Public Access all `true`, and listed 3 object versions; exit `0` | **`PASS`** | [`01-t7-dry-run-and-live.txt`](./evidence/m3/60/01-t7-dry-run-and-live.txt) |
| **`T7-3`** | `./infra/ops/t7_cli_demo.sh --health` | **EC2, EBS, S3** (7 ops) | Initial run at `07:02:34Z` caught AWS rejecting `tag:Project` on `describe-instance-status`; fixed script to pass `--instance-ids "${INSTANCE_IDS_ARR[@]}"`; re-run at `07:17:57Z` returned `InstanceStatus: ok`, `SystemStatus: ok` for both hosts; exit `0` | **`PASS`** | [`01-t7-dry-run-and-live.txt`](./evidence/m3/60/01-t7-dry-run-and-live.txt) |
| **`T7-4`** | `bash infra/ec2/manage_instances.sh status` | **EC2** (instances + SG) | Reported both `Project=CSE363` instances (`t3.small` app, `t3.micro` private DB) and `sg-app` TCP/22 allowlist `<OPERATOR_IP>/32`; exit `0` | **`PASS`** | [`02-manage-status-and-orphans.txt`](./evidence/m3/60/02-manage-status-and-orphans.txt) |
| **`T7-5`** | `bash infra/ops/verify_no_orphans.sh --allow-running` | **EC2, EBS, VPC, S3** | Audited 10 resource categories (`2` EC2, `3` EBS, `0` snapshots, `0` EIPs, `1` VPC, `1` S3, `1` VPCE, `0` T5 leftovers), ignored `7` non-CSE363 resources by count only; `RESULT: PASS`; exit `0` | **`PASS`** | [`02-manage-status-and-orphans.txt`](./evidence/m3/60/02-manage-status-and-orphans.txt) |
| **`T7-6`** | Error handling (missing creds + invalid flag) | **STS** (negative) / local | Missing/expired credentials exited `1` with clear message (`AWS STS credentials are invalid or expired...`) and zero AWS mutations; unknown flag `--bogus-flag` exited `1` with usage text | **`PASS`** | [`03-error-handling-and-shellcheck.txt`](./evidence/m3/60/03-error-handling-and-shellcheck.txt) |
| **`T7-7`** | `koalaman/shellcheck:stable` & `bash -n` | Static check | Zero ShellCheck warnings (`SHELLCHECK_EXIT=0`) and clean syntax (`BASH_N_EXIT=0`) across `t7_cli_demo.sh`, `verify_no_orphans.sh`, and `manage_instances.sh` | **`PASS`** | [`03-error-handling-and-shellcheck.txt`](./evidence/m3/60/03-error-handling-and-shellcheck.txt) |

---

## 2. Individual Test Record (`TEST_RECORD_TEMPLATE.md` §2 Format)

### Test Record: `T7 — AWS CLI v2 Automation & Reusable Operational Scripts`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R7` / `T7`: AWS CLI v2 executes ≥3 meaningful operations across ≥2 AWS services via reusable, parameterized, ShellCheck-clean scripts with zero embedded credentials and safe error handling. |
| **Input / Steps** | 1. Verify AWS CLI v2 (`aws --version`) and run `./infra/ops/t7_cli_demo.sh --dry-run`.<br>2. Execute `bash infra/ops/t7_cli_demo.sh` (6 operations across EC2, EBS, S3) and `./infra/ops/t7_cli_demo.sh --health` (7 operations, adding `ec2 describe-instance-status`).<br>3. Execute read-only operational scripts: `bash infra/ec2/manage_instances.sh status` and `bash infra/ops/verify_no_orphans.sh --allow-running`.<br>4. Test safe error handling: run `t7_cli_demo.sh` with stripped/missing AWS credentials (`AWS_SHARED_CREDENTIALS_FILE=/dev/null`, `AWS_EC2_METADATA_DISABLED=true`) and with an unknown flag (`--bogus-flag`).<br>5. Run `docker run --rm -v "$PWD":/w -w /w koalaman/shellcheck:stable infra/ops/t7_cli_demo.sh infra/ops/verify_no_orphans.sh infra/ec2/manage_instances.sh` and `bash -n`. |
| **Expected Output** | - `--dry-run` prints planned calls and exits `0` without contacting AWS.<br>- Live `t7_cli_demo.sh` and `--health` execute 6–7 operations across EC2, EBS, and S3, tag `unicircle-db-data` with `LastVerified=<UTC-date>`, redact account IDs/IPs, and exit `0`.<br>- `manage_instances.sh status` and `verify_no_orphans.sh --allow-running` exit `0` (`RESULT: PASS`).<br>- Negative error-handling runs exit non-zero (`1`) with clear error messages and zero AWS mutations.<br>- ShellCheck and `bash -n` exit `0` with zero warnings. |
| **Actual Result** | `[measured]` All 7 checks passed. Live `t7_cli_demo.sh` executed 6 operations (7 with `--health` after fixing `describe-instance-status` to pass `--instance-ids "${INSTANCE_IDS_ARR[@]}"` instead of an unsupported `tag:Project` filter) across **EC2, EBS, and S3** on `us-east-1`. Both `manage_instances.sh status` and `verify_no_orphans.sh --allow-running` exited `0` (`RESULT: PASS`, 0 orphans). Missing-credential and unknown-flag runs both exited `1` with actionable error messages and zero mutations. ShellCheck (`koalaman/shellcheck:stable`) and `bash -n` passed with exit code `0`, and executable permissions (`+x`) were restored on `infra/ops/t7_cli_demo.sh` and `infra/ops/verify_no_orphans.sh`. |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17` |
| **Evidence Ref** | [`evidence/m3/60/01-t7-dry-run-and-live.txt`](./evidence/m3/60/01-t7-dry-run-and-live.txt), [`02-manage-status-and-orphans.txt`](./evidence/m3/60/02-manage-status-and-orphans.txt), [`03-error-handling-and-shellcheck.txt`](./evidence/m3/60/03-error-handling-and-shellcheck.txt) |

#### Redacted Command / Output Snippet

```text
# ./infra/ops/t7_cli_demo.sh --health (summary excerpt)
[2026-12-17T07:17:43Z] Operation 1/6 [EC2 describe-instances] -> unicircle-app-ec2 (t3.small, running), unicircle-db-ec2 (t3.micro, running)
[2026-12-17T07:17:44Z] Operation 2/6 [EBS describe-volumes] -> 3 gp3 volumes in-use (8G, 8G, 10G)
[2026-12-17T07:17:48Z] Operation 3/6 [EBS create-tags] LastVerified=2026-12-17 on vol-0f848abcb678c666c
[2026-12-17T07:17:51Z] Operation 4/6 [S3 get-bucket-versioning] -> Status: Enabled
[2026-12-17T07:17:52Z] Operation 5/6 [S3 get-public-access-block] -> all 4 flags true
[2026-12-17T07:17:54Z] Operation 6/6 [S3 list-object-versions --max-items 5] -> 3 versions listed
[2026-12-17T07:17:55Z] Operation 7/7 [EC2 describe-instance-status --include-all-instances] -> both hosts ok/ok
[2026-12-17T07:17:57Z] [measured] Executed 7 AWS CLI operations across EC2, EBS, S3 (Project=CSE363, region=us-east-1).
```

---

## 3. Script Inputs, Expected Results & Error Handling

| Script | Inputs | Expected Result | Error Handling & Exit Codes |
| :--- | :--- | :--- | :--- |
| `infra/ops/t7_cli_demo.sh` | Flags: `--dry-run`, `--health`, `-h/--help`. Config: `infra/config.env` (`AWS_REGION`, `PROJECT_TAG`), optional `infra/state.env` (`EBS_DATA_VOLUME_ID`, `S3_BUCKET_NAME`). Auth: AWS CLI v2 ambient/Learner Lab credentials (never embedded). | Runs 6 operations (7 with `--health`) across EC2, EBS, S3; tags `unicircle-db-data` with `LastVerified=<UTC-date>`; pipes output through `redact_stream` to mask 12-digit account IDs and IPv4s. | `set -euo pipefail`. Validates CLI v2, allowed region (`us-east-1`/`us-west-2`), STS identity, and `Project=CSE363` tag before mutating. Exit codes: `0` success/help/dry-run, `1` usage/CLI/region/creds error, `2` no EC2 instances, `3` no EBS data volume or tag mismatch, `4` S3 bucket inaccessible. |
| `infra/ec2/manage_instances.sh` | Subcommand: `start`, `stop`, or `status`. Config: `infra/config.env`, `infra/state.env`. | `status` prints a read-only table of `Project=CSE363` EC2 instances (state, type, AZ, IPs) and the current `sg-app` TCP/22 allowlist. | `set -euo pipefail`. Rejects unknown subcommands, missing config, invalid region, or expired STS credentials with exit `1` before touching AWS. |
| `infra/ops/verify_no_orphans.sh` | Optional `--allow-running` or `-h/--help`. Config: `infra/config.env`, `infra/state.env`. | Prints a redacted table across 10 AWS resource classes (EC2, EBS, snapshots, EIPs, ENIs, VPC, S3, VPCE, T5 leftovers), counts non-CSE363 resources without naming them, and prints `RESULT: PASS`. | `set -euo pipefail`. Exits `0` only when zero unexpected `Project=CSE363` resources remain; exits `1` on orphans or invalid usage/prerequisites. |

---

## 4. AWS CLI vs AWS Console: One Advantage & One Limitation

- **Advantage (Repeatability, Auditability & Safety):** CLI scripts (`t7_cli_demo.sh`, `verify_no_orphans.sh`, `manage_instances.sh`) are version-controlled in Git, linted with ShellCheck, and execute the exact same parameterized queries and tag guards (`Project=CSE363`) across every 4-hour Learner Lab reset—producing deterministic, redacted, copy-ready audit logs that eliminate manual click-ops drift.
- **Limitation (No Visual Context & Explicit State Resolution):** Unlike the AWS Console, the CLI offers no interactive topology view or point-and-click discovery across related services; scripts must explicitly query, filter, and pass resource IDs between calls—and subtle API parameter differences (such as `ec2 describe-instance-status` rejecting `tag:Project` filters and requiring explicit `--instance-ids`, caught during this live run) only surface when tested against the real AWS API.

---

## 5. Acceptance Criteria → Evidence Map (Issue `#60`)

| # | Acceptance Criterion (`#60`) | Recorded Evidence | Status |
| :-: | :--- | :--- | :---: |
| 1 | **T7 record with redacted output** | `T7-1`–`T7-6` (`01-t7-dry-run-and-live.txt`, `02-manage-status-and-orphans.txt`, `03-error-handling-and-shellcheck.txt`): 7 live operations across EC2, EBS, S3 + `manage_instances.sh status` + `verify_no_orphans.sh --allow-running` + error handling + CLI vs Console analysis | **`PASS`** |
| 2 | **Scripts ShellCheck-clean, no embedded credentials** | `T7-7` (`03-error-handling-and-shellcheck.txt`): `koalaman/shellcheck:stable` exited `0` (zero warnings) and `bash -n` exited `0` across all 3 scripts; executable bits (`+x`) fixed on `t7_cli_demo.sh` and `verify_no_orphans.sh` | **`PASS`** |

---

## 6. Pre-Commit Redaction Checklist

- [x] 12-digit AWS Account IDs replaced with `<AWS_ACCOUNT_ID>`
- [x] EC2 public/private IPs and operator SSH CIDR replaced with `<EC2_APP_PUBLIC_IP>`, `<EC2_APP_PRIVATE_IP>`, `<EC2_DB_PRIVATE_IP>`, `<OPERATOR_IP>/32`
- [x] Zero AWS credentials, session tokens, `.env` contents, or `.pem` contents in scripts or evidence
- [x] Pre-commit redaction grep audit passed with 0 matches
