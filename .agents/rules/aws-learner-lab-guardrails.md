---
name: aws-learner-lab-guardrails
description: Enforces AWS Academy Learner Lab constraints across all AWS CLI scripts, IaC configs, architecture docs, and runbooks.
applies_to:
  - "infra/**"
  - "scripts/**"
  - "docs/**"
  - "**/*.sh"
---

# Rule: AWS Academy Learner Lab Guardrails

All AWS provisioning, operational scripts, and architecture designs MUST strictly obey AWS Academy Learner Lab boundaries:

1. **Allowed Regions Only (`us-east-1` / `us-west-2`):**
   - Default to `us-east-1` (overrideable only to `us-west-2` via `AWS_REGION`).
   - Reject or warn on any other region in CLI scripts.

2. **Zero IAM Creation — Use `LabInstanceProfile` Exclusively:**
   - NEVER call `aws iam create-user`, `aws iam create-role`, `aws iam create-policy`, `aws iam attach-role-policy`, or `aws iam create-instance-profile`.
   - Always attach the existing Learner Lab instance profile (`LabInstanceProfile` backed by `LabRole`) to EC2 instances that require S3, CloudWatch, or other AWS API access.
   - Never inject static `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` into EC2 containers when `LabInstanceProfile` (IMDSv2) can supply temporary credentials automatically.

3. **Forbidden Paid / Credit-Draining Services:**
   - NEVER provision AWS NAT Gateways (`create-nat-gateway`), EKS clusters, Multi-AZ RDS instances, ElastiCache clusters, AWS WAF/Shield Advanced, or unassociated Elastic IPs.
   - Stay within Learner Lab low-cost primitives: VPC, Internet Gateway, Route Tables, Subnets, Security Groups, EC2 (`t2.micro`/`t3.micro`/`t3.small`), EBS (`gp3`), S3, and CloudWatch Logs/Metrics with short retention.

4. **4-Hour Session Stop/Start & Ephemeral Public IPv4:**
   - AWS Academy Learner Lab automatically stops instances when the ~4-hour lab session ends, assigning a **new ephemeral public IPv4** on restart.
   - NEVER hardcode EC2 public IPv4 addresses in source code, Compose files, MCP client templates, or committed configs.
   - Always discover the current EC2 public IP dynamically via AWS CLI (`aws ec2 describe-instances`) and refresh environment/client configuration via a repeatable runbook or script.

5. **Mandatory Tagging & Tested Cleanup (R8):**
   - Tag every created AWS resource with at least `Project=CSE363` and `ManagedBy=cli` (or the chosen IaC tool approved by ADR) so cleanup scripts can discover and audit all resources cleanly.
   - Every provisioning script MUST have a corresponding tested teardown procedure verifying zero remaining billable resources.
