---
name: cse363-verification-evidence
description: >-
  Guides executing, documenting, and redacting verification evidence for CSE363
  Core tests (T1-T8) and the 4-part Bonus verification checklist without
  fabricating outputs or leaking secrets.
---

# CSE363 Verification Evidence Skill

Use this skill when executing verification tests against the real local or AWS Academy Learner Lab environment and recording auditable evidence for the CSE363 grading rubric.

> **Zero Fabrication Invariant:** NEVER fabricate, simulate, or extrapolate command outputs, HTTP status codes, AWS CLI JSON responses, or screenshots. Only record results from real executions. If a test has not been executed yet, mark it `PENDING`. If it fails, record `FAIL`, fix the root cause, and log the fresh `PASS` run.

## 1. Mandatory Core Test Matrix (T1–T8)

Every Core test below MUST have a dedicated, reproducible evidence entry (typically under `docs/07-verification/`):

| Test ID | Mapped Req | What to Verify |
| --- | --- | --- |
| **T1** | `R1` | Reachability: a user reaches the deployed EC2 application over its public endpoint and completes a meaningful workflow. |
| **T2** | `R6` | Container cooperation: two Compose services communicate; container status, logs and a health check are shown. |
| **T3** | `R4`, `R6` | Persistence: a saved record/file remains available after a container is recreated (`docker compose restart` or `down`/`up` without `-v`). |
| **T4** | `R5` | Storage protection: S3 version history and a controlled object-access method (presigned URL or role-authorized access) are demonstrated. |
| **T5** | `R4` | Recovery: create an EBS snapshot, restore it to a new volume, and verify data integrity (or record an instructor-approved documented substitute when restore is restricted). |
| **T6** | `R2`, `R3` | Security: network boundary tests (at least one allowed and two blocked paths) and IAM permission/denial evidence where access testing is permitted. |
| **T7** | `R7` | Automation: AWS CLI v2 commands and a reusable script execute or produce verifiable results, including **3+ operations across 2+ AWS services** and safe error handling. |
| **T8** | `R8` | Operational failure: diagnose a stopped or unhealthy container and bring the system back; capture the recovery evidence. |

> These definitions follow the official `CSE363_Cloud_Computing_Project_Updated.pdf` §8. Teardown/cost-hygiene checks belong to `R8` and should be evidenced with `T7` CLI output; `T8` is the operational-failure/recovery test, not the teardown test.

## 2. Mandatory Bonus 4-Part Verification Checklist

When implementing the Bonus Remote MCP + AI Agent track, document evidence for all four parts:
1. **Remote MCP Transport & Boundary Isolation:** Prove the Remote MCP endpoint is reachable over the ADR-approved transport/proxy and that the MCP container has **zero direct DB network access or DB credentials**.
2. **Per-User Authentication & Authorization Enforcement:** Capture **both** a valid user-authenticated tool call (`200`/success) **and** negative security tests proving unauthenticated (`401`) and unauthorized cross-user (`403`) requests are rejected.
3. **End-to-End AI Agent Workflow:** Demonstrate the AI Agent invoking Remote MCP tool(s) against the Application API, including strict input validation handling and verified resulting state in the application.
4. **Claude Code / Codex Live Client Proof:** Capture redacted session output and/or PNG screenshot proving Claude Code and/or Codex connected to the Remote MCP Server, discovered tools, and executed a live workflow end-to-end.

## 3. Standard Evidence Entry Template

Use this consistent structure for every test (`T1`–`T8` and `Bonus 1–4`):

```markdown
### <Test ID>: <Short Test Title>
- **Requirement(s):** `R#` (or `Bonus #`)
- **Status:** `PASS` | `FAIL` | `PENDING`
- **Executed At (UTC):** `YYYY-MM-DDTHH:MM:SSZ`
- **Environment / Commit:** `AWS Learner Lab (us-east-1)` | Git SHA `<short-sha>`
- **Command(s) Executed:**
  ```bash
  <exact parameterized command>
  ```
- **Expected Result:** <clear pass criterion>
- **Actual Result:** <concise factual observation>
- **Redacted Output / Evidence:**
  ```text
  <trimmed, redacted stdout/stderr>
  ```
- **Screenshot (optional PNG):** `![<caption >](./screenshots/<test-id>.png)`
```

## 4. Mandatory Pre-Commit Redaction Checklist

Before committing ANY log, JSON dump, or screenshot, scrub ALL of the following:
- [ ] AWS Access Keys (`AKIA...`, `ASIA...`) -> replace with `<REDACTED_AWS_KEY>`
- [ ] AWS Secret Access Keys & `AWS_SESSION_TOKEN` -> replace with `<REDACTED_SECRET>` / `<REDACTED_SESSION_TOKEN>`
- [ ] Bearer tokens, JWTs, API keys, cookies, Basic Auth headers -> replace with `<REDACTED_TOKEN>`
- [ ] Database passwords & connection string credentials -> replace with `<REDACTED_PASSWORD>`
- [ ] SSH private key paths/contents & personal home usernames if sensitive
- [ ] Personal email addresses or real PII -> replace with synthetic placeholders (`user1@example.test`)
- [ ] Ephemeral public IPv4 addresses (optional masking as `<EC2_PUBLIC_IP>` if policy requires; never hardcode in scripts)

Quick grep sanity check before committing `docs/`:
```bash
grep -rnE '(AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|AWS_SECRET_ACCESS_KEY|AWS_SESSION_TOKEN|Bearer [A-Za-z0-9._-]{15,}|BEGIN (RSA|OPENSSH|EC) PRIVATE KEY)' docs/ || echo "Clean"
```
