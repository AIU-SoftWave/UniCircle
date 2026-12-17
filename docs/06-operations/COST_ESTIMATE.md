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

---

## 6. M3 Final Estimate — us-east-1 (read 2026-12-17)

> **Status:** M3 final estimate using the resources provisioned by the repository. Sections 1–5 are retained unchanged as the M1 planning record. The estimate itself was prepared without AWS or Cloudflare API/CLI calls; the live teardown was executed on 2026-12-17 and passed the strict zero-orphan audit (§6.5).

### 6.1 Scope, pricing basis and evidence tags

- `[source]` = official public unit price read on **2026-12-17** from the URL in §6.6 (source IDs `S1`–`S7`).
- `[estimated]` = modeled usage quantity or derived amount with the reason/assumption stated inline. Treat every total as an estimate until the Learner Lab bill is observed; use `[measured]` only for a real logged run.
- Billing basis: **us-east-1 (N. Virginia)**, On-Demand Linux, USD, before tax, without credits, Savings Plans, Spot, or Free Tier credit application. One billing month is modeled as **730 h** (`[estimated]` standard 30.42-day month; used for every `/month` value).
- Provisioned topology ([`infra/config.env.example`](../../infra/config.env.example), [`provision_ec2.sh`](../../infra/ec2/provision_ec2.sh), [`provision_vpc.sh`](../../infra/vpc/provision_vpc.sh), [`provision_storage.sh`](../../infra/storage/provision_storage.sh), [`infra/terraform/main.tf`](../../infra/terraform/main.tf)):
  - **App host:** 1 × Linux `t3.small`, `CpuCredits=standard`, 8 GiB gp3 root volume (`DeleteOnTermination=true`), and one auto-assigned in-use public IPv4 while running.
  - **DB host:** 1 × Linux `t3.micro`, `CpuCredits=standard`, 8 GiB gp3 root volume (`DeleteOnTermination=true`), no public IPv4, plus one 10 GiB encrypted gp3 data volume at `/mnt/db-data`. Both subnets and both hosts are in the same Availability Zone, so app↔DB traffic is not cross-AZ.
  - **EBS snapshot (T5):** one 10 GiB `unicircle-t5-snapshot` retained for 4 h (`[estimated]` drill duration) and deleted by `ebs_snapshot_restore.sh cleanup`.
  - **S3:** one private, versioned S3 Standard bucket; average **1 GiB** stored including noncurrent versions and **5,000 PUT/LIST-class + 50,000 GET-class requests** per modeled period (`[estimated]` synthetic project usage).
  - **Data transfer out:** **1 GB/month** modeled, inside the global 100 GB/month free allowance (`[estimated]` small app traffic).
  - **Observability/DNS:** no CloudWatch log groups, dashboards, alarms, or custom metrics are provisioned by the repository; DNS is the Cloudflare DNS-only Free plan outside AWS (ADR-006, merged in PR #95). No Elastic IP, NAT Gateway, Load Balancer, or Route 53 hosted zone is provisioned.

### 6.2 Sourced us-east-1 cost table

- **24×7 monthly cost** = scenario (b): both instances running 730 h, volumes retained 730 h.
- **Learner Lab session cost** = scenario (a): 15 sessions × 4 h = 60 running hours per host (`[estimated]`), stopped between sessions; EBS volumes and S3 bucket retained for 1.5 billing months = 1,095 h (`[estimated]`). Table values are the total over those 15 sessions; per-session derived costs are in formula 15.

| Resource | Size / qty | Unit price (us-east-1, read 2026-12-17) | Hours / GB-month assumption | 24×7 monthly cost (scenario b) | Learner Lab session cost — scenario (a), 15 sessions total |
| :--- | :--- | :--- | :--- | ---: | ---: |
| EC2 app host | 1 × Linux `t3.small`, `CpuCredits=standard` | $0.0208/h `[source]` S1 | 730 h/month; 60 h project (`[estimated]`) | $15.1840 | $1.2480 |
| EC2 DB host | 1 × Linux `t3.micro`, `CpuCredits=standard` | $0.0104/h `[source]` S1 | 730 h/month; 60 h project (`[estimated]`) | $7.5920 | $0.6240 |
| EBS gp3 root volumes | 2 × 8 GiB = 16 GiB | $0.08/GB-month `[source]` S2 | 730 h/month; 1.5 months project (`[estimated]` retention) | $1.2800 | $1.9200 |
| EBS gp3 data volume | 1 × 10 GiB at `/mnt/db-data` | $0.08/GB-month `[source]` S2 | 730 h/month; 1.5 months project (`[estimated]` retention) | $0.8000 | $1.2000 |
| EBS snapshot (T5) | 10 GiB `unicircle-t5-snapshot` | $0.05/GB-month `[source]` S2 | 4 h then deleted, both scenarios (`[estimated]` drill duration) | $0.0027 | $0.0027 |
| S3 Standard storage + requests | 1 GiB average versioned bucket; 5,000 PUT/LIST + 50,000 GET | $0.023/GB-month; $0.005/1,000 PUT/LIST; $0.0004/1,000 GET `[source]` S3 | 730 h/month (1 GiB-month); 1.5 GB-month project; same request total per period (`[estimated]`) | $0.0680 | $0.0795 |
| Public IPv4 | 1 × in-use address on app host; 0 on DB host | $0.005/h `[source]` S4 | 730 h/month; 60 h project (`[estimated]` while running) | $3.6500 | $0.3000 |
| Data transfer out to internet | 1 GB/month modeled | $0.00 within global 100 GB/month free allowance `[source]` S1/S3 | 730 h/month; 1.5 months project (1 GB/month) (`[estimated]`) | $0.0000 | $0.0000 |
| S3 gateway VPC endpoint | 1 × S3 gateway endpoint | $0.00, no additional charge `[source]` S5 | 730 h/month; 1.5 months project (`[estimated]`) | $0.0000 | $0.0000 |
| CloudWatch basic metrics | Default EC2 basic monitoring metrics | $0.00 for Basic Monitoring Metrics `[source]` S6 | 730 h/month; 60 h project (`[estimated]`) | $0.0000 | $0.0000 |
| Cloudflare DNS | Free plan, DNS-only A record, outside AWS | $0.00/month `[source]` S7 | 730 h/month; 1.5 months project (`[estimated]`) | $0.0000 | $0.0000 |
| **Total (sum of rows, `[estimated]`)** | | | | **$28.5767 → $28.58** | **$5.3742 → $5.37** |

**Formulas for every computed number** (derived amounts are `[estimated]`; unit prices are `[source]` S1–S7):

1. Billing month: `730 h = 1 month` (`[estimated]`); project retention: `1.5 × 730 h = 1,095 h` (`[estimated]`).
2. Scenario (a) running hours: `15 sessions × 4 h/session = 60 h` (`[estimated]`); scenario (b): `730 h` (`[estimated]`).
3. App EC2: `730 h × $0.0208/h = $15.1840` (b); `60 h × $0.0208/h = $1.2480` (a).
4. DB EC2: `730 h × $0.0104/h = $7.5920` (b); `60 h × $0.0104/h = $0.6240` (a).
5. Root gp3: `16 GiB × $0.08/GiB-month = $1.2800` (b); `16 GiB × 1.5 months × $0.08/GiB-month = $1.9200` (a).
6. Data gp3: `10 GiB × $0.08/GiB-month = $0.8000` (b); `10 GiB × 1.5 months × $0.08/GiB-month = $1.2000` (a).
7. T5 snapshot: `10 GiB × $0.05/GiB-month × (4 h / 730 h) = $0.0027397… → $0.0027` (both scenarios; rounded to 4 decimals in the table).
8. S3 storage: `1 GiB × $0.023/GiB-month = $0.0230` (b); `1 GiB × 1.5 months × $0.023/GiB-month = $0.0345` (a).
9. S3 requests: `(5,000 / 1,000) × $0.005 = $0.0250` PUT/LIST-class + `(50,000 / 1,000) × $0.0004 = $0.0200` GET-class = `$0.0450` (both scenarios). S3 total: `$0.0230 + $0.0450 = $0.0680` (b); `$0.0345 + $0.0450 = $0.0795` (a).
10. Public IPv4: `730 h × $0.005/h = $3.6500` (b); `60 h × $0.005/h = $0.3000` (a). DB has no public IPv4: `0 h × $0.005/h = $0.0000`.
11. Data transfer out: `1 GB/month ≤ 100 GB/month free allowance` → `1 GB × $0.00/GB = $0.0000`; project `1.5 months × 1 GB/month = 1.5 GB` remains inside the monthly allowance.
12. Gateway endpoint: `1 endpoint × $0.00 = $0.0000`; CloudWatch basic metrics: `default basic metrics × $0.00 = $0.0000`; Cloudflare Free: `$0.00/month × 1 = $0.0000`.
13. Scenario (a) total: `$1.2480 + $0.6240 + $1.9200 + $1.2000 + $0.0027 + $0.0795 + $0.3000 = $5.3742` (unrounded sum `$5.3742397…`), rounded to **$5.37**.
14. Scenario (b) total: `$15.1840 + $7.5920 + $1.2800 + $0.8000 + $0.0027 + $0.0680 + $3.6500 = $28.5767` (unrounded sum `$28.5767397…`), rounded to **$28.58**.
15. Per 4-hour session (runtime + public IPv4 only): `($0.0208/h + $0.0104/h + $0.005/h) × 4 h = $0.0362/h × 4 h = $0.1448/session`; over 15 sessions: `$0.1448 × 15 = $2.1720` (matches `$1.2480 + $0.6240 + $0.3000`). All-in scenario (a) average per session including retained storage: `$5.3742397… / 15 = $0.3582826… → $0.3583/session` (`[estimated]` derived).

### 6.3 Scenario totals and Learner Lab budget share

| Scenario | Usage assumption | Total | Share of `<= $10.00` budget | Share of `~$7` ADR target | Budget status |
| :--- | :--- | ---: | ---: | ---: | :--- |
| (a) Learner Lab project usage | 15 sessions × 4 h = 60 h per host; stopped between; EBS/S3 retained 1.5 months | **$5.37** (`$5.3742` unrounded) | `$5.3742 / $10.00 = 53.7%` (`[estimated]`) | `$5.3742 / $7.00 = 76.8%` (`[estimated]`) | Within both; leaves `$10.00 − $5.3742 = $4.6258 → $4.63` of the `$10.00` ceiling (`[estimated]` derived) |
| (b) 24×7 for one month | Both hosts running 730 h; EBS retained 730 h | **$28.58** (`$28.5767` unrounded) | `$28.5767 / $10.00 = 285.8%` (`[estimated]`) | `$28.5767 / $7.00 = 408.2%` (`[estimated]`) | Exceeds the project budget; not the intended Learner Lab operating mode |

Budget references: `<= $10.00` project budget in [BRD BO-03](../01-brd/BRD.md) and [SRS NFR-08](../02-srs/SRS.md); `~$7` planning expectation in [ADR-001](../04-adr/ADR-001-compute-ec2-vs-managed.md) and [ADR-002](../04-adr/ADR-002-storage-ebs-vs-s3.md). The earlier sections of this file had no dollar budget line, so these repository figures are used for the share calculation. Stopping both instances between sessions is the main cost control: while stopped, only retained storage accrues — gp3 volumes cost `(16 + 10) GiB × $0.08/GiB-month = $2.08/month` (`[estimated]` derived), plus small S3/snapshot storage — while compute and the in-use public IPv4 charge stop.

### 6.4 Hidden charges and avoidance

| Hidden charge | Why it appears / rate | Avoidance and check |
| :--- | :--- | :--- |
| Idle Elastic IPs | Idle public IPv4/Elastic IP costs `$0.005/h` `[source]` S4 = `730 h × $0.005/h = $3.65/month` (`[estimated]` derived). | Allocate **no** Elastic IP (Learner Lab guardrails ban unassociated EIPs). The app uses an auto-assigned public IPv4; DNS follows it via `update_dns.sh` (PR #95). Check: `aws ec2 describe-addresses --region "$AWS_REGION"` (read-only, `PENDING` live). |
| Public IPv4 on running/stopped instances | In-use public IPv4 costs `$0.005/h` `[source]` S4. Scenario (a) `60 h × $0.005/h = $0.30`; scenario (b) `730 h × $0.005/h = $3.65` (`[estimated]` derived). | Only the app host has a public IPv4 while running; the DB host has none. Stopping an EC2 instance releases its auto-assigned public IPv4, so a stopped instance does not accrue this charge. Keep DB private and never attach an Elastic IP. |
| Leftover snapshots/volumes after T5 | Snapshot storage `$0.05/GiB-month` and unattached gp3 `$0.08/GiB-month` `[source]` S2. A forgotten 10 GiB snapshot costs `10 × $0.05 = $0.50/month`; a 10 GiB restore volume costs `10 × $0.08 = $0.80/month` (`[estimated]` derived). | Always run `./infra/ops/ebs_snapshot_restore.sh cleanup` after the T5 drill (idempotent; deletes `unicircle-t5-restore` and `unicircle-t5-snapshot`, clears `T5_*` state). `verify_no_orphans.sh --allow-running` treats any `unicircle-t5-*` leftover as an orphan. |
| NAT Gateway (banned) | NAT Gateway costs `$0.045/h` + `$0.045/GB` processed `[source]` S4, plus its public IPv4 charge. Base hourly alone: `730 h × $0.045/h = $32.85/month` (`[estimated]` derived), before data processing. | Provision **none** (no NAT Gateway in the VPC or Terraform configs; violates Learner Lab guardrails). Keep the DB in the private subnet with no internet route and use the free S3 gateway endpoint. Check: `aws ec2 describe-nat-gateways --filter Name=state,Values=pending,available,deleting --region "$AWS_REGION"`. |
| S3 noncurrent versions | Versioning keeps every old object version and delete marker, billed as S3 Standard at `$0.023/GB-month` `[source]` S3. | The cost model assumes a 1 GiB average including noncurrent versions. Avoid large/version-churned uploads in the lab; teardown (`storage/teardown_storage.sh`) deletes all versions and delete markers before deleting the bucket. Check: `aws s3api list-object-versions --bucket "$PROJECT_BUCKET" --region "$AWS_REGION"`. |
| Unattached volumes after teardown | gp3 storage costs `$0.08/GiB-month` even when `available`/unattached `[source]` S2. A leftover 10 GiB data volume is `$0.80/month` (`[estimated]` derived). | Root volumes use `DeleteOnTermination=true`; `teardown.sh` deletes the data volume after terminating instances; strict `verify_no_orphans.sh` fails if any project volume remains. Check the strict audit exits `0`. |
| CloudWatch log retention | No log groups are created by the repo; Basic Monitoring Metrics are free `[source]` S6. If log groups are added, Logs ingestion is `$0.50/GB` and archived storage `$0.03/GB-month` `[source]` S6, and an unset retention policy keeps data forever. | Keep the lab on default basic EC2 metrics and the existing container/health logs; do not enable CloudWatch Logs shipping unless required. If enabled, set a bounded retention (for example 7 days) and delete log groups at teardown. Check: `aws logs describe-log-groups --region "$AWS_REGION"`. |
| Cross-AZ traffic | Data transferred between Availability Zones in the same Region costs `$0.01/GB` in each direction `[source]` S1; repeated app↔DB or container chatter can add up. | The VPC config places public and private subnets and both hosts in the same single AZ, so app↔DB traffic stays in-AZ; no cross-AZ replicas or managed multi-AZ services. Check instance AZs with `aws ec2 describe-instances --query 'Reservations[].Instances[].[InstanceId,Placement.AvailabilityZone]' --region "$AWS_REGION"` (`PENDING` live). |
| Forgetting to stop instances (Learner Lab auto-stop) | If left running 24×7, scenario (b) is **$28.58/month**, `$28.5767 / $5.3742 ≈ 5.3×` scenario (a) **$5.37** (`[estimated]` derived). Learner Lab auto-stops at the ~4 h session limit, but relying on it can consume the `$10.00` budget. | Stop both hosts at the end of every session; verify `aws ec2 describe-instances --filters Name=tag:Project,Values=CSE363 Name=instance-state-name,Values=running --region "$AWS_REGION"` returns none. EBS persists across stop/start (`$2.08/month` for 26 GiB) so data is not lost. |
| `t3.small` app host extra cost | `t3.small` is `$0.0208/h` vs `t3.micro` `$0.0104/h` `[source]` S1; the delta is `$0.0104/h` = `$0.6240` over 60 project hours or `$7.5920/month` at 730 h (`[estimated]` derived). | The app host is intentionally `t3.small` for Caddy + API + app containers; keep `CpuCredits=standard` to avoid T3 Unlimited surplus-credit charges, monitor CPU/credit metrics, and do not upsize to a larger instance type without an ADR and measured need. |

### 6.5 Ordered cleanup checklist and executed teardown evidence

**Live execution (2026-12-17, AWS Academy Learner Lab `us-east-1` + Cloudflare DNS):** Executed in full after Milestone C `T1`–`T8` verification completed; strict zero-orphan audit passed (`RESULT: PASS`, exit `0`). See redacted raw captures under [`docs/07-verification/evidence/m3/62/`](../07-verification/evidence/m3/62/).

Run in this order at final teardown for the CLI-provisioned stack:

1. **Pre-teardown audit (live stack):** `./infra/ops/verify_no_orphans.sh --allow-running` — expects the live instances, data volume, bucket, and VPC to be allowed while failing on T5 leftovers or Elastic IPs; exit `0` confirms no drill leftovers before cleanup.
2. **Remove T5 drill resources:** `./infra/ops/ebs_snapshot_restore.sh cleanup` — idempotently detaches/deletes `unicircle-t5-restore`, deletes `unicircle-t5-snapshot`, and clears `T5_*` keys from `infra/state.env` (so no snapshot or restore volume keeps billing after the stack is gone).
3. **Delete DNS record:** `./infra/dns/update_dns.sh --delete` — deletes the Cloudflare DNS-only `A` record for `APP_DOMAIN` using the out-of-Git `CF_*` config. Run it before terminating the instance so DNS does not point at a released IP; if Cloudflare is not configured, record the skip reason.
4. **Tear down the AWS stack in reverse dependency order:** `./infra/teardown.sh` — interactive confirmation requires typing `teardown` (`--yes` only for scripted runs). It terminates project EC2 instances, deletes the S3 bucket with all versions/delete markers and the EBS data volume via [`teardown_storage.sh`](../../infra/storage/teardown_storage.sh), then deletes VPC endpoints, security groups, route tables, subnets, IGW, and the VPC, removes `infra/state.env`, and prints its post-cleanup audit. For a Terraform-managed stack (`ManagedBy=terraform`) the script refuses by design (ADR-003); run `terraform destroy` in `infra/terraform` instead.
5. **Strict post-teardown audit (must pass):** `./infra/ops/verify_no_orphans.sh` — must print `RESULT: PASS` and exit `0` (no `Project=CSE363` instances, volumes, snapshots, Elastic IPs, ENIs, VPC, buckets, or VPC endpoints). Set `AWS_REGION` explicitly; repeat with `AWS_REGION=us-west-2` if that allowed region was ever used.

**Post-teardown CLI & Console spot-check:**

- [x] **EC2 → Instances (`us-east-1`):** `0` `Project=CSE363` instances in `pending`/`running`/`stopping`/`stopped`; both instances (`i-06521d3f265c044db`, `i-09e81f11115a89f80`) terminated (`02-teardown-execution-and-fix.txt`, `03-post-teardown-strict-audit.txt`).
- [x] **EC2 → Volumes, Snapshots, AMIs:** `0` `Project=CSE363` volumes (`describe-volumes` → `[]`); `0` self-owned `Project=CSE363` snapshots (`describe-snapshots` → `[]`).
- [x] **EC2 → Elastic IPs & NAT Gateways:** `0` `Project=CSE363` Elastic IPs; `0` NAT Gateways; `0` stray ENIs (`verify_no_orphans.sh` strict mode → `PASS`).
- [x] **VPC:** `0` `Project=CSE363` VPCs (`describe-vpcs` → `[]`); `unicircle-vpc`, subnets, custom route tables, IGW, security groups, and S3 gateway endpoint all deleted.
- [x] **S3:** `unicircle-cse363-<AWS_ACCOUNT_ID>-us-east-1` emptied (all versions & delete markers) and deleted (`aws s3api head-bucket` → `404 Not Found`).
- [x] **CloudWatch:** no project log groups, dashboards, or alarms created; basic EC2 metrics stop with instance termination.
- [x] **Cloudflare DNS:** DNS-only `A` record for `<APP_DOMAIN>` deleted via `infra/dns/update_dns.sh --delete`; public Cloudflare DoH confirmed `Status: 3 (NXDOMAIN)` with `A Answers: []`.
- [ ] **Learner Lab / Vocareum budget panel (manual Web UI):** visually verify spend stops increasing after AWS billing lag.

#### Executed teardown evidence

**Status: `PASS`** — Executed live on `2026-12-17T07:46:29Z – 2026-12-17T07:51:11Z` in `us-east-1` by `@AbooSalh` (with AI assistance). Non-CSE363 resources (`Project=Aspirra`: 1 `running` instance) and the `unicircle-key` EC2 key pair were preserved untouched.

| # | Command | Required result | Executed (UTC) | Executor | Redacted output |
| :---: | :--- | :--- | :--- | :--- | :--- |
| 1 | `bash infra/ops/verify_no_orphans.sh --allow-running` | exit `0`; live stack allowed; no T5 leftovers or Elastic IPs | `2026-12-17T07:46:29Z` | `@AbooSalh` (AI-assisted) | `RESULT: PASS` (2 EC2, 3 EBS, 1 VPC, 1 S3, 1 VPCE, 0 T5, 0 EIPs; [`01-pre-teardown-and-dns-delete.txt`](../07-verification/evidence/m3/62/01-pre-teardown-and-dns-delete.txt)) |
| 2 | `bash infra/ops/ebs_snapshot_restore.sh cleanup` | exit `0`; snapshot and restore volume absent | `2026-12-17T07:47:07Z` | `@AbooSalh` (AI-assisted) | `Nothing to clean up; T5 resources are already absent.` ([`01-pre-teardown-and-dns-delete.txt`](../07-verification/evidence/m3/62/01-pre-teardown-and-dns-delete.txt)) |
| 3 | `bash infra/dns/update_dns.sh --delete` | exit `0`; Cloudflare `A` record deleted | `2026-12-17T07:47:10Z` | `@AbooSalh` (AI-assisted) | `Deleted A record <APP_DOMAIN> from zone <CF_ZONE_NAME>`; Cloudflare DoH confirmed `NXDOMAIN` (`A Answers: []`; [`01-pre-teardown-and-dns-delete.txt`](../07-verification/evidence/m3/62/01-pre-teardown-and-dns-delete.txt)) |
| 4 | `bash infra/teardown.sh` *(initial run + fix `909440c` + idempotent re-run)* | exit `0`; post-cleanup audit shows `<none>` for remaining resources | `2026-12-17T07:47:42Z – 07:50:32Z` | `@AbooSalh` (AI-assisted) | Initial run (`78s`) deleted EC2, S3 (all versions), EBS, VPCE, SGs, subnets, and IGW, then hit `DependencyViolation` on `DeleteVpc` because JMESPath `RouteTables[?!Associations[?Main==\`true\`]]` skipped custom route tables. Fixed to `length(Associations[?Main==\`true\`])==\`0\`` (`909440c`, ShellCheck exit `0`); idempotent re-run (`37s`) deleted both route tables and `vpc-04ead064ffb627d72` cleanly ([`02-teardown-execution-and-fix.txt`](../07-verification/evidence/m3/62/02-teardown-execution-and-fix.txt)) |
| 5 | `bash infra/ops/verify_no_orphans.sh` *(strict mode)* | `RESULT: PASS` and exit `0` | `2026-12-17T07:50:32Z` | `@AbooSalh` (AI-assisted) | `RESULT: PASS — no orphaned CSE363 resources remain in us-east-1.` (`0` across all 10 resource categories; `head-bucket` → `404 Not Found`; `describe-volumes`/`describe-snapshots`/`describe-vpcs` → `[]`; `Aspirra` baseline unchanged; `unicircle-key` preserved; [`03-post-teardown-strict-audit.txt`](../07-verification/evidence/m3/62/03-post-teardown-strict-audit.txt)) |

Full redacted command transcripts and independent AWS CLI empty-state checks are archived in [`docs/07-verification/evidence/m3/62/`](../07-verification/evidence/m3/62/). Local `~/.config/unicircle/state.env` was cleared (`0` bytes) for a clean redeploy.

### 6.6 Pricing sources (read 2026-12-17)

- **S1 — Amazon EC2 On-Demand Pricing:** <https://aws.amazon.com/ec2/pricing/on-demand/> (read 2026-12-17): `t3.small` Linux us-east-1 `$0.0208/h`; `t3.micro` Linux us-east-1 `$0.0104/h`; 100 GB/month data transfer out to the internet free globally across AWS services and regions (except China/GovCloud); cross-AZ data transfer `$0.01/GB` in each direction. Public AWS pricing data for us-east-1 was published `2026-12-17T00:26:33Z`.
- **S2 — Amazon EBS Pricing:** <https://aws.amazon.com/ebs/pricing/> (read 2026-12-17): gp3 storage `$0.08/GB-month`; standard EBS snapshot storage `$0.05/GB-month`. Public AWS pricing data was published `2026-12-17T00:26:33Z`.
- **S3 — Amazon S3 Pricing:** <https://aws.amazon.com/s3/pricing/> (read 2026-12-17): S3 Standard first 50 TB `$0.023/GB-month`; PUT/COPY/POST/LIST `$0.005` per 1,000 requests; GET and all other requests `$0.0004` per 1,000; 100 GB/month free data transfer out. Public AWS pricing data was published `2026-12-14T23:07:27Z`.
- **S4 — Amazon VPC Pricing:** <https://aws.amazon.com/vpc/pricing/> (read 2026-12-17): in-use public IPv4 `$0.005/h`; idle public IPv4 `$0.005/h`; NAT Gateway `$0.045/h` and `$0.045/GB` processed. Public AWS pricing data was published `2026-12-14T17:14:13Z`.
- **S5 — Amazon VPC gateway endpoints:** <https://docs.aws.amazon.com/vpc/latest/privatelink/gateway-endpoints.html> (read 2026-12-17): "There is no additional charge for using gateway endpoints."
- **S6 — Amazon CloudWatch Pricing:** <https://aws.amazon.com/cloudwatch/pricing/> (read 2026-12-17): most AWS services send metrics automatically for free to CloudWatch, and the free tier lists Basic Monitoring Metrics (metrics sent by AWS services by default); CloudWatch Logs ingestion/archival rates used only in §6.4 are `$0.50/GB` ingested and `$0.03/GB-month` archived (public pricing data published `2026-12-11T17:45:47Z`).
- **S7 — Cloudflare Plans:** <https://www.cloudflare.com/plans/> (read 2026-12-17): Free plan `$0/month`; Cloudflare is outside the AWS bill. ADR-006 and `infra/dns/update_dns.sh` were merged in PR #95: <https://github.com/AIU-SoftWave/UniCircle/pull/95>.
- **Repository assumptions and budget:** [`infra/config.env.example`](../../infra/config.env.example), [`infra/teardown.sh`](../../infra/teardown.sh), [`infra/ops/README.md`](../../infra/ops/README.md), [BRD BO-03](../01-brd/BRD.md), [SRS NFR-08](../02-srs/SRS.md), [ADR-001](../04-adr/ADR-001-compute-ec2-vs-managed.md), [ADR-002](../04-adr/ADR-002-storage-ebs-vs-s3.md), and [Learner Lab guardrails](../../.agents/rules/aws-learner-lab-guardrails.md) (inspected 2026-12-17).

### 6.7 Cost comparison with ADR-001

[ADR-001](../04-adr/ADR-001-compute-ec2-vs-managed.md) chose Amazon EC2 (IaaS + Docker Compose) over ECS Fargate and App Runner partly because Fargate/App Runner would require a NAT Gateway (`$32.85/month` base hourly alone, `[estimated]` derived from `[source]` S4) or paid interface endpoints, plus Learner Lab-restricted IAM roles, while adding no native EBS snapshot/restore path. The M3 final estimate supports that cost rationale without reopening the decision: a 24×7 EC2 deployment would cost **$28.58/month**, but the intended Learner Lab pattern of 15 four-hour sessions with instances stopped between sessions costs **$5.37** total (about 53.7% of the `<= $10.00` budget and 76.8% of the `~$7` planning target), with no NAT Gateway, Elastic IP, or paid DNS charge. The `t3.small` app host accounts for `$1.2480` of the scenario (a) project cost while avoiding a managed-service minimum, and the gp3 data volume keeps the T5 snapshot/restore and teardown path direct.
