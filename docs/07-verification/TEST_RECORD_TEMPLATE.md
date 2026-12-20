# Verification Test Suite & Records (`T1`–`T8`)

> **Course Alignment:** CSE363 Section 8 Verification Matrix (`T1`–`T8`).  
> **Security Reminder:** Before committing any logs or screenshots under `docs/07-verification/`, redact all AWS Account IDs (`<AWS_ACCOUNT_ID>`), access keys, session tokens, Bearer tokens, passwords, and private keys. Use synthetic data only.

---

## 1. Master Verification Matrix (`T1`–`T8`)

| Test ID | CSE363 Scope / Requirement | Test Title | Status (`Pending / Pass / Fail`) | Last Run Date | Executed By | Evidence Reference |
| :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| **T1** | `R1` | Reachability: deployed EC2 application reached and a workflow completed | `Pass` | 2026-12-17 | `@AbooSalh` (AI-assisted, see AI_DECLARATION) | [`M3_T1_REACHABILITY.md`](./M3_T1_REACHABILITY.md) |
| **T2** | `R6` | Container Cooperation: Compose services communicate; status, logs and health shown | `Pass` | 2026-12-17 | `@AbooSalh` (AI-assisted, see AI_DECLARATION) | [`M3_T2_CONTAINER_COOPERATION.md`](./M3_T2_CONTAINER_COOPERATION.md) |
| **T3** | `R4`, `R6` | Persistence: data survives container recreation (`restart` / `down` + `up` without `-v`) | `Pass` | 2026-12-17 | `@AbooSalh` (AI-assisted, see AI_DECLARATION) | [`M3_T3_PERSISTENCE.md`](./M3_T3_PERSISTENCE.md) |
| **T4** | `R5` | Storage Protection: S3 version history and controlled access (presigned URL / role) | `Pass` | 2026-12-17 | `@AbooSalh` (AI-assisted, see AI_DECLARATION) | [`M3_T4_STORAGE_PROTECTION.md`](./M3_T4_STORAGE_PROTECTION.md) |
| **T5** | `R4` | Recovery: EBS snapshot restored to a new volume and data integrity verified | `Pass` | 2026-12-17 | `@AbooSalh` (AI-assisted, see AI_DECLARATION) | [`M3_T5_EBS_SNAPSHOT_RESTORE.md`](./M3_T5_EBS_SNAPSHOT_RESTORE.md) |
| **T6** | `R2`, `R3` | Security: network boundary (1 allowed / 2 blocked paths) and IAM permission evidence | `Pass` | 2026-12-17 | `@AbooSalh` (AI-assisted, see AI_DECLARATION) | [`M3_T6_SECURITY_BOUNDARY_IAM.md`](./M3_T6_SECURITY_BOUNDARY_IAM.md) |
| **T7** | `R7` | Automation: AWS CLI v2 operations and a reusable script (3+ ops / 2+ services) | `Pass` | 2026-12-17 | `@AbooSalh` (AI-assisted, see AI_DECLARATION) | [`M3_T7_AWS_CLI_AUTOMATION.md`](./M3_T7_AWS_CLI_AUTOMATION.md) |
| **T8** | `R8` | Operational Failure: diagnose a stopped/unhealthy container and restore service | `Pass` | 2026-12-17 | `@AbooSalh` (AI-assisted, see AI_DECLARATION) | [`M3_T8_FAILURE_RECOVERY.md`](./M3_T8_FAILURE_RECOVERY.md) |
| **Bonus 1–4** | *Bonus (Optional)* | Remote MCP transport/boundary, per-user auth, agent workflow, live client proof | `Pass` | 2026-12-20 | `@AbooSalh`, `@Slim-Hady` (AI-assisted, see AI_DECLARATION) | [`M4_BONUS_SELF_CHECK.md`](./M4_BONUS_SELF_CHECK.md) (10/10, 4-part matrix), [`M4_BONUS_DEMO_VIDEO.md`](./M4_BONUS_DEMO_VIDEO.md) |

> These test definitions follow the official `CSE363_Cloud_Computing_Project_Updated.pdf` §8. Schedule teardown/cost evidence under `R8` using `T7` CLI output; `T8` is the operational-failure/recovery test, not the teardown test.

---

## 2. Individual Test Record Template

Duplicate this block (or create one file per test such as `docs/07-verification/T1.md`) for each executed test:

### Test Record: `T# — [Test Name]`

| Field | Record |
| :--- | :--- |
| **Goal** | *[State the exact requirement (`R1`–`R8` or Bonus) and behavior being verified.]* |
| **Input / Steps** | *[List exact reproducible CLI commands, HTTP requests, or UI steps.]* |
| **Expected Output** | *[Describe the exact status code, UI state, persisted record, S3 object, or recovery outcome expected.]* |
| **Actual Result** | *[Summarize observed behavior and attach redacted command output below.]* |
| **Pass / Fail** | `Pending` *(update to `Pass` or `Fail` after execution)* |
| **Date** | `YYYY-MM-DD` |
| **Evidence Ref** | `docs/07-verification/evidence/<redacted-screenshot-or-log>` |

#### Redacted Command / Output Snippet

```text
# Paste exact command(s) and redacted output here
```
