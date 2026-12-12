# Verification Test Suite & Records (`T1`–`T8`)

> **Course Alignment:** CSE363 Section 8 Verification Matrix (`T1`–`T8`).  
> **Security Reminder:** Before committing any logs or screenshots under `docs/07-verification/`, redact all AWS Account IDs (`<AWS_ACCOUNT_ID>`), access keys, session tokens, Bearer tokens, passwords, and private keys. Use synthetic data only.

---

## 1. Master Verification Matrix (`T1`–`T8`)

| Test ID | CSE363 Scope / Requirement | Test Title | Status (`Pending / Pass / Fail`) | Last Run Date | Executed By | Evidence Reference |
| :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| **T1** | `R1` | Reachability: deployed EC2 application reached and a workflow completed | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T2** | `R6` | Container Cooperation: Compose services communicate; status, logs and health shown | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T3** | `R4`, `R6` | Persistence: data survives container recreation (`restart` / `down` + `up` without `-v`) | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T4** | `R5` | Storage Protection: S3 version history and controlled access (presigned URL / role) | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T5** | `R4` | Recovery: EBS snapshot restored to a new volume and data integrity verified | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T6** | `R2`, `R3` | Security: network boundary (1 allowed / 2 blocked paths) and IAM permission evidence | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T7** | `R7` | Automation: AWS CLI v2 operations and a reusable script (3+ ops / 2+ services) | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T8** | `R8` | Operational Failure: diagnose a stopped/unhealthy container and restore service | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **Bonus 1–4** | *Bonus (Optional)* | Remote MCP transport/boundary, per-user auth, agent workflow, live client proof | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |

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
