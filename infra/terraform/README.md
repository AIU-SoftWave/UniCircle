# UniCircle Terraform (`infra/terraform/`) — Optional IaC

- **Decision:** [`ADR-003`](../../docs/04-adr/ADR-003-iac-strategy.md) (Accepted)
- **Issue:** [#36](https://github.com/AIU-SoftWave/UniCircle/issues/36) (`priority:P2-bonus`, non-blocking)
- **Status:** Verified live in Learner Lab `us-east-1` on 2026-12-16: from-scratch `plan` → `apply` (36 resources) → no drift → `destroy` with nothing left behind. Evidence: [`docs/07-verification/M2_TERRAFORM_IAC.md`](../../docs/07-verification/M2_TERRAFORM_IAC.md).

This configuration describes the same topology as the AWS CLI v2 scripts that were already run live in `#21` and `#22`. It **adds to** the R7 CLI scripts in `infra/` and does not replace them. The CLI scripts are still the Core baseline and are still used for day-2 work (stop/start, IP refresh, T5 snapshot/restore).

| Module | Mirrors | Creates |
| :--- | :--- | :--- |
| `modules/network` | `infra/vpc/provision_vpc.sh` | `unicircle-vpc` (`10.0.0.0/16`), `unicircle-igw`, `unicircle-public-subnet` / `unicircle-private-subnet` (same AZ), `rtb-public` (`0.0.0.0/0 → IGW`), `rtb-private` (**local only: no IGW, no NAT**), optional `$0/hr` `vpce-s3`, `unicircle-sg-app` (`Name=sg-app`) and `unicircle-sg-db` (`Name=sg-db`) with the same SG-to-SG rules |
| `modules/compute` | `infra/ec2/provision_ec2.sh` | `unicircle-app-ec2` (`t3.small`, public IP) and, when `enable_private_db_ec2 = true`, `unicircle-db-ec2` (`t3.micro`, no public IP). Both use `LabInstanceProfile`, IMDSv2, `cpu_credits = "standard"` and an encrypted gp3 root volume |
| `modules/storage` | `infra/storage/provision_storage.sh` | `unicircle-db-data` (10 GiB encrypted gp3, attached at `/dev/sdf` on the host that runs the database) and the private bucket `unicircle-cse363-<account>-<region>` (Block Public Access ON, Versioning ON, SSE-S3 with bucket key, `BucketOwnerEnforced`, TLS-only bucket policy, and origin-restricted CORS for `https://<app_domain>` allowing `GET`/`POST`, never `*`). See §1.1 for why the bucket is created by a script |

## 1. Learner Lab guardrails built into the code

- `aws_region` must be `us-east-1` or `us-west-2` (variable validation). A `check` block warns if the AZ is not in that region.
- No `aws_iam_*` resources. The config only refers to the existing `LabInstanceProfile` by name.
- No NAT Gateway and no Elastic IP. Instance types are limited to `t2.micro`, `t3.micro` or `t3.small`.
- `operator_cidr` must be a single `/32`. `0.0.0.0/0` is rejected.
- `app_domain` must be a bare DNS hostname (e.g., `unicircle.example.test`). Empty values, wildcards (`*`), `http://`/`https://` schemes, and bare IPv4 addresses are rejected; S3 CORS `AllowedOrigins` is locked to `https://<app_domain>`.
- No DB port is open to the internet. DB traffic is allowed only from `sg-app` to `sg-db`.
- Provider `default_tags` add `Project=CSE363` and `ManagedBy=terraform` to every resource.
- Public IPs are read from `terraform output`. They are never written in code.

### 1.1 Why the S3 bucket is created by a script

Learner Lab's service control policy denies `s3:GetBucketObjectLockConfiguration`. The `hashicorp/aws` `aws_s3_bucket` resource always reads that API after it creates a bucket, and treats `AccessDenied` as fatal, so `apply` fails. This was observed live; see the verification record §2. For that reason, only the bucket itself is created and deleted by [`modules/storage/scripts/s3_bucket.sh`](modules/storage/scripts/s3_bucket.sh), which a `terraform_data` resource runs. The script tags the bucket `ManagedBy=terraform`. On destroy it deletes all object versions and delete markers first, which matches `force_destroy`. All of the bucket's security settings are still normal Terraform resources, so drift detection on them still works. Every other bucket API works in Learner Lab; only the object-lock read is denied.

## 2. Prerequisites

1. Terraform `>= 1.6` (CI uses `1.14.3`) and **AWS CLI v2** on the same machine. The S3 bucket script needs the CLI; see §1.1.
2. An active Learner Lab session, with temporary credentials in your untracked `~/.aws/credentials` (`aws sts get-caller-identity` works).
3. An existing EC2 key pair in the region. Never commit the `.pem` file.
4. **No CLI-managed UniCircle stack in the same account and region.** Both tools use the same names. Run `./infra/teardown.sh` first, or use a fresh lab.

## 3. Usage

```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars   # gitignored
# Set key_name, operator_cidr ("$(curl -fsS https://checkip.amazonaws.com)/32"), and app_domain

terraform init
terraform fmt -check -recursive && terraform validate
terraform plan -out=tfplan        # review: no NAT, no EIP, no aws_iam_*
terraform apply tfplan
terraform output                  # app_public_ip, db_private_ip, ebs_data_volume_id, s3_bucket_name, s3_cors_allowed_origin
```

**Single-EC2 fallback:** set `enable_private_db_ec2 = false` (and `enable_s3_vpce = false` if `CreateVpcEndpoint` is blocked), then run `plan`/`apply`. The EBS data volume is then attached to `unicircle-app-ec2`.

**Host bootstrap is unchanged.** Mount the volume with `infra/storage/mount_data_volume.sh "$(terraform output -raw ebs_data_volume_id)"`, then run `infra/scripts/ec2-bootstrap.sh` with `--db-ip "$(terraform output -raw db_private_ip)"`, as described in [`infra/README.md`](../README.md) §6–7.

## 4. After a 4-hour lab reset (SSH CIDR rotation)

`infra/ec2/manage_instances.sh start` revokes the old `22/tcp` rule and adds a new one with the AWS CLI. Terraform does not know about that new rule. To keep the two tools in sync, **let Terraform change the SSH rule first**:

1. Update `operator_cidr` in `terraform.tfvars`, and set the same value as `OPERATOR_CIDR` in `infra/config.env`. If `app_domain` also changed, update `app_domain` in `terraform.tfvars` (and `APP_DOMAIN` in `infra/config.env`).
2. `terraform apply`. This replaces only `app_ssh_operator` (and updates `aws_s3_bucket_cors_configuration` if `app_domain` changed). Stopped instances are not changed.
3. `./infra/ec2/manage_instances.sh start`. It sees the CIDR is already allowed and skips the rotation.
4. `terraform apply -refresh-only`, then read the new `app_public_ip` from `terraform output`.

If the CLI rotation already ran, revoke the rule it added in the console or CLI, then run step 2. Otherwise you get an `InvalidPermission.Duplicate` error.

## 5. Teardown (R8)

```bash
terraform destroy
```

This deletes everything in reverse dependency order. Before detaching the EBS volume, it stops the host. With `s3_force_destroy = true` (the default), the bucket script deletes all S3 object versions and delete markers before deleting the bucket (synthetic data only). Afterwards, run the post-cleanup audit commands from `infra/teardown.sh`, or the [`cse363-aws-ops`](../../.agents/skills/cse363-aws-ops/SKILL.md) audit, to confirm nothing is left.

**Do not run `infra/teardown.sh` on a Terraform stack.** It finds resources by `Project=CSE363`, so it would also delete Terraform's resources and leave the state file out of date. The script now refuses to run when it finds a VPC tagged `ManagedBy=terraform`.

## 6. Verification

| Check | Command | Status |
| :--- | :--- | :--- |
| Format | `terraform fmt -check -recursive` | Passes locally and in CI |
| Static validation | `terraform init -backend=false && terraform validate` | Passes locally and in CI |
| Guardrail logic (mocked provider, no AWS) | `terraform test` | Passes locally and in CI (plan mode only, so the bucket script never runs): 2-EC2 plan (including S3 CORS origin check), single-EC2 plan, rejects a disallowed region, rejects `0.0.0.0/0` SSH, rejects a non-Learner-Lab instance type, and rejects empty, wildcard, bare IPv4, `http://`, and `https://` `app_domain` values |
| Live `plan` / `apply` in `us-east-1` | §3 | **Passed** 2026-12-16: 36 added in 89 s, then a drift plan showed `No changes` ([record](../../docs/07-verification/M2_TERRAFORM_IAC.md)) |
| Live `destroy` with nothing left behind | §5 | **Passed** 2026-12-16: 36 destroyed in 85 s, and the audit found 0 instances, VPCs, volumes, buckets, NAT gateways or EIPs |
| Single-EC2 fallback, live | §3 | Not run live (mocked test only) |

The mocked tests check configuration logic only. They are **not** evidence of a live deployment.

## 7. State hygiene

State is local and gitignored (`*.tfstate*`, `.terraform/`, `*.tfvars`). Only `terraform.tfvars.example` and `.terraform.lock.hcl` are committed. The state file is plaintext JSON, and only one operator should use it, because there is no locking. Do not put app or DB secrets in Terraform variables.
