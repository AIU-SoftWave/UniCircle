# Preliminary AWS Cost Estimate & Learner Lab Risk Table

- **Issue:** [#6](https://github.com/AIU-SoftWave/UniCircle/issues/6) (`req:R8-ops-cost`)
- **Owner:** `@muhammedhanii` (Area 5: Automation & Cost)
- **Status:** M1 planning estimate, priced on 2026-12-05 in USD. Recalculate after the sizing and deployment ADRs.

All costs below are `[estimated]`, before tax and without applying credits or Free Tier discounts. Check actual consumption in the Learner Lab budget panel after deployment.

## 1. Assumptions

| Item | Planning assumption |
| :--- | :--- |
| Region | Deploy once in `us-east-1` (primary) or `us-west-2` (alternative). Keep both hosts in the same Availability Zone, as shown in the [initial architecture](../05-diagrams/architecture-initial.png). |
| App host | One On-Demand Linux `t3.small`, one 8 GiB gp3 root volume and one auto-assigned public IPv4 address while running. |
| DB host | One On-Demand Linux `t3.micro`, one 8 GiB gp3 root volume and one 10 GiB gp3 data volume mounted at `/mnt/db-data`. Private subnet, no public IPv4. |
| Compute | 20 equivalent 4-hour Learner Lab sessions, or 80 instance-hours per host. T3 Standard credit mode. |
| Retention | 1.5 billing months as a planning allowance. EBS volumes stay provisioned between sessions, and snapshot blocks and S3 objects accrue charges while retained. Tear down after grading. This allowance can extend beyond the M3 date in the README. |
| Snapshots | Standard tier for the 10 GiB DB data disk. Calculator model uses a 10 GiB initial snapshot, monthly frequency and 1 GiB changed per snapshot. Actual charges depend on stored blocks and retention. Delete the temporary T5 restored volume and test snapshot after verification. |
| S3 | One private, versioned S3 Standard bucket in the deployment region. Average 1 GB total including retained versions and any staged image archive. About 5,000 PUT/LIST-class and 50,000 GET-class requests over the period. |

The topology follows [Proposal §4.1](../00-proposal/PROPOSAL.md#41-containerized-deployment-plan-docker--compose). The instance and volume sizes are provisional. The estimate assumes same-AZ app-to-DB traffic and same-region S3 access. Internet egress, a paid DNS service or domain, extra AMI snapshots and temporary restore-volume time are outside the subtotal. Reprice if the selected deployment or traffic needs them.

## 2. AWS Pricing Calculator

[Open the shared AWS Pricing Calculator estimate](https://calculator.aws/#/estimate?id=595c78aacc21b19c0715d2a3e00fc427e34761ce).

| Calculator line item | Monthly input | us-east-1 | us-west-2 |
| :--- | :--- | ---: | ---: |
| App EC2 | 1 Linux `t3.small` × 53.333333 hours at $0.0208/h | $1.11 | $1.11 |
| DB EC2 | 1 Linux `t3.micro` × 53.333333 hours at $0.0104/h | $0.55 | $0.55 |
| gp3 root storage | 2 × 8 GiB for 730 hours at $0.08/GiB-month | $1.28 | $1.28 |
| gp3 DB storage + standard snapshots | 10 GiB provisioned for 730 hours + snapshots per §1 at $0.05 per GB-month of stored blocks | $1.33 | $1.33 |
| S3 Standard | 1 GB at $0.023/GB-month, 3,333 PUT/LIST-class at $0.005/1,000 and 33,333 GET-class at $0.0004/1,000 | $0.05 | $0.05 |
| **Calculator subtotal per region** | **EC2 + EBS + S3** | **$4.32** | **$4.32** |

The link displays **$8.64/month** because it sums two alternative deployments. Use only the deployment region's $4.32/month for planning. The monthly compute and S3 request inputs spread the project-period usage over 1.5 months. The VPC Calculator prices an in-use IPv4 address for 730 hours by default. The project adds IPv4 separately at $0.005 per running hour.

## 3. Project-period cost

| Cost item | 2-EC2 design | Single-EC2 fallback |
| :--- | ---: | ---: |
| EC2 compute for 80 hours per host | $2.4960 | $1.6640 |
| One public IPv4 for 80 hours | $0.4000 | $0.4000 |
| gp3 volumes for 1.5 months (26 GiB / 18 GiB) | $3.1200 | $2.1600 |
| Standard snapshot allowance for 1.5 months | $0.7875 | $0.7875 |
| S3 storage and requests over 1.5 months | ~$0.0795 | ~$0.0795 |
| **Total in either region, rounded after summing** | **$6.88** | **$5.09** |

The 2-EC2 design costs **$0.1448 per four-hour session** for runtime and IPv4, or about **$0.15** for planning. The single-EC2 runtime and IPv4 cost **$0.1032 per session**. The fallback keeps the DB on an internal Compose network and retains the dedicated gp3 data volume, snapshots and S3. The fallback is derived by removing the DB instance and its 8 GiB root volume from the main estimate.

EBS volumes and snapshots together account for about **$3.91** of the 2-EC2 estimate. Stopping hosts saves runtime and auto-assigned IPv4 charges while EBS persists. Optional CloudWatch Logs ingestion, if selected by the observability ADR, adds about **$0.25** at 0.5 GB before any log storage, queries or other CloudWatch usage.

## 4. Hidden-charge guardrails

Run these read-only checks for the deployment region and audit both allowed regions at final teardown. Set `AWS_REGION` explicitly. For EC2 queries, pass `--region "$AWS_REGION"`. An API error leaves the check unverified.

| Hidden charge | Guardrail | Check |
| :--- | :--- | :--- |
| NAT Gateway | Provision none. A zonal NAT gateway costs $0.045/h ($32.85 per 730 hours) plus $0.045/GB processed. A public NAT gateway also incurs its public IPv4 charge. For the private DB image, use the free S3 gateway endpoint if allowed by the lab, or the pre-built AMI option in §4.1 of the proposal. | `aws ec2 describe-nat-gateways --filter Name=state,Values=pending,available,deleting` |
| Elastic IP | Allocate none. An idle Elastic IP costs $0.005/h ($3.65 per 730 hours). The app uses the auto-assigned IPv4 already budgeted above. | `aws ec2 describe-addresses` |
| Unattached gp3 volumes | Tag project resources with `Project=CSE363` and the approved `ManagedBy` value. Delete temporary restore volumes after T5. At teardown, terminate the project instances and wait, then delete remaining project volumes after confirming their tags and state. | `aws ec2 describe-volumes --filters Name=tag:Project,Values=CSE363 Name=status,Values=available` |
| Retained snapshots and AMI backing snapshots | Track retained project snapshots and any AMI dependencies. Remove temporary snapshots after T5 and remaining project backups after grading at final teardown. | `aws ec2 describe-snapshots --owner-ids self --filters Name=tag:Project,Values=CSE363` |
| T3 Unlimited surplus credits | Set `CpuCredits=standard` when launching both T3 instances. Check performance with the chosen sizes during the lab. | `aws ec2 describe-instance-credit-specifications --instance-ids "$APP_INSTANCE_ID" "$DB_INSTANCE_ID"` (app only for fallback) |
| Old S3 versions | Include noncurrent versions in the storage budget. Empty every version and delete marker before deleting the project bucket at teardown. | `aws s3api list-object-versions --bucket "$PROJECT_BUCKET" --region "$AWS_REGION"` |

## 5. Learner Lab operational risks

| Risk | Mitigation |
| :--- | :--- |
| **Four-hour session ends and EC2 stops.** The app becomes unavailable. | Start the next lab session and confirm each required host is running. Wait for EC2 status checks, then run `docker compose up -d` if needed, check `docker compose ps`, and verify app health. Use `restart: unless-stopped` and confirm the DB volume is mounted before starting its container. |
| **App public IPv4 changes on stop/start.** Existing DNS, SSH and client configuration may be stale. | Rediscover the running app host by its project and app-host tags after every restart. Update the untracked local settings and the app domain's DNS record, then verify HTTPS using the domain and verify MCP if enabled. Keep live IPs out of Git. |
| **Temporary CLI credentials expire.** An AWS CLI operation may fail mid-session. | Refresh credentials from AWS Details in the local untracked configuration and verify the session with STS before running lab operations. On EC2, use the provided `LabInstanceProfile` via IMDSv2. |
| **Budget data lags or the account exhausts its budget.** The lab may become unavailable. | Check the Vocareum budget panel each session and allow for reporting delay. Stop compute after work and delete leftover billable resources after grading. |
| **T5 restore volume is created in the wrong AZ.** The volume cannot attach to the target host. | Read the target instance's current Availability Zone from EC2 before creating the restore volume. |
| **Private DB provisioning is blocked by Learner Lab constraints.** The two-host demo may be unavailable. | Verify limits and endpoint availability early. Use the proposal's single-EC2 fallback if the private host cannot be provisioned. |

Example IP refresh for the app tag in the architecture. Keep that tag consistent at launch and require exactly one nonempty IPv4 before updating any client or DNS settings.

```bash
aws ec2 describe-instances --region "$AWS_REGION" \
  --filters 'Name=tag:Project,Values=CSE363' \
            'Name=tag:Name,Values=unicircle-app-ec2' \
            'Name=instance-state-name,Values=running' \
  --query 'Reservations[].Instances[].PublicIpAddress' --output text
```

At deployment, record the actual instance-hours, volume and snapshot retention, S3 usage and lab spend as `[measured]` when evidence is available. AWS CLI checks above are planned procedures for the live lab.

## Sources

- [AWS Pricing Calculator share documentation](https://docs.aws.amazon.com/pricing-calculator/latest/userguide/save-share-estimate.html)
- [Amazon EC2 On-Demand pricing](https://aws.amazon.com/ec2/pricing/on-demand/) and [EC2 public/private IP lifecycle](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/using-instance-addressing.html)
- [Amazon EBS pricing](https://aws.amazon.com/ebs/pricing/) and [incremental snapshots](https://docs.aws.amazon.com/ebs/latest/userguide/how_snapshots_work.html)
- [Amazon S3 pricing](https://aws.amazon.com/s3/pricing/)
- [Amazon VPC pricing](https://aws.amazon.com/vpc/pricing/)
- [Amazon CloudWatch pricing](https://aws.amazon.com/cloudwatch/pricing/)
- [UniCircle Learner Lab guardrails](../../.agents/rules/aws-learner-lab-guardrails.md)
