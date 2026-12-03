# Verification Test Suite & Records (`T1`–`T8`)

> **Course Alignment:** CSE363 Section 8 Verification Matrix (`T1`–`T8`).  
> **Security Reminder:** Before committing any logs or screenshots under `docs/07-verification/`, redact all AWS Account IDs (`<AWS_ACCOUNT_ID>`), access keys, session tokens, Bearer tokens, passwords, and private keys. Use synthetic data only.

---

## 1. Master Verification Matrix (`T1`–`T8`)

| Test ID | CSE363 Scope / Requirement | Test Title | Status (`Pending / Pass / Fail`) | Last Run Date | Executed By | Evidence Reference |
| :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| **T1** | `R1` | Primary End-to-End User Workflow 1 | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T2** | `R1`, `R2` | Secondary Workflow 2 & Containerized Stack Health | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T3** | `R3`, `R4` | EBS Persistence Across Container & Instance Restart | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T4** | `R4` | S3 Object Upload, Storage & Retrieval Verification | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T5** | `R5` | HTTPS/TLS Enforcement & Network/Port Isolation | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T6** | `R6` | Health Checks, Structured Logs & Observability | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T7** | `R7` | Learner Lab Resource Hygiene & Cost/Teardown Audit | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **T8** | `R6`, `R4` | Failure Injection & Recovery Simulation | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |
| **M4** | *Bonus (Optional)* | Authenticated MCP Workflow & Security Boundary Check | `Pending` | *YYYY-MM-DD* | *@handle* | *TBD* |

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
