# IAM Permission Matrix — AWS Academy `LabInstanceProfile` (`LabRole`)

- **Owner / Author:** `@Slim-Hady`
- **Date:** `2026-12-10`
- **Linked Issue:** `#20`
- **Related ADR:** `docs/04-adr/ADR-002-storage-ebs-vs-s3.md`
- **Scope:** Core (`R3` IAM access control, `R4` EBS ops via CLI on EC2, `R5` S3 access)

## 1. Why this document exists

AWS Academy Learner Lab does **not** let students create new IAM users, roles, or custom policies. UniCircle must use the lab’s pre-built instance profile:

| Lab name | What it is |
| --- | --- |
| **`LabRole`** | Pre-provisioned IAM role inside the Academy account |
| **`LabInstanceProfile`** | Instance profile that attaches `LabRole` to EC2 |

EC2 then gets **short-lived credentials** from Instance Metadata Service (IMDSv2). The App talks to S3 with those credentials. We never put `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` in Git, Compose files, or containers.

## 2. Why IAM roles beat embedded access keys

| Topic | IAM role on EC2 (`LabInstanceProfile`) | Long-lived access keys in files |
| --- | --- | --- |
| Lifetime | Temporary session credentials that rotate | Keys stay valid until someone rotates them |
| Leak risk | Nothing secret to commit; keys are not on disk | Keys in `.env` or code can leak in Git |
| Least privilege | Bound to the EC2 instance and lab policy | Same keys can be copied to any laptop |
| Learner Lab fit | Required path (no custom IAM creation) | Still needs a user/key the lab may block or expire |

**Rule for UniCircle:** App and ops scripts on EC2 use `LabInstanceProfile` only. Developer laptops may use the temporary AWS Academy CLI credentials from the lab console for provisioning, never committed keys.

## 3. Who needs what

### 3.1 Human team (laptop / CloudShell)

Used for provisioning, checks, and teardown during a live lab session.

| Need | Typical actions | Notes |
| --- | --- | --- |
| EC2 / VPC / SG | Describe/create/terminate lab resources for `R1`/`R2` | Regions: `us-east-1` or `us-west-2` only |
| EBS | Create/attach/snapshot/restore data volume | Same AZ as DB host; mount `/mnt/db-data` on the host |
| S3 | Create private bucket; put/get test objects; empty versions at teardown | Block Public Access ON; Versioning ON; default SSE |
| IAM read / deny proof | `sts get-caller-identity`; planned `iam create-user` deny test | **Never** create real users/roles for the project |
| CloudWatch (if used later) | Basic metrics/logs within lab limits | Only after observability ADR is accepted |

### 3.2 EC2 hosts (via `LabInstanceProfile` → `LabRole`)

| Host | Needs from IAM | Does **not** need |
| --- | --- | --- |
| **App EC2** (public subnet) | S3 read/write on the project bucket; optional CloudWatch put if approved later | IAM admin; DB port to the internet; static AWS keys |
| **DB EC2** (private subnet) | Usually none for S3 day-to-day; host uses local EBS mount `/mnt/db-data` | Public S3 policy; embedded keys; IAM create APIs |

### 3.3 Application runtime (container on App EC2)

| Capability | How it is granted | Used for |
| --- | --- | --- |
| Upload / download objects | SDK default credential chain → IMDSv2 → `LabRole` | Posters, rulebooks, synthetic CVs, CSV exports |
| Presigned URLs | Same role signs short-lived URLs | Authorized student/organizer downloads (`T4`) |
| DB access | **Not via IAM** — private network + app DB credentials in env (never in Git) | Relational data on EBS-backed volume |

## 4. Permission matrix (planned allow / deny)

> Exact managed-policy JSON is owned by AWS Academy. This table is the **team contract**: what UniCircle expects to work, and what must stay denied.

| Actor | Service | Action intent | Expectation |
| --- | --- | --- | --- |
| App EC2 / App container | S3 | `ListBucket`, `GetObject`, `PutObject`, `DeleteObject` on project bucket | **Allow** (private bucket only) |
| App EC2 / App container | S3 | Make bucket or objects public | **Deny** (Block Public Access ON) |
| Any EC2 / CLI in lab | IAM | `CreateUser`, `CreateRole`, `CreatePolicy`, `AttachRolePolicy` | **Deny** (Learner Lab) |
| Any principal | EC2 | Attach only existing `LabInstanceProfile` | **Allow** profile attach; **no** new profiles |
| Team CLI | EBS / EC2 | Volume create/attach/snapshot for `/mnt/db-data` | **Allow** in lab session |
| Anyone | Secrets in Git | Commit keys, `.pem`, real `.env` secrets | **Forbidden** by project policy |

## 5. Planned denied-action test (`AccessDenied`)

After the App EC2 runs with `LabInstanceProfile`, capture redacted proof that IAM admin APIs are blocked:

```bash
# From a lab session with Academy credentials (laptop or EC2 CLI)
aws sts get-caller-identity

# Planned deny test — expect AccessDenied (do not retry with workarounds)
aws iam create-user --user-name unicircle-should-fail
```

**Expected result:** `AccessDenied` (or equivalent authorization error).  
**Evidence rule:** Store only redacted output (no account IDs, no keys, no tokens). Do **not** invent the result — run it in a real lab session and attach evidence when available (Issue `#22` / verification logs).

## 6. Operational checklist

1. Launch or update EC2 with **`LabInstanceProfile`** (`LabRole`) — never a custom role.
2. Confirm region is `us-east-1` or `us-west-2`.
3. From App EC2, prove S3 put/get with **no** static keys in the environment.
4. Keep the S3 bucket private: Block Public Access ON, Versioning ON, default SSE.
5. At teardown, empty all object versions and delete markers, then delete the bucket; remove unattached EBS volumes and temp restore volumes.

## 7. Related documents

- `docs/04-adr/ADR-002-storage-ebs-vs-s3.md` — why EBS and S3 are split
- `docs/00-proposal/PROPOSAL.md` — storage & IAM rationale in the proposal
- `.agents/rules/aws-learner-lab-guardrails.md` — hard lab limits
