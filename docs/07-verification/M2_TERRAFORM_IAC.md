# Verification Record — Optional Terraform IaC (Issue #36)

- **Executor:** `@AbooSalh` (Learner Lab `voclabs` session; identity redacted)
- **Date:** `2026-12-16` (`18:58`–`19:12 UTC`)
- **Linked:** [ADR-003](../04-adr/ADR-003-iac-strategy.md) · [`infra/terraform/README.md`](../../infra/terraform/README.md) · Issue #36 · PR #80
- **Tooling:** Terraform `v1.14.3`, `hashicorp/aws` `v6.75.0`, AWS CLI `2.43.2` (WSL2 Ubuntu)
- **Scope:** Optional IaC that codifies `R1`/`R2`/`R4`/`R5` and gives a clean `R8` teardown. It does **not** replace the `R7` CLI scripts or any `T1`–`T8` evidence.
- **Overall Status:** **`Passed`**. One Learner Lab API block was found and fixed (§2). After the fix, a full from-scratch `plan` → `apply` → `destroy` cycle succeeded with nothing left behind.

All outputs below are redacted: account ID is `<ACCOUNT_ID>`, IPv4 addresses are `<IPv4>`. The resource IDs belong to resources that have already been destroyed.

---

## 1. Pre-flight (read-only)

| Check | Result | Tag |
| :--- | :--- | :---: |
| `aws sts get-caller-identity` | `assumed-role/voclabs/<redacted>` in `us-east-1` | `[measured]` |
| Existing `Project=CSE363` VPC / EC2 / EBS / bucket / `unicircle-sg-*` | None (so there was no clash with a CLI-managed stack) | `[measured]` |
| NAT gateways | 0 | `[measured]` |
| Key pair | `vockey` (Learner Lab default) | `[measured]` |
| `LabInstanceProfile` | Exists | `[measured]` |

## 2. Finding — Learner Lab blocks the `aws_s3_bucket` read-back

The first `terraform apply` created the VPC, both EC2 hosts, `vpce-s3`, the EBS volume and its attachment. Then it failed on the bucket:

```text
Error: reading S3 Bucket (unicircle-cse363-<ACCOUNT_ID>-us-east-1) object lock configuration:
operation error S3: GetObjectLockConfiguration, https response error StatusCode: 403 ...
api error AccessDenied: ... is not authorized to perform: s3:GetBucketObjectLockConfiguration ...
with an explicit deny in a service control policy
```

- **Cause:** after creating any bucket, `hashicorp/aws` `aws_s3_bucket` always reads its object-lock configuration. In the standard `aws` partition, the provider treats `AccessDenied` on that call as fatal, and there is no setting to skip it (checked in the provider source, `internal/service/s3/bucket.go` at `v6.75.0`). `[measured]`
- **Scope of the block:** the other bucket read APIs were tested with the CLI. ACL, versioning, encryption, PAB, ownership, tagging, logging, policy, CORS, website, lifecycle, replication, accelerate, request-payment and location all respond normally. **Only `GetObjectLockConfiguration` is denied.** `[measured]`
- **Fix:** `modules/storage/scripts/s3_bucket.sh`, run from a `terraform_data` resource, now creates and deletes the bucket itself. On destroy it first deletes all object versions and delete markers, which gives the same result as `force_destroy`. Versioning, SSE-S3, Block Public Access, `BucketOwnerEnforced` and the TLS-only policy are still normal Terraform resources, so drift detection on them still works.
- **Recovery of the partial apply:** the stale `aws_s3_bucket` entry was removed from state. Re-applying added only the 6 storage resources. The helper reused the existing bucket and left the other 30 resources unchanged.

## 3. Live checks after apply (cycle 1)

| Check | Observed | Tag |
| :--- | :--- | :---: |
| `terraform plan -detailed-exitcode` after apply | `0`: No changes (no drift) | `[measured]` |
| `unicircle-app-ec2` | `t3.small`, `us-east-1a`, public IPv4 present, `LabInstanceProfile`, IMDSv2 `required`, hop limit `2`, `ManagedBy=terraform` | `[measured]` |
| `unicircle-db-ec2` | `t3.micro`, `us-east-1a`, **no public IPv4**, `LabInstanceProfile`, IMDSv2 `required` | `[measured]` |
| CPU credits | `standard` on both hosts | `[measured]` |
| `rtb-public` | `10.0.0.0/16 → local`, `0.0.0.0/0 → igw-…` | `[measured]` |
| `rtb-private` | `10.0.0.0/16 → local`, S3 prefix list `→ vpce-…`, **no `0.0.0.0/0`** | `[measured]` |
| `unicircle-sg-app` (`Name=sg-app`) | In: `tcp/80`, `tcp/443`, `tcp/22` (operator /32). Out: `tcp/5432`, `tcp/22` (to sg-db), `tcp/443`, `udp+tcp/53`, `udp/123` | `[measured]` |
| `unicircle-sg-db` (`Name=sg-db`) | In: `tcp/5432`, `tcp/22` (from sg-app only). Out: `tcp/443` (S3 prefix list), `udp+tcp/53` | `[measured]` |
| DB port `5432` open to any CIDR | `0` rules | `[measured]` |
| EBS data volume | `10 GiB`, `gp3`, `Encrypted: true`, `us-east-1a`, `in-use`, attached to the DB host at `/dev/sdf` | `[measured]` |
| S3 Block Public Access | All 4 `true` | `[measured]` |
| S3 Versioning / SSE / Ownership | `Enabled` / `AES256` + bucket key / `BucketOwnerEnforced` | `[measured]` |
| S3 TLS-only policy | `DenyInsecureTransport`, `Deny` when `aws:SecureTransport = false` | `[measured]` |
| S3 tags | `Project=CSE363`, `ManagedBy=terraform`, `Role=storage`, `Name=<bucket>` | `[measured]` |
| Versioning with synthetic data | Two puts and one delete gave `versions: 2`, `deleteMarkers: 1` | `[measured]` |
| Anonymous HTTPS GET of the object | `403` | `[measured]` |
| NAT gateways / `Project=CSE363` EIPs in the VPC | `0` / `0` | `[measured]` |
| `infra/teardown.sh` on the Terraform stack | Refused: `Found Terraform-managed VPC(s) (vpc-…) tagged ManagedBy=terraform. Run 'terraform destroy' …` (exit 1, nothing deleted) | `[measured]` |

**Cycle 1 destroy:** `Destroy complete! Resources: 36 destroyed.` in `95 s`. The helper deleted 2 versions and 1 delete marker, then deleted the bucket. `[measured]`

## 4. Clean from-scratch cycle (cycle 2)

| Step | Result | Tag |
| :--- | :--- | :---: |
| State before | `0` entries | `[measured]` |
| `terraform plan` (`19:07:49Z`) | `Plan: 36 to add, 0 to change, 0 to destroy.` Types: 2 `aws_instance`, 1 `aws_vpc`, 2 subnets, 2 route tables, 1 IGW, 1 `aws_vpc_endpoint`, 2 SGs + 14 SG rules, EBS volume + attachment, bucket helper + 5 bucket settings. **No `aws_iam_*`, `aws_nat_gateway` or `aws_eip`.** | `[measured]` |
| `terraform apply` | `Apply complete! Resources: 36 added, 0 changed, 0 destroyed.` in `89 s`. Helper output: `Creating private bucket unicircle-cse363-<ACCOUNT_ID>-us-east-1 …` | `[measured]` |
| Drift check | `terraform plan -detailed-exitcode` gave `0`: No changes | `[measured]` |
| Dynamic outputs | `deploy_mode = "2-ec2"`, `app_public_ip = "<IPv4>"`, `db_private_ip = "<IPv4>"`, `ebs_data_volume_id = "vol-0d67c993dc566dc03"`, `ami_id = "ami-0b371e9137cb26847"` (SSM AL2023) | `[measured]` |
| Reachability through `app_public_ip` | `tcp/22` open from the operator /32. `tcp/5432` closed/filtered | `[measured]` |
| `terraform destroy` | `Destroy complete! Resources: 36 destroyed.` in `85 s`. State after: `0` entries | `[measured]` |

## 5. Post-destroy audit (`2026-12-16T19:11:48Z`, `us-east-1`)

```text
Instances (Project=CSE363, not terminated): 0
VPCs (Project=CSE363):                      0
Subnets (Project=CSE363):                   0
Security groups (unicircle-sg-*):           0
Internet gateways (Project=CSE363):         0
VPC endpoints (Project=CSE363, live):       0
EBS volumes (Project=CSE363):               0
S3 buckets (unicircle-cse363-*):            0
NAT gateways (available/pending):           0
Elastic IPs tagged Project=CSE363:          0
Elastic IPs in account (pre-existing):      1   # Project=Aspirra, attached to its own instance; not part of UniCircle
```

## 6. Not covered by this record

- The single-EC2 fallback (`enable_private_db_ec2 = false`) was checked only by the offline mocked `terraform test`, not live.
- The 4-hour SSH CIDR rotation flow (README §4) and a Terraform-managed host bootstrap (`ec2-bootstrap.sh`) were not run live.
- Costs are `[estimated]` to be negligible: two `t3` hosts, a 10 GiB gp3 volume and a bucket with a few bytes, for about 14 minutes in total.
