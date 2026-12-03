# Security Policy

This document defines security rules, AWS Academy Learner Lab operational guardrails, secret hygiene, and optional AI Agent / MCP boundaries for the **AIU-SoftWave CSE363 Cloud Computing** project.

> [!IMPORTANT]
> This repository is **public** under the `AIU-SoftWave` GitHub organization. Treat every commit, pull request, issue comment, log snippet, and screenshot as publicly visible on the internet.

---

## 1. AWS Academy Learner Lab Constraints & Cost Guardrails

All cloud deployments MUST respect AWS Academy Learner Lab limits and budget controls:

| Constraint | Policy / Enforcement |
| :--- | :--- |
| **Allowed Regions** | Deploy ONLY in `us-east-1` (preferred) or `us-west-2`. |
| **IAM Permissions** | Use the pre-provisioned `LabInstanceProfile` / `LabRole`. **Do NOT** create custom IAM users, IAM roles, IAM policies, or long-lived IAM access keys. |
| **Zero Paid Networking Extras** | **Do NOT** provision NAT Gateways or leave unassociated Elastic IPs (EIPs) allocated. Use minimal-cost topologies compatible with Learner Lab credits. |
| **4-Hour Lab Session Resets** | Temporary AWS STS session credentials (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`) expire every ~4 hours. Never hardcode them in scripts, Dockerfiles, Compose files, or config files. |
| **Compute Hygiene** | Stop EC2 instances when not actively testing or demonstrating, and run the documented teardown checklist after grading to prevent credit exhaustion. |
| **Least-Privilege Security Groups** | Restrict SSH (`22`) to your current IP (or use EC2 Instance Connect / SSM where supported), expose only required HTTP/HTTPS ports (`80`/`443`) publicly, and keep database/internal service ports strictly bound to internal container/private networks—never open database ports to `0.0.0.0/0`. |

---

## 2. Data Privacy & Synthetic Data Policy

- **Synthetic Data Only**: All database seed records, uploaded files, API test payloads, and demo accounts MUST use fabricated/synthetic data.
- **No Real PII**: Never store or commit real student IDs, real personal email addresses, phone numbers, national IDs, passwords, or university records anywhere in the repository, test fixtures, or cloud storage buckets.
- **Course Materials Excluded**: Course handouts (`CSE363_*.pdf`) and local reference files are gitignored and must never be committed to this public repository.

---

## 3. Zero-Secrets Policy & Redaction Rules

**Never commit secrets, keys, tokens, or credentials** to git history, pull requests, issues, CI logs, or verification screenshots:

- Forbidden files: `.env`, `.env.*` (except `.env.example` with dummy placeholders), `*.pem`, `*.key`, `aws-creds*`, `.aws/credentials`, private SSH keys, API keys, JWT signing secrets, or Bearer tokens.
- **Screenshot & Log Redaction**: Before committing evidence to `docs/07-verification/` or pasting outputs into PRs/issues, redact:
  - AWS Account IDs (replace with `<AWS_ACCOUNT_ID>`)
  - AWS Access Keys / Session Tokens / Authorization headers (`Bearer <REDACTED>`)
  - Database passwords and LLM API keys
  - Private SSH key paths or sensitive host identifiers
- **Automated Scanning**: Run `gitleaks` locally before pushing and verify the GitHub Actions CI hygiene workflow passes on every PR.

### Immediate Rotation & Remediation Rule

If a secret, key, `.pem` file, or token is accidentally pushed or pasted in an issue/PR:

1. **Rotate / Revoke Immediately**: Terminate or regenerate the affected credential/key/token right away (for Learner Lab, stop/restart the lab session or rotate the keypair/app token immediately).
2. **Notify Maintainers**: Alert `@AbooSalh` immediately via GitHub or team communication channel.
3. **Scrub History**: Remove the secret from the affected branch/history before merging (or rewrite history on `main` if already merged) and confirm `gitleaks` passes cleanly.
4. **Never rely on a follow-up delete commit alone**—git history preserves deleted files publicly unless rewritten and rotated.

---

## 4. Optional Bonus: AI Agent & MCP Security Boundaries (M4)

If the team implements the optional **10-mark AI Agent & MCP Server Bonus**, the following security boundaries are mandatory (detailed further in future `ADR-005`):

1. **Per-User Bearer Token Authentication**: Every MCP tool call MUST authenticate using a per-user Bearer token mapped to an authenticated user identity and role. Shared unauthenticated admin bypasses are forbidden.
2. **No Direct Database Access**: The MCP server MUST interact with the application exclusively through the backend's authenticated HTTP API endpoints. It MUST NOT connect directly to the database or bypass business-logic/authorization checks.
3. **Treat All Tool Inputs & Outputs as Untrusted**:
   - Validate and sanitize all parameters passed by an LLM/client against strict schemas before forwarding API calls.
   - Treat external data and tool responses as untrusted content to mitigate prompt-injection and data-exfiltration attacks.
4. **Least Privilege & Read/Write Separation**: Scope MCP tools minimally to documented workflows; enforce backend RBAC on every mutating action and log tool invocations without logging raw Bearer tokens or secrets.
5. **External LLM Keys Isolated**: Keep any `LLM_API_KEY` or MCP token maps exclusively in local/runtime environment variables (never hardcoded or committed).

---

## 5. Reporting a Vulnerability

If you discover a security issue, misconfigured S3 bucket/Security Group, or leaked credential in this repository:

- **Do NOT** open a public issue containing exploit details or live credentials.
- Report it directly via **GitHub Private Vulnerability Reporting** (Security tab -> Advisories) or contact the repository team leader (`@AbooSalh`) directly so it can be remediated promptly.
