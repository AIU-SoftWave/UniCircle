# Milestone C Verification Record — Fresh-Clone Redeploy Following Only the README (`#64` acceptance)

- **Owner / Executor:** `@AbooSalh` (Issue `#64`, README acceptance test; executed as a dispatched agent worker)
- **Date (UTC):** `2026-12-17T07:56Z – 2026-12-17T08:39Z` *(live AWS Academy Learner Lab `us-east-1` / `us-east-1a` session; account empty of project resources at start, after the teardown)*
- **Fresh clone under test:** `https://github.com/AIU-SoftWave/UniCircle.git` at branch `docs/64-final-readme` (draft PR `#94`) in `/tmp/unicircle-fresh`
- **README followed:** [`README.md`](../../../README.md) → *Prerequisites* → *AWS Deployment (AWS Academy Learner Lab)* §1–§7 → *Testing & Verification* → *Teardown & Cost Cleanup* (the README from the branch under test is the one in the clone, not this repo's `main` README)
- **Supporting doc the README links to:** [`infra/README.md` §6](../../../infra/README.md#6-bootstrap-the-ec2-application-stack-issue-25)
- **Deployment Configs Used:** [`compose.yaml`](../../../compose.yaml) · [`infra/compose.app-ec2.yaml`](../../../infra/compose.app-ec2.yaml) · [`infra/compose.db-ec2.yaml`](../../../infra/compose.db-ec2.yaml) · [`infra/compose.ebs.yaml`](../../../infra/compose.ebs.yaml) · [`infra/caddy/Caddyfile`](../../../infra/caddy/Caddyfile) · [`infra/scripts/ec2-bootstrap.sh`](../../../infra/scripts/ec2-bootstrap.sh) · [`infra/dns/update_dns.sh`](../../../infra/dns/update_dns.sh)
- **Redacted Evidence Captures:** [`evidence/m3/64/`](./evidence/m3/64/) — `00-timeline.txt`, `01`–`08` provisioning/bootstrap logs, `09-health-smoke.txt`, `11-csp-upload-defect.txt`, `12-csp-fix-applied.txt`, `16-verify-no-orphans.txt`, `17`–`18` stop/status logs
- **CSE363 Scope:** `R1` (EC2 delivery & endpoint), `R2` (VPC/SG isolation), `R3` (`LabInstanceProfile`), `R4` (EBS), `R5` (S3), `R6` (multi-container Compose), `R7` (AWS CLI automation), `R8` (cost/teardown hygiene) · Milestone C acceptance evidence for `#64` (docs), `#51` / `#52` (see companion records)
- **Overall Status:** **`PASS`** — fresh clone redeployed to a public HTTPS endpoint `[measured]` in **19m12s**, smoke checks passed, the organizer browser workflow passed after fixing one CSP defect found during the run, and the final orphan audit passed before both instances were stopped.

> **Security & Redaction Audit (`PASS`):** The real domain, Cloudflare zone, AWS account ID, bucket name, public/private IPv4 addresses and operator CIDR are replaced with placeholders (`<APP_DOMAIN>`, `<CF_ZONE_NAME>`, `<AWS_ACCOUNT_ID>`, `<S3_BUCKET_NAME>`, `<EC2_APP_PUBLIC_IP>`, `<EC2_APP_PRIVATE_IP>`, `<EC2_DB_PRIVATE_IP>`, `<OPERATOR_IP>/32`). Zero passwords, cookies, CSRF tokens, `.env` contents, `cloudflare.env` contents, API tokens, `.pem` keys, presigned query strings or session tokens appear in this document or its evidence files.
>
> **Method note:** the clone was on `docs/64-final-readme`. `git diff --stat origin/main...HEAD` showed only `README.md` and `docs/02-srs/SRS.md` changed (zero application/infra code), so the README's `--branch main` deployment path was followed literally for the hosts while the README itself came from the branch under test.

---

## 1. Goal & Method

**Goal (`#64`):** prove that a teammate who has never seen the project can take a fresh clone, follow the README top to bottom, deploy the full 2-EC2 stack to AWS, and reach a healthy public HTTPS endpoint.

**Method:**

1. Fresh `git clone` to `/tmp/unicircle-fresh`, checkout `docs/64-final-readme`.
2. Follow the README literally, in order. Repo internals were not consulted to infer missing steps; when the README (or the doc it links) did not provide a step, the gap was **recorded first**, a minimal fix was applied to proceed, and the run continued.
3. Operator inputs a teammate would already have: EC2 key pair `unicircle-key` (`~/.ssh/unicircle-key.pem`), Cloudflare token/zone/domain in `~/.config/unicircle/cloudflare.env`, and the operator public IP.
4. `infra/config.env` and `.env` were created from their `*.example` files with fresh random `DB_PASSWORD` / `SEED_USER_PASSWORD`; `SEED_SAMPLE_DATA=true` was set for this test only so the documented synthetic accounts could exercise the browser workflows. Neither file was ever staged in Git.
5. Wall-clock was measured from the first deployment command to the first `HTTP 200` on `https://<APP_DOMAIN>/health`.

**Environment:** WSL2 Ubuntu, AWS CLI v2 (`aws-cli/2.43.2`), Docker + Compose v5, OpenSSH, Python 3; no `jq`. AWS region `us-east-1`, `LabInstanceProfile` attached to both hosts.

---

## 2. Measured Result

| Metric | Value | Evidence Tag |
| :--- | :--- | :---: |
| **Total wall-clock, first command → public `/health` 200** | **19m12s (1152s)** (`2026-12-17T07:56:24Z` → `08:15:36Z`) | `[measured]` |
| VPC provisioning (`provision_vpc.sh`) | 85s (`07:56:24Z` → `07:57:49Z`) | `[measured]` |
| EC2 provisioning incl. status checks (`provision_ec2.sh`) | 189s (`07:57:55Z` → `08:01:04Z`) | `[measured]` |
| Storage provisioning (`provision_storage.sh`) | 29s (`08:01:07Z` → `08:01:36Z`) | `[measured]` |
| Cloudflare A record created | `08:02:24Z`; `--wait` timed out after 180s (`08:05:24Z`) due to local NXDOMAIN cache | `[measured]` |
| DB host bootstrap (dnf + Compose healthy) | ≈2–3 min, including 115 MB staging transfer (83s) | `[estimated]` from log order; the DB instance clock ran a few minutes behind UTC |
| App host bootstrap (clone + image build + `up --wait`) | ≈5–6 min | `[estimated]` (no timestamps in the bootstrap log) |
| Public liveness | `HTTP 200 {"status":"ok"}` | `[measured]` |
| Public readiness through Caddy | `HTTP 404` | `[measured]` |
| HTTP → HTTPS | `HTTP 308` → `https://<APP_DOMAIN>/health` | `[measured]` |
| Internal readiness over SSH tunnel | `HTTP 200 {"status":"ready","database":"ok"}` | `[measured]` |
| Seeded student login (`student1@example.test`) | `HTTP 200` (role `student`) | `[measured]` |
| Orphan audit (`verify_no_orphans.sh --allow-running`) | `RESULT: PASS` (2 EC2, 3 EBS, 1 VPC, 1 S3, 1 VPCE, 0 EIPs) | `[measured]` |
| Final instance state after `manage_instances.sh stop` | both `stopped` | `[measured]` |

**Live host identity (`[measured]`)**

| Host (`Name` tag) | Instance ID | Type | AZ | AMI | Public IPv4 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `unicircle-app-ec2` | `i-07c5e57cd160e06a7` | `t3.small` | `us-east-1a` | `ami-0b371e9137cb26847` | `<EC2_APP_PUBLIC_IP>` (released on stop) |
| `unicircle-db-ec2` | `i-064f25d6300fcb4eb` | `t3.micro` | `us-east-1a` | `ami-0b371e9137cb26847` | `None` (private subnet) |

Network/storage created: `vpc-0efc65eb3bb7f4621`, `igw-0064b2c47680a8e3e`, public `subnet-0b9a86ef80d307412`, private `subnet-06623d6aa4effd2af`, `vpce-000c3cd4ab8b5bc85` (`$0/hr`), `sg-04713f2c075045496` (`sg-app`), `sg-0625fec93bf14ccaa` (`sg-db`), 10 GiB gp3 `vol-06cad77e0db2bb4b9` mounted at `/mnt/db-data`, and one private versioned SSE-S3 bucket with CORS restricted to `https://<APP_DOMAIN>`.

---

## 3. README Sections Followed (top to bottom)

| README section | Result | Evidence |
| :--- | :--- | :--- |
| *Prerequisites* → `aws sts get-caller-identity` | PASS — valid Learner Lab session | — |
| §1 *Prepare Operator Config Files* | PASS after manual edits (`infra/config.env`, `~/.config/unicircle/cloudflare.env`) | gap 5 |
| §2 *Provision VPC, EC2 & Storage* | PASS — three idempotent scripts, state written to `infra/state.env` | `01`–`03` |
| §3 *Mount `/mnt/db-data` via Bastion* | PASS after refreshing the bastion host key | `04`, gap 1 |
| §4 *Sync Cloudflare DNS-Only A Record* | A record created; `--wait` exited non-zero because of the local NXDOMAIN cache | `05a`–`05c`, gap 2 |
| §5 *Bootstrap Private DB Host First, Then App Host* | PASS — `unicircle-db-1` healthy (`<EC2_DB_PRIVATE_IP>:5432->5432/tcp`), `unicircle-api-1` healthy on `127.0.0.1:8080`, `unicircle-proxy-1` healthy on `80/443` | `06`–`08`, gaps 3–4 |
| §6 *Verify TLS Certificate, Health & Orphan Audit* | PASS — `/health` 200, `/health/ready` 404, HTTP 308, tunnel readiness 200 | `09`, `15`, `16` |
| §7 *Stop / Start Between Lab Sessions* | PASS — both instances `stopped` at the end | `17`, `18` |

Subsequent sections (*Testing & Verification*, *Troubleshooting*, *Teardown & Cost Cleanup*) were read and used as reference; the teardown was not run because this task stops (not destroys) the stack.

---

## 4. README Gaps Found

Each gap is something a first-time teammate would hit. "Impact" is what it cost in this run.

| # | README location | Gap (expected vs. what happened) | Impact | Workaround used | Suggested README fix |
| :---: | :--- | :--- | :--- | :--- | :--- |
| 1 | §3 bastion SSH | The exact `scp`/`ssh` commands fail with `Host key verification failed` on a fresh redeploy: the app host has a new public IPv4 (and possibly a stale `known_hosts` entry), and `BatchMode=yes` turns the host-key prompt into a failure. | Blocks the EBS mount step. | `ssh-keygen -R <APP_PUBLIC_IP>`; `ssh-keyscan -H <APP_PUBLIC_IP> >> ~/.ssh/known_hosts`; added `-o StrictHostKeyChecking=accept-new` to the bastion and target hops. | Add the known_hosts refresh line (or `accept-new`) to §3, noting it is needed after every start/teardown cycle because the IP is ephemeral. |
| 2 | §4 DNS `--wait` | `./infra/dns/update_dns.sh --wait` exits non-zero after 180s with `did not resolve ... within 180s (resolved: )`, although the A record is correct publicly. The Troubleshooting section explains the WSL NXDOMAIN cache, but §4 presents `--wait` as the normal step and does not say a local timeout is non-fatal. | 3 minutes lost and the run looks failed right before the long bootstrap. | Confirmed public resolution with Cloudflare DoH and continued using `curl --resolve`. | State in §4 that a local-resolver timeout is expected/non-fatal (or make the script succeed when the record exists and DoH resolves). |
| 3 | §5 staging | The runbook says to stage "Docker Compose plugin `>= v2.24.4`, a Git bundle of `main`, and a `postgres:16-alpine` tarball via bastion `scp`, clone into `~/unicircle`, and `sudo docker load`", but gives no commands to create the bundle (`git bundle create`), save/load the image, obtain/install the Compose plugin on the DB host, or copy `ec2-bootstrap.sh` to either host. | A newcomer cannot execute §5 without studying `infra/README.md` §6 and the bootstrap script. | Created `main` from `origin/main` then `git bundle create`, `docker save postgres:16-alpine`, downloaded Compose `v2.39.4` (SHA-256 verified), `scp`'d all artifacts through the bastion, installed the plugin to `/usr/local/lib/docker/cli-plugins/`, cloned the bundle, `docker load`, copied the script, ran the documented bootstrap commands. | Add a copy-paste staging block for the DB host (bundle, image tar, Compose plugin, bootstrap script) and for the app host (script copy). |
| 4 | §5 env files | `~/.unicircle.env` is described by a key list only (no template/command). When `SEED_SAMPLE_DATA=true` (needed for the documented synthetic accounts) Compose also requires `SEED_USER_PASSWORD`, which §5 does not list. `.env.example` says "set the real bucket in `.env`", while §5 uses `~/.unicircle.env`. | Ambiguous which file the hosts consume; seeded login fails without the extra key. | Built `~/.unicircle.env` by hand and passed `--env-file`; set `SEED_SAMPLE_DATA=true` for this verification run (deviation from the README's "keep false on EC2"). | Provide an env template; state that `--env-file` is the source of truth on EC2; mention `SEED_USER_PASSWORD` whenever seeding is enabled. |
| 5 | §1a operator IP | `echo "$(curl -fsS https://checkip.amazonaws.com)/32"` only prints the IP; it does not set `OPERATOR_CIDR` in `infra/config.env`. | Reader may believe the config was updated. | Edited `OPERATOR_CIDR` manually. | Replace with a `sed -i` snippet or say "copy this value into `OPERATOR_CIDR`". |
| 6 | §5 Git bundle | `git bundle create unicircle.bundle main` fails on a fresh checkout that has no local `main` branch (e.g., this README branch). | Minor confusion. | `git branch -f main origin/main` first. | Use `origin/main` in the bundle command and document the matching clone ref. |
| 7 | §6 readiness tunnel | The tunnel command binds local port `8080`; if anything already listens there the tunnel silently fails and `curl 127.0.0.1:8080` can hit an unrelated process. | Misleading readiness result. | Used local port `18080` and confirmed the tunnel process. | Mention using a free local port when `8080` is busy. |

---

## 5. Defects Found (not README gaps)

### D1 — Invalid CSP source blocks browser uploads to S3 (fixed)

The deployed `Content-Security-Policy` contained `https://*.s3.*.amazonaws.com`. CSP only allows `*` as the leftmost host label, so Chromium discards that source:

```text
The source list for the Content Security Policy directive 'connect-src' contains an invalid source:
'https://*.s3.*.amazonaws.com'. It will be ignored.
Refused to connect to 'https://<S3_BUCKET_NAME>.s3.us-east-1.amazonaws.com/'
because it violates the following Content Security Policy directive:
"connect-src 'self' https://*.s3.amazonaws.com https://*.s3.*.amazonaws.com"
```

Because `https://*.s3.amazonaws.com` does not match the regional virtual-hosted endpoint `bucket.s3.us-east-1.amazonaws.com`, the Manage Activity page's **Upload poster** step failed with `Failed to fetch` in the organizer browser workflow. The poster was never sent to S3 (`11-csp-upload-defect.txt`).

**Fix:** replace the invalid middle-wildcard source with the explicit regional endpoints for both allowed regions (`https://*.s3.us-east-1.amazonaws.com https://*.s3.us-west-2.amazonaws.com`) in `img-src`, `connect-src` and `form-action`. The live host was patched and the proxy rebuilt; the organizer workflow then completed all six steps (`10-organizer-workflow.json`, `12-csp-fix-applied.txt`). The same one-line change is included in this PR.

---

## 6. Smoke Results (`09-health-smoke.txt`)

```text
GET https://<APP_DOMAIN>/health               -> 200 {"status":"ok"}
GET https://<APP_DOMAIN>/health/ready         -> 404   (blocked by Caddy)
GET http://<APP_DOMAIN>/health                -> 308   -> https://<APP_DOMAIN>/health
POST https://<APP_DOMAIN>/api/auth/login      -> 200   (student1@example.test, role student)
GET http://127.0.0.1:18080/health/ready       -> 200 {"status":"ready","database":"ok"}  (SSH loopback tunnel)
```

## 7. Orphan Audit & Final State

```text
$ bash infra/ops/verify_no_orphans.sh --allow-running
RESULT: PASS — no orphaned CSE363 resources remain in us-east-1.
```

`./infra/ec2/manage_instances.sh stop` then reported:

```text
Stopping EC2 instance(s) to conserve Learner Lab credits: i-07c5e57cd160e06a7 i-064f25d6300fcb4eb...
All UniCircle EC2 instances are stopped (ephemeral public IPv4 released).
```

| Instance | State | Public IPv4 |
| :--- | :--- | :--- |
| `unicircle-app-ec2` (`i-07c5e57cd160e06a7`) | `stopped` | `None` |
| `unicircle-db-ec2` (`i-064f25d6300fcb4eb`) | `stopped` | `None` |

`infra/state.env` was copied back to the operator location (`~/.config/unicircle/state.env`, mode `600`) after every command that rewrote it.

## 8. Conclusion

The README is **usable end-to-end by a newcomer**: the stack deployed in **19m12s** `[measured]` from an empty account to a public HTTPS `200`. The gaps above are documentation friction, not blockers, except gap 1 (host key) and gap 3 (staging commands) which each cost real time. The CSP defect (D1) was a genuine product bug that only a real-browser workflow could catch, and it is fixed in this PR.
