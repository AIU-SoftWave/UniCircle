---
name: cse363-aws-ops
description: >-
  Guides safe AWS CLI v2 automation scripting (R7: 3+ ops across 2+ services),
  EC2 Learner Lab stop/start IP refresh, EBS snapshot/restore (R4/T5), and
  tested teardown checklists (R8) under AWS Academy Learner Lab constraints.
---

# CSE363 AWS Operations & Automation Skill

Use this skill when writing or running AWS CLI v2 scripts, refreshing EC2 endpoints after a 4-hour AWS Academy Learner Lab restart, running EBS backup/restore drills (R4/T5), or tearing down lab resources (R8).

> **Mandatory Guardrails:** Follow `.agents/rules/aws-learner-lab-guardrails.md` strictly:
> - Regions: `us-east-1` or `us-west-2` ONLY.
> - IAM: NEVER create IAM users/roles/policies; attach `LabInstanceProfile` (`LabRole`) to EC2.
> - Cost hygiene: ZERO NAT Gateways, ZERO paid managed clusters, ZERO idle Elastic IPs.
> - Zero credentials in scripts or Git: rely on `aws configure` / environment credentials locally and IMDSv2 (`LabInstanceProfile`) on EC2.

## 1. R7 Automation Script Standards (3+ Operations Across 2+ Services)

Every R7 AWS CLI v2 script (e.g., under `infra/scripts/` or `scripts/aws/`) MUST:
1. Start with `#!/usr/bin/env bash` and `set -euo pipefail`.
2. Pass `shellcheck` with zero warnings.
3. Validate prerequisites before mutating cloud state:
   - Confirm `aws --version` is AWS CLI v2.
   - Confirm `AWS_REGION` is strictly `us-east-1` or `us-west-2`.
   - Confirm active credentials via `aws sts get-caller-identity --output text --query Account >/dev/null` (without printing secrets).
4. Execute **at least 3 distinct operations across at least 2 AWS services** (for example: **EC2/VPC** describe/tag/snapshot + **S3** bucket create/SSE/block-public-access/upload + **CloudWatch** log group retention).
5. Tag every created resource with `Key=Project,Value=CSE363` for auditable cleanup.
6. Handle errors and existing resources safely (idempotent checks or clear non-zero exit with actionable stderr message).

## 2. Learner Lab 4-Hour Stop/Start Ephemeral IP Refresh

AWS Academy Learner Lab automatically stops running EC2 instances when a lab session expires (~4 hours). Starting the instance again assigns a **new ephemeral public IPv4**.

Never hardcode the public IP in code, Compose files, or MCP client configs. Instead, refresh it dynamically after every lab restart:

```bash
#!/usr/bin/env bash
set -euo pipefail

AWS_REGION="${AWS_REGION:-us-east-1}"
PROJECT_TAG="${PROJECT_TAG:-CSE363}"

PUBLIC_IP="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' \
  --output text)"

if [[ -z "${PUBLIC_IP}" || "${PUBLIC_IP}" == "None" ]]; then
  echo "ERROR: No running EC2 instance found with tag Project=${PROJECT_TAG} in ${AWS_REGION}." >&2
  exit 1
fi

echo "Current EC2 Public IP (${AWS_REGION}): ${PUBLIC_IP}"
```

After refreshing `PUBLIC_IP`:
1. Update your local untracked `.env` / SSH alias / client config (never commit the live IP).
2. Re-verify health endpoint (`curl -fsS http://<PUBLIC_IP>/health` or HTTPS route) and Bonus MCP endpoint if enabled.

## 3. EBS Snapshot & Restore Procedure (R4 / T5)

Follow this reproducible workflow for R4 persistence and T5 backup/restore verification:

1. **Discover Target Volume:**
   ```bash
   aws ec2 describe-volumes \
     --region "${AWS_REGION}" \
     --filters "Name=tag:Project,Values=CSE363" \
     --query 'Volumes[*].[VolumeId,Size,State,Attachments[0].InstanceId]' \
     --output table
   ```
2. **Quiesce Writes (Recommended):** Pause or gracefully stop the database container (`docker compose stop <db-service>`) or run a logical dump to the EBS volume before snapshotting to guarantee filesystem/DB consistency.
3. **Create Tagged Snapshot & Wait:**
   ```bash
   SNAP_ID="$(aws ec2 create-snapshot \
     --region "${AWS_REGION}" \
     --volume-id "${VOLUME_ID}" \
     --description "CSE363 T5 backup verification $(date -u +%Y-%m-%dT%H:%M:%SZ)" \
     --tag-specifications 'ResourceType=snapshot,Tags=[{Key=Project,Value=CSE363},{Key=Purpose,Value=T5-Backup}]' \
     --query 'SnapshotId' --output text)"
   aws ec2 wait snapshot-completed --region "${AWS_REGION}" --snapshot-ids "${SNAP_ID}"
   ```
4. **Restore & Verify Integrity:**
   - Create a new volume in the **same Availability Zone** as the EC2 instance (`aws ec2 create-volume --availability-zone "${AZ}" --snapshot-id "${SNAP_ID}" --volume-type gp3 ...`).
   - Attach the restored volume to the EC2 instance, mount it read-only or swap it into the Compose data path, restart the stack, and verify pre-backup records match byte-for-byte / query-for-query.
   - Record redacted evidence under `T5` using `.agents/skills/cse363-verification-evidence/SKILL.md`.
5. **Cleanup Temporary Test Volumes/Snapshots:** Detach and delete any temporary verification volumes immediately after `T5` completes.

## 4. Tested Teardown & Cleanup Checklist (R8 / T7 automation evidence)

Execute teardown in **reverse dependency order** and capture verification output for the `R8` cleanup checklist. The CLI audit is `T7` automation evidence; `T8` remains the operational-failure/recovery test.

1. **Terminate EC2 Instances** tagged `Project=CSE363` and wait (`aws ec2 wait instance-terminated`).
2. **Delete Unattached EBS Volumes & Snapshots** tagged `Project=CSE363` (`delete-volume`, `delete-snapshot`).
3. **Empty & Delete S3 Bucket(s)** created for the project (`aws s3 rm "s3://${BUCKET}" --recursive` then `aws s3api delete-bucket`).
4. **Delete CloudWatch Log Groups** created for the project (if any).
5. **Delete Custom VPC Networking** (if non-default VPC was created):
   - Delete Security Groups (non-default)
   - Disassociate & delete custom Route Tables
   - Delete Subnets
   - Detach & delete Internet Gateway (`detach-internet-gateway`, `delete-internet-gateway`)
   - Delete VPC (`delete-vpc`)
6. **Post-Cleanup Audit (Mandatory for the `R8` cleanup checklist; attach to `T7` CLI evidence):** Run `describe-instances`, `describe-volumes`, `describe-snapshots --owner-ids self`, `describe-vpcs`, and `s3api list-buckets` filtered for `Project=CSE363` and verify zero orphaned resources remain.
