# Milestone C Verification Record — T6 Security: Network Boundary & IAM Evidence

- **Test ID:** `T6` (Issue `#59`, Milestone C live read-only verification)
- **Requirement(s):** `R2` (VPC & Network Isolation), `R3` (IAM & Access Control via `LabInstanceProfile`)
- **Executed At (UTC):** `2026-12-17T06:58:45Z – 2026-12-17T07:00:34Z` *(live AWS Academy Learner Lab `us-east-1` / `us-east-1a`)*
- **Environment / Commit:** `AWS Learner Lab (us-east-1)` · Git SHA `01cd0de` (`main`, post-PR `#95`)
- **Linked Docs:** [`M3_FINAL_DEPLOYMENT.md`](./M3_FINAL_DEPLOYMENT.md) (`#55`) · [`VPC_NETWORKING.md`](../03-architecture/VPC_NETWORKING.md) · [`STORAGE.md`](../03-architecture/STORAGE.md)
- **Redacted Evidence Captures:** [`01-allowed-paths.txt`](./evidence/m3/59/01-allowed-paths.txt) · [`02-blocked-paths.txt`](./evidence/m3/59/02-blocked-paths.txt) · [`03-security-groups.txt`](./evidence/m3/59/03-security-groups.txt) · [`04-iam-and-imdsv2.txt`](./evidence/m3/59/04-iam-and-imdsv2.txt)
- **Overall Status:** **`PASS`** *(2 allowed network paths, 3 blocked network paths, Security Group audit, IAM allowed + denied probes, and IMDSv2 enforcement all passed)*

> **Non-Destructive Execution Note:** All probes were strictly read-only against the running Milestone C stack (`unicircle-app-ec2` `i-06521d3f265c044db`, `unicircle-db-ec2` `i-09e81f11115a89f80`). Zero containers, instances, security groups, DNS records, or S3 settings were modified.
>
> **DNS Resolver Note:** During the session, the WSL workstation's local stub resolver still held a negative cache entry for `<APP_DOMAIN>` (`getent hosts` returned NXDOMAIN) while public DNS resolved `<APP_DOMAIN>` → `<EC2_APP_PUBLIC_IP>`. Probe `A1` therefore used `curl --resolve "<APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>"` against the live Caddy TLS endpoint on port `443`.

---

## 1. T6 Verification Summary Table (`[measured]`)

| Path / Check | Command (Parameterized / Redacted) | Expected Result | Actual Result (`[measured]`) | Pass / Fail |
| :--- | :--- | :--- | :--- | :---: |
| **A1 (Allowed):** Workstation → Public HTTPS (`443/tcp`) | `curl -sS -i --resolve "<APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>" "https://<APP_DOMAIN>/health"` | `HTTP/2 200` with `{"status":"ok"}` | `HTTP/2 200`, `via: 1.1 Caddy`, security headers (`HSTS`, `CSP`, `X-Frame-Options: DENY`), body `{"status":"ok"}` (`exit 0`) | **`PASS`** |
| **A2 (Allowed):** App EC2 → DB EC2 Private Path (`5432/tcp`) & Loopback Readiness | On `unicircle-app-ec2`: `timeout 5 bash -c '</dev/tcp/<EC2_DB_PRIVATE_IP>/5432' && echo open` and `curl -sS -i http://127.0.0.1:8080/health/ready` | TCP `5432` open (`exit 0`); loopback `/health/ready` returns `HTTP 200` with `"database":"ok"` | TCP `5432` printed `open` (`exit 0`); `http://127.0.0.1:8080/health/ready` returned `HTTP/1.1 200 OK` with `{"status":"ready","database":"ok"}` | **`PASS`** |
| **B1a (Blocked):** Workstation → App Public IP `:5432` | `timeout 8 bash -c '</dev/tcp/<EC2_APP_PUBLIC_IP>/5432'` | Timeout / refused (5432 not allowed in `sg-app` and not published on app host) | Timed out (`exit 124`); SYN dropped by `unicircle-sg-app` | **`PASS`** |
| **B1b (Blocked):** DB Host Has No Public IPv4 | `aws ec2 describe-instances --instance-ids i-09e81f11115a89f80 --query '...PublicIpAddress...'` | `PublicIpAddress: null` (`None`) in private subnet | `"PublicIpAddress": null`, `"PrivateIpAddress": "<EC2_DB_PRIVATE_IP>"`, `"SubnetId": "subnet-0359fa9768a4adf01"` (`exit 0`) | **`PASS`** |
| **B1c (Blocked):** Workstation → DB Private IP `:5432` | `timeout 8 bash -c '</dev/tcp/<EC2_DB_PRIVATE_IP>/5432'` | Fails / times out (private RFC1918 subnet unroutable externally) | Timed out (`exit 124`) | **`PASS`** |
| **B2 (Blocked):** SSH (`22/tcp`) from Outside `<OPERATOR_IP>/32` (Hairpin vs. Authorized Workstation) | Control (workstation inside `/32`): `timeout 8 bash -c '</dev/tcp/<EC2_APP_PUBLIC_IP>/22'`<br>Blocked (from `unicircle-app-ec2` hairpin via IGW): `timeout 8 bash -c '</dev/tcp/<EC2_APP_PUBLIC_IP>/22'` | Workstation inside `/32` succeeds (`exit 0`); app host hairpin (source IP outside `/32`) drops/times out (`exit 124`) | Workstation: `open` (`exit 0`). App host hairpin to `<EC2_APP_PUBLIC_IP>:22`: timed out (`exit 124`) | **`PASS`** |
| **B3 (Blocked, Optional):** Workstation → Internal API Port `:8080` | `timeout 8 bash -c '</dev/tcp/<EC2_APP_PUBLIC_IP>/8080'` | Timeout / refused (`unicircle-api-1` bound to `127.0.0.1:8080` and `8080/tcp` absent from `sg-app`) | Timed out (`exit 124`); `sudo docker ps` confirmed `127.0.0.1:8080->8080/tcp` | **`PASS`** |
| **SG Audit:** `unicircle-sg-app` & `unicircle-sg-db` Rules | `aws ec2 describe-security-groups --group-ids sg-082963ab805c708e3 sg-03deee7d5817190dc` | `sg-app`: `80/443` `0.0.0.0/0`, `22` `<OPERATOR_IP>/32`; `sg-db`: `5432/22` from `sg-app` only | Exact match; zero `0.0.0.0/0` SSH, zero `8080/tcp`, zero public DB rules | **`PASS`** |
| **IAM Identity:** EC2 Instance Profile (`LabRole`) | On `unicircle-app-ec2`: `aws sts get-caller-identity --query Arn --output text` | Assumed-role ARN for `LabRole` (`i-06521d3f265c044db`) | `arn:aws:sts::<AWS_ACCOUNT_ID>:assumed-role/LabRole/i-06521d3f265c044db` (`exit 0`) | **`PASS`** |
| **IAM Allowed:** S3 Bucket Access via `LabInstanceProfile` | On `unicircle-app-ec2`: `aws s3api head-bucket --bucket <S3_BUCKET_NAME>` and `aws s3 ls s3://<S3_BUCKET_NAME> --summarize \| tail -2` | Both commands succeed (`exit 0`) | `head-bucket` returned bucket metadata (`us-east-1`, `exit 0`); `s3 ls` returned `Total Objects: 0`, `Total Size: 0` (`exit 0`) | **`PASS`** |
| **IAM Denied:** Negative Probe (`iam:CreateUser`) | On `unicircle-app-ec2`: `aws iam create-user --user-name unicircle-t6-probe` | `AccessDenied` (non-zero exit; Learner Lab forbids IAM creation) | `An error occurred (AccessDenied) when calling the CreateUser operation ... because no identity-based policy allows the iam:CreateUser action` (`exit 254`) | **`PASS`** |
| **IAM Optional:** `ec2:DescribeInstances` from App EC2 | On `unicircle-app-ec2`: `aws ec2 describe-instances --instance-ids i-06521d3f265c044db` | Record observed behavior (allowed or denied under `LabRole`) | Allowed (`exit 0`); confirmed `IamInstanceProfile: arn:aws:iam::<AWS_ACCOUNT_ID>:instance-profile/LabInstanceProfile` | **`PASS`** |
| **IMDSv2 Enforcement:** Metadata Token Required | On `unicircle-app-ec2`: `curl -s -o /dev/null -w '%{http_code}' http://169.254.169.254/latest/meta-data/` (no token vs. with PUT token) | `401` without token; `200` with IMDSv2 token | Without token: `401`. With IMDSv2 token: `200` | **`PASS`** |

---

## 2. Individual Test Record (`TEST_RECORD_TEMPLATE.md` Format)

### Test Record: `T6 — Security: Network Boundary (Allowed/Blocked Paths) & IAM Allowed/Denied`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R2` (VPC/subnet/security-group isolation) and `R3` (IAM `LabInstanceProfile` least-privilege / Learner Lab boundary and IMDSv2 enforcement) against the live two-EC2 deployment. |
| **Input / Steps** | 1. **Allowed (`A1`, `A2`):** Probed `https://<APP_DOMAIN>/health` from the workstation (`--resolve` due to WSL stub negative cache); SSH'd to `unicircle-app-ec2` and tested TCP `5432` to `<EC2_DB_PRIVATE_IP>` plus loopback `http://127.0.0.1:8080/health/ready` and `sudo docker ps`.<br>2. **Blocked (`B1`–`B3`):** From workstation, probed `<EC2_APP_PUBLIC_IP>:5432`, `<EC2_DB_PRIVATE_IP>:5432`, and `<EC2_APP_PUBLIC_IP>:8080`; queried `aws ec2 describe-instances` for `i-09e81f11115a89f80` (`PublicIpAddress`); compared workstation `:22` (inside `<OPERATOR_IP>/32`) against app host hairpin `:22` to `<EC2_APP_PUBLIC_IP>` (outside `<OPERATOR_IP>/32`).<br>3. **SG Rules:** Captured `aws ec2 describe-security-groups` for `unicircle-sg-app` and `unicircle-sg-db`.<br>4. **IAM & IMDSv2 (on `unicircle-app-ec2`):** Ran `aws sts get-caller-identity`, `aws s3api head-bucket`, `aws s3 ls --summarize`, deliberate negative probe `aws iam create-user --user-name unicircle-t6-probe`, `aws ec2 describe-instances`, and IMDSv2 unauthenticated (`401`) vs. token-authenticated (`200`) `curl` checks. |
| **Expected Output** | Allowed paths succeed (`HTTP 200`, TCP `open`, `"database":"ok"`); all blocked paths fail/timeout (`exit 124`) and DB host has `PublicIpAddress: null`; SGs restrict ingress to `80/443` public + `22` `<OPERATOR_IP>/32` on `sg-app` and `5432/22` from `sg-app` only on `sg-db`; `LabRole` allows S3 bucket operations and denies `iam:CreateUser` with `AccessDenied`; IMDSv2 returns `401` without a token and `200` with a token. |
| **Actual Result** | `[measured]` All 13 checks passed as expected. `A1` returned `HTTP/2 200` (`{"status":"ok"}`); `A2` confirmed private TCP `5432` `open` and loopback `/health/ready` `HTTP/1.1 200 OK` (`{"status":"ready","database":"ok"}`); `B1a`, `B1c`, `B2` (hairpin), and `B3` all timed out (`exit 124`), while `B1b` confirmed DB `PublicIpAddress: null` and the authorized workstation `:22` succeeded (`exit 0`). On `unicircle-app-ec2`, `LabRole` succeeded on `s3api head-bucket` and `s3 ls`, received `AccessDenied` (`exit 254`) on `iam:CreateUser`, and IMDSv2 returned `401` without a token and `200` with a token. |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17` (`2026-12-17T06:58:45Z – 2026-12-17T07:00:34Z`) |
| **Evidence Ref** | [`docs/07-verification/evidence/m3/59/01-allowed-paths.txt`](./evidence/m3/59/01-allowed-paths.txt), [`02-blocked-paths.txt`](./evidence/m3/59/02-blocked-paths.txt), [`03-security-groups.txt`](./evidence/m3/59/03-security-groups.txt), [`04-iam-and-imdsv2.txt`](./evidence/m3/59/04-iam-and-imdsv2.txt) |

---

## 3. Reasoning Note: SSH Hairpin Blocking (`B2`)

When `unicircle-app-ec2` connects to its own public IPv4 (`<EC2_APP_PUBLIC_IP>:22`), VPC routing sends the packet out through the Internet Gateway (`IGW`) and back to the instance's public interface, translating the source IP to `<EC2_APP_PUBLIC_IP>`. Because `unicircle-sg-app` (`sg-082963ab805c708e3`) permits inbound `22/tcp` **only** from `<OPERATOR_IP>/32` — and `<EC2_APP_PUBLIC_IP>` is outside `<OPERATOR_IP>/32` — the stateful security group silently drops the incoming SYN packets, causing `timeout 8` to exit with `124`. By contrast, the workstation inside `<OPERATOR_IP>/32` connects on `22/tcp` immediately (`exit 0`) and completes SSH authentication. This proves that SSH ingress is strictly restricted to the authorized `/32` CIDR rather than open to `0.0.0.0/0` or arbitrary external hosts.

---

## 4. Redacted Command & Output Highlights

```text
# A1 (Workstation -> HTTPS 443)
HTTP/2 200
via: 1.1 Caddy
{"status":"ok"}

# A2 (App EC2 -> Private DB 5432 & Loopback Readiness)
$ timeout 5 bash -c '</dev/tcp/<EC2_DB_PRIVATE_IP>/5432' && echo open
open
$ curl -sS http://127.0.0.1:8080/health/ready
{"status":"ready","database":"ok"}

# B1 / B2 / B3 (Blocked Paths)
Workstation -> <EC2_APP_PUBLIC_IP>:5432       => exit 124 (timeout)
DB host i-09e81f11115a89f80 PublicIpAddress   => null
Workstation -> <EC2_DB_PRIVATE_IP>:5432       => exit 124 (timeout)
Workstation (<OPERATOR_IP>/32) -> :22         => exit 0 (open)
App EC2 hairpin -> <EC2_APP_PUBLIC_IP>:22     => exit 124 (timeout)
Workstation -> <EC2_APP_PUBLIC_IP>:8080       => exit 124 (timeout)

# IAM & IMDSv2 (on unicircle-app-ec2)
$ aws sts get-caller-identity --query Arn --output text
arn:aws:sts::<AWS_ACCOUNT_ID>:assumed-role/LabRole/i-06521d3f265c044db
$ aws s3api head-bucket --bucket unicircle-cse363-<AWS_ACCOUNT_ID>-us-east-1  => exit 0
$ aws s3 ls s3://unicircle-cse363-<AWS_ACCOUNT_ID>-us-east-1 --summarize | tail -2
Total Objects: 0
   Total Size: 0
$ aws iam create-user --user-name unicircle-t6-probe
An error occurred (AccessDenied) when calling the CreateUser operation ... (exit 254)
IMDSv2 without token => HTTP 401
IMDSv2 with token    => HTTP 200
```

---

## 5. Pre-Commit Redaction Checklist

- [x] Real domain replaced with `<APP_DOMAIN>` across all records and evidence logs
- [x] Public and private EC2 IPv4s replaced with `<EC2_APP_PUBLIC_IP>` and `<EC2_DB_PRIVATE_IP>`
- [x] Operator CIDR replaced with `<OPERATOR_IP>/32`
- [x] All 12-digit AWS Account IDs replaced with `<AWS_ACCOUNT_ID>`
- [x] Zero AWS keys, session tokens, IMDSv2 tokens, passwords, cookies, or `.pem` key contents committed
- [x] Raw capture logs kept outside Git (`/tmp/t6_59_raw/`) and pre-commit redaction grep verified `0` matches
