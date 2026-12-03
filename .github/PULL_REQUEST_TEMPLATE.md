## Linked Issue

- Closes #<!-- issue-number -->

---

## Summary of Changes

<!-- Briefly describe what this PR changes, why it is needed, and any key architectural notes. -->

---

## CSE363 Requirement & Verification Coverage

Check all items addressed by this PR:

### Core Requirements (R1–R8)
- [ ] `R1` — Cloud web application & core user workflows
- [ ] `R2` — Containerization & multi-service orchestration (Docker / Compose)
- [ ] `R3` — AWS EC2 deployment (AWS Academy Learner Lab)
- [ ] `R4` — Persistent block storage (EBS) & object storage (S3)
- [ ] `R5` — Reverse proxy, HTTPS/TLS & network security
- [ ] `R6` — Observability, health checks & logging
- [ ] `R7` — Cost awareness, resource hygiene & teardown runbook
- [ ] `R8` — Documentation, ADRs, diagrams & reproducible runbooks

### Verification Tests (T1–T8)
- [ ] `T1`  - [ ] `T2`  - [ ] `T3`  - [ ] `T4`
- [ ] `T5`  - [ ] `T6`  - [ ] `T7`  - [ ] `T8` (Failure / Recovery Simulation)

### Optional Bonus
- [ ] `M4` — AI Agent & MCP Server Bonus (10 marks)

---

## Redacted Evidence & Verification

> **Reminder:** Redact all AWS Account IDs, access keys, session tokens, Bearer tokens, passwords, and sensitive IPs before pasting logs or uploading screenshots.

```text
# Paste key command(s) and redacted output proving this PR works
```

- Screenshot / verification doc link (if applicable): `N/A`

---

## Security & Learner Lab Self-Check

- [ ] No secrets, `.env`, `*.pem`, `*.key`, AWS credentials, or Bearer tokens are included in commits or logs.
- [ ] Ran `gitleaks` locally (or confirmed CI `gitleaks` check passes).
- [ ] Only synthetic/dummy data is used (zero real PII).
- [ ] No `CSE363_*.pdf` course handout files are committed.
- [ ] AWS Academy Learner Lab constraints respected (`us-east-1`/`us-west-2`, `LabInstanceProfile`, no paid NAT GW or unassociated EIPs).
- [ ] If touching M4 Bonus MCP: per-user Bearer auth enforced, no direct DB access, tool inputs/outputs treated as untrusted.

---

## Grading Logs & AI-Assistance Declaration

- [ ] Updated `docs/08-report/CONTRIBUTION_LOG.md` (if this PR completes a trackable milestone/task).
- [ ] **No AI tools** were used for this PR, **OR**
- [ ] **AI tools were used** — I personally reviewed/tested all AI-assisted output and logged the usage in `docs/08-report/AI_DECLARATION.md`.
