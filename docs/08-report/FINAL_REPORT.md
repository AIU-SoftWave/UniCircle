<section class="cover">
<p class="title">UniCircle<br>on AWS</p>
<p class="subtitle">CSE363 final project report</p>
<p class="finding">A fresh clone reached a healthy public HTTPS endpoint in 19 min 12 s, all eight course tests passed, and the modelled project spend is $5.37 of a $10 budget.</p>
<p class="finding-src">Sources: M3_FRESH_CLONE_REDEPLOY.md [measured]; T1–T8 records [measured]; COST_ESTIMATE.md §6.3 [estimated].</p>
<hr class="rule">
<div class="authors">
<div><b>Ahmed Saleh</b><span>Solution Architect / Researcher</span></div>
<div><b>Omar Mokhtar</b><span>AWS Compute &amp; Networking</span></div>
<div><b>Mohamed Abdelhady</b><span>Identity &amp; Storage</span></div>
<div><b>Yomna Elmenawy</b><span>Docker &amp; Deployment</span></div>
<div><b>Mohamed Hany</b><span>Automation &amp; Cost</span></div>
<div><b>Sondous Adel</b><span>SRS Documentation</span></div>
</div>
<p class="ai-note">Drafted with AI assistance from the team's merged evidence; each section reviewed by its owner (see AI declaration).</p>
<p class="course">CSE363 Cloud Computing, Alamein International University<br>17 December 2026</p>
<p class="foot">https://github.com/AIU-SoftWave/UniCircle · 17 December 2026</p>
</section>

<section class="contents">
<p class="ctitle">Contents</p>
<p class="summary-label">Summary</p>
<p class="summary">UniCircle is a student activity hub for the university's student families. The team deployed it on AWS Academy Learner Lab as two EC2 hosts in one VPC: a public host for the Caddy proxy and the .NET API, and a private host for PostgreSQL on an EBS volume. Files live in a private, versioned S3 bucket reached by presigned URLs. All eight course tests passed on 17 December 2026, a real browser found one security-header defect that the API tests missed, and the stack was torn down with nothing left behind. This report gives the design, the evidence for each claim and the cost.</p>
<p class="list-label">Sections</p>
<ol class="toc">
<li><a href="#introduction"><span class="n">1</span>Introduction</a></li>
<li><a href="#architecture"><span class="n">2</span>Architecture</a></li>
<li><a href="#implementation"><span class="n">3</span>Implementation</a></li>
<li><a href="#research"><span class="n">4</span>Research and trade-offs</a></li>
<li><a href="#verification"><span class="n">5</span>Verification and recovery</a></li>
<li><a href="#cost"><span class="n">6</span>Cost, reflection and conclusion</a></li>
<li class="app"><a href="#appendix-a"><span class="n">A</span>Full architecture diagram</a></li>
<li class="app"><a href="#appendix-b"><span class="n">B</span>Team contributions</a></li>
<li class="app"><a href="#appendix-c"><span class="n">C</span>Key commands</a></li>
<li class="app"><a href="#appendix-d"><span class="n">D</span>References</a></li>
</ol>
</section>

<h1 id="introduction" class="newpage" data-num="1">Introduction</h1>

<p class="owner">Section owner: Sondous Adel, with Ahmed Saleh</p>

<p class="standfirst">Student families run their activities through chat groups, spreadsheets and personal file links. UniCircle puts discovery, seat-limited registration and versioned files behind one HTTPS address.</p>

<span class="runin">Problem.</span> The proposal (`docs/00-proposal/PROPOSAL.md` §1) describes students missing deadlines announced in scattered groups, organisers losing count of seats, and revised rulebooks circulating next to the old copies.

<span class="runin">Users.</span> *Students* browse, register, cancel and upload a synthetic CV. *Organizers* and *Admins* manage their own families' activities, capacity, files and rosters. All accounts and records are synthetic (`*@example.test`).

<span class="runin">Scope.</span> The course grades `R1` to `R8`: EC2, VPC, IAM, EBS, S3, Docker, AWS CLI, and operations with cost. The SRS (`docs/02-srs/SRS.md`) maps them onto `NFR-01` to `NFR-08` and adds the functional requirements in Table 1. The M4 bonus is out of scope (Section 6).

<div class="tcap"><div class="side"><span class="num">Table 1</span><span class="src">Source: <code>docs/02-srs/SRS.md</code> §2, §7</span></div>All eleven functional requirements are "Must", and SRS §7 traces each one to a passed test.</div>

<div class="t-fr">

| Actor | Requirements | What the system does |
|------------|------------------------|------------------------------------------------------------|
| Organizer | `FR-01`, `FR-02`, `FR-11` | Create, publish, edit, set capacity, archive |
| Organizer | `FR-03`, `FR-10` | Versioned poster and rulebook upload; roster CSV export to S3 |
| Student | `FR-04`, `FR-06`, `FR-07` | Browse and filter; register only while seats remain; cancel |
| Student | `FR-08` | Upload a synthetic CV |
| All users | `FR-09` | Short-lived S3 presigned URLs; expired links rejected |
| Operator | `FR-05` | `/health` liveness and `/health/ready` database readiness |

</div>

<h1 id="architecture" data-num="2">Architecture</h1>

<p class="owner">Section owners: Ahmed Saleh, Omar Mokhtar</p>

<p class="standfirst">Two EC2 hosts in one Availability Zone: a public one that answers the browser and a private one that holds the data. The design uses no NAT Gateway, Elastic IP or managed database.</p>

ADR-000 fixes the stack: a .NET 10 Minimal API, a static React and Vite front end, PostgreSQL 16 and Caddy 2.

<figure>
<div class="side"><span class="num">Figure 1</span><span class="src">Source: <code>docs/assets/figures/arch-report.puml</code>; topology from <code>M3_FINAL_DEPLOYMENT.md</code> [measured]. Full diagram: Appendix A.</span></div>
<p class="cap">A browser request reaches the database only through Caddy and the API on the public host; poster uploads go straight to the private bucket by presigned URL.</p>
<img src="../assets/figures/arch-report.png" alt="Request and data path: browser to Caddy to API on the app EC2, API to PostgreSQL on the private DB EC2, browser upload to the private S3 bucket by presigned URL, API to S3 through the gateway endpoint.">
</figure>

<span class="runin">Data flow.</span> The browser resolves the app domain through a Cloudflare DNS-only record and opens HTTPS to Caddy, which serves the front end and proxies `/api` to the API container. The API talks to PostgreSQL on private port 5432. For a file, the API checks the user's rights and returns a presigned URL, and the browser sends the file to S3 directly. The API reaches S3 through the gateway endpoint.

<span class="runin">AWS services.</span> Everything runs in `us-east-1a` (`M3_FINAL_DEPLOYMENT.md`):

- `unicircle-app-ec2`, a `t3.small` in public subnet `10.0.1.0/24`, runs Caddy and the API on ports 80 and 443 only.
- `unicircle-db-ec2`, a `t3.micro` in private subnet `10.0.2.0/24`, has no public IPv4; PostgreSQL 16 keeps its files on a 10 GiB gp3 EBS volume at `/mnt/db-data`.
- A private S3 bucket, versioned, SSE-S3, Block Public Access on, plus a free S3 gateway VPC endpoint.
- Both hosts use `LabInstanceProfile`; the code holds no access keys.

<span class="runin">Network and security rationale.</span> Each tier is reachable only from the tier in front of it. The app security group admits 80 and 443 from anywhere and SSH only from the operator's `/32`; the database group admits 5432 only from the app group, and the private subnet has no internet route. Without a NAT Gateway the DB host cannot pull images, so its PostgreSQL image is copied in through the bastion; that is slower, but it avoids the largest optional cost (Section 6). HTTP redirects to HTTPS with a 308, `/health` returns 200 and `/health/ready` returns 404 from outside `[measured]`. Sign-in uses a cookie session, role checks and an `X-CSRF-TOKEN` header (ADR-004).

<h1 id="implementation" data-num="3">Implementation</h1>

<p class="owner">Section owners: Omar Mokhtar (EC2/VPC), Mohamed Abdelhady (IAM/EBS/S3), Yomna Elmenawy (Docker), Mohamed Hany (CLI)</p>

<p class="standfirst">Every resource is created by a script in <code>infra/</code>, and each claim points to the record that measured it. Appendix C lists the commands.</p>

## 3.1 Compute and network

<p class="sub-owner">Omar Mokhtar</p>

`infra/vpc/provision_vpc.sh` builds the VPC, subnets, route tables, internet gateway, S3 endpoint and security groups. `infra/ec2/provision_ec2.sh` launches both hosts with IMDSv2 required and `LabInstanceProfile` attached. Both are idempotent and keep IDs in `infra/state.env`, outside Git. In the fresh-clone run the VPC took 85 s and the EC2 hosts, with status checks, 189 s `[measured]` (`M3_FRESH_CLONE_REDEPLOY.md`). The public IPv4 changes at every lab restart, so `infra/ec2/manage_instances.sh start` boots the DB host, then the app host, refreshes the SSH rule and calls `infra/dns/update_dns.sh` to repoint the DNS record (ADR-006).

## 3.2 Identity and storage

<p class="sub-owner">Mohamed Abdelhady</p>

`infra/storage/provision_storage.sh` creates the encrypted volume and the bucket in 29 s `[measured]`. `infra/storage/mount_data_volume.sh` mounts the volume at `/mnt/db-data` with an `fstab` entry, so it returns after every boot. The bucket has versioning, SSE-S3 and all four Block Public Access flags on. The API signs upload and download URLs with the instance-profile credentials [16]; `docs/03-architecture/IAM_MATRIX.md` lists what `LabRole` allows and denies.

## 3.3 Containers

<p class="sub-owner">Yomna Elmenawy</p>

`compose.yaml` defines the proxy, API and database with health checks, `restart: unless-stopped` and bounded logs. `infra/compose.app-ec2.yaml` binds the API to `127.0.0.1:8080` behind Caddy, and `infra/compose.db-ec2.yaml` binds PostgreSQL to the DB host's private IP only. Two image changes were measured (`M3_DOCKER_IMAGE_IMPROVEMENTS.md`, all `[measured]`). A multi-stage build on `aspnet:10.0-alpine` cut the image from 1.33 GB to 189 MB, about 86% smaller, and the process now runs as `uid=1654(app)` instead of `uid=0(root)`. The cold build went from 29.838 s to 27.020 s, a warm rebuild after a `.cs` change takes 12.756 s, and `dotnet test` passed 13/13.

## 3.4 Automation

<p class="sub-owner">Mohamed Hany</p>

AWS CLI v2 is the primary tool (ADR-003). `infra/ops/t7_cli_demo.sh --health` runs 7 operations across EC2, EBS and S3, and `infra/ops/verify_no_orphans.sh` audits for leftovers `[measured]` (`M3_T7_AWS_CLI_AUTOMATION.md`); the live run exposed a one-line bug, fixed in the same PR. The README was then followed literally from a fresh clone into an empty account: 19 min 12 s (1152 s) to a public `/health` 200 `[measured]`. The run found 7 README gaps, all fixed in PR #94 (`M3_FRESH_CLONE_REDEPLOY.md`).

<h1 id="research" data-num="4">Research and trade-offs</h1>

<p class="owner">Section owner: Ahmed Saleh</p>

<p class="standfirst">Four decisions shaped the deployment. Each record in <code>docs/04-adr/</code> lists the alternatives, criteria and sources; here are the reason and the measured input behind each.</p>

## 4.1 ADR-001: EC2 with Docker Compose (Proposed)

<span class="runin">Alternatives.</span> EC2 with Compose, ECS on Fargate, App Runner. <span class="runin">Reason.</span> Fargate in a private subnet needs a NAT Gateway or paid interface endpoints to pull images, plus an `ecsTaskExecutionRole` that Learner Lab does not let students create [9], [10]. App Runner hides the VPC and security-group controls that `R1` to `R3` grade [11]. Neither hosts an EBS-backed database that can be snapshotted [8]. A NAT Gateway alone costs \$0.045/h `[source]` [4]. <span class="runin">Measured input.</span> On EC2 the team ran the EBS drill itself: snapshot 65 s, restore 4 s, verify 4 s (`M3_T5_EBS_SNAPSHOT_RESTORE.md`) `[measured]`. In exchange the team sets up hosts by hand, and EC2 start with 2/2 status checks took 239 s (`M3_T3_PERSISTENCE.md`) `[measured]`. The ADR's status is still **Proposed**: the team built on it but has not formally accepted it.

## 4.2 ADR-002: EBS for the database, S3 for files (Accepted)

<span class="runin">Alternatives.</span> Split storage, EBS only, or S3 only. <span class="runin">Reason.</span> A database needs a block device in its own zone [12]; S3 gives versioning, Block Public Access and presigned URLs with no custom code [13], [14], [15]. EBS alone loses object versions, and S3 alone cannot hold live database files. <span class="runin">Measured input.</span> The T3 sentinel survived container recreation (56 s) and an EC2 stop and start with 0 manual recovery actions; the T5 restore found 1303 files, `PG_VERSION=16` and a matching SHA-256. A v1 to v2 upload left 2 versions under one key, and an unsigned URL got 403 (`M3_T4_STORAGE_PROTECTION.md`), all `[measured]`. The limit: EBS is tied to one zone.

## 4.3 ADR-003: AWS CLI first, Terraform optional (Accepted)

<span class="runin">Alternatives.</span> Pure CLI scripts, Terraform alongside them, or CloudFormation. <span class="runin">Reason.</span> The course grades CLI automation directly (`R7`), so the CLI scripts stay primary [19]; Terraform adds plan previews and drift detection [17]. CloudFormation cannot delete a stack whose versioned bucket still holds objects without a custom resource, and that needs an IAM role Learner Lab blocks [20], [21]. <span class="runin">Measured input.</span> Terraform was verified live once: plan, apply, no drift, destroy, nothing left (`M2_TERRAFORM_IAC.md`) `[measured]`. The CLI path carried the final deployment and the 1152 s fresh-clone run. Terraform state is local and unencrypted and stays out of Git [18].

## 4.4 ADR-006: Cloudflare DNS-only record, not an Elastic IP (Accepted)

<span class="runin">Alternatives.</span> A DNS-only A record updated by script, sslip.io-style names, an Elastic IP, or the Cloudflare proxy. <span class="runin">Reason.</span> IP-derived names change on every restart [26]. An Elastic IP is billed while idle, and the lab rules ban unassociated ones [25], [4]. The Cloudflare proxy would terminate TLS and break Caddy's HTTP-01 challenge [22], [23], [24]. A DNS-only record with TTL 60 keeps one hostname at no cost [7]. <span class="runin">Measured input.</span> After an EC2 start, DNS sync and propagation took 66 s with no manual step (`M3_T3_PERSISTENCE.md`) `[measured]`. The record exposes the origin IP; the security groups limit what it can reach.

<h1 id="verification" data-num="5">Verification and recovery</h1>

<p class="owner">Section owner: Mohamed Hany, with all leads</p>

<p class="standfirst">All eight course tests passed on the live stack on 17 December 2026. Each row names the record that holds the commands, raw output and screenshots.</p>

<div class="tcap"><div class="side"><span class="num">Table 2</span><span class="src">Source: <code>TEST_RECORD_TEMPLATE.md</code> matrix; records in <code>docs/07-verification/</code>, suffix <code>.md</code> [measured]</span></div>Every test passed, and each result links to a record with redacted raw output.</div>

<div class="t-tests">

| Test | Requirement | What was shown | Result | Evidence |
|-----|--------|----------------------------------------|-------|-------------------|
| T1 | `R1` | Student workflow and the 6-step organizer workflow in a real Chromium browser, with screenshots | <span class="pass">PASS</span> | <code>M3_T1_<wbr>REACHABILITY</code>, <code>M3_ORGANIZER_<wbr>BROWSER_<wbr>WORKFLOW</code> |
| T2 | `R6` | API and DB cooperate across hosts on private 5432; all containers `healthy`; logs shown | <span class="pass">PASS</span> | <code>M3_T2_<wbr>CONTAINER_<wbr>COOPERATION</code> |
| T3 | `R4` | Container recreation 56 s; EC2 stop 38 s, start 319 s; 0 manual actions; poster SHA-256 matched | <span class="pass">PASS</span> | <code>M3_T3_<wbr>PERSISTENCE</code> |
| T4 | `R5` | 7/7 checks: 2 versions on one key; presigned GET 200 inside 15 minutes, denied after; unsigned 403 | <span class="pass">PASS</span> | <code>M3_T4_<wbr>STORAGE_<wbr>PROTECTION</code> |
| T5 | `R4` | Snapshot 65 s, restore 4 s, verify 4 s (1303 files), cleanup 13 s, no orphans | <span class="pass">PASS</span> | <code>M3_T5_<wbr>EBS_<wbr>SNAPSHOT_<wbr>RESTORE</code> |
| T6 | `R2`, `R3` | 13/13 checks: 2 allowed and 3 blocked paths; `iam create-user` denied; IMDSv2 required | <span class="pass">PASS</span> | <code>M3_T6_<wbr>SECURITY_<wbr>BOUNDARY_<wbr>IAM</code> |
| T7 | `R7` | `t7_cli_demo.sh --health`: 7 CLI operations over EC2, EBS and S3; orphan audit | <span class="pass">PASS</span> | <code>M3_T7_<wbr>AWS_<wbr>CLI_<wbr>AUTOMATION</code> |
| T8 | `R8` | DB container stopped: detected in 4 s, diagnosed in 11 s, recovered in 29 s | <span class="pass">PASS</span> | <code>M3_T8_<wbr>FAILURE_<wbr>RECOVERY</code> |

</div>

T6 blocked the database port from outside (three variants), SSH from outside the operator's `/32`, and API port 8080. For T4, the roster CSV export (#51) appears in `list-object-versions` with a version ID (`M3_ROSTER_EXPORT_S3_VERSIONING.md`).

<figure>
<div class="side"><span class="num">Figure 2</span><span class="src">Source: <code>M3_T3_PERSISTENCE.md</code>, <code>M3_T5_EBS_SNAPSHOT_RESTORE.md</code>, <code>M3_T8_FAILURE_RECOVERY.md</code> [measured]</span></div>
<p class="cap">The injected failure recovered in 29 s. The dashed line is the T8 / NFR-08 failure-recovery target of 300 s. The 319 s bar is a planned EC2 start with DNS sync, a lifecycle operation and not a recovery, so that target does not apply to it.</p>
<img src="../assets/figures/report-operational-durations.png" alt="Horizontal bar chart of measured operation durations in seconds: T3 EC2 start plus DNS sync 319, T5 EBS snapshot 65, T3 container recreation 56, T3 EC2 stop 38, T8 fault to recovery 29, T5 cleanup 13, T5 read-only verify 4, T5 restore volume 4.">
</figure>

<span class="runin signal">Defect D1: an invalid CSP source blocked poster uploads.</span> The real-browser organizer workflow (#52) failed at the upload step. The `Content-Security-Policy` in `infra/caddy/Caddyfile` listed `https://*.s3.*.amazonaws.com`, which is invalid because `*` is allowed only as the leftmost label, so Chromium refused the regional S3 endpoint. API and `curl` tests had passed because they do not enforce CSP. PR #104 listed `*.s3.us-east-1.amazonaws.com` and `*.s3.us-west-2.amazonaws.com` instead, and the workflow then passed `[measured]` (`M3_ORGANIZER_BROWSER_WORKFLOW.md`).

## Limitations

- **Sessions and addresses.** Learner Lab sessions last 4 h, and the public IPv4 changes at every start.
- **NFR-08 reading.** The SRS wording of `NFR-08` also mentions health after a lab stop and start. That path took 319 s, of which 239 s was AWS booting the hosts and passing 2/2 checks. The team counts it as a planned operation (T3), not a failure recovery, and states that reading here for the examiner to judge.
- **Local DNS cache.** The workstation kept a cached NXDOMAIN for the domain while public DNS resolved it, so probes used `curl --resolve` with full TLS checks.
- **Monitoring.** No CloudWatch alarms and no log shipping: only free basic EC2 metrics, status checks, `docker stats` and container logs. That was enough to diagnose T8, but no alert would reach anyone.
- **Other NFR targets.** The SRS proposes an API p95 of at most 500 ms; it was not load-tested. Seat-limit correctness rests on a concurrency unit test rather than live load.

<h1 id="cost" data-num="6">Cost, reflection and conclusion</h1>

<p class="owner">Section owner: Mohamed Hany</p>

<p class="standfirst">Used the way Learner Lab intends, the project costs $5.37, about half the budget. Left running all month, the same stack would cost $28.58.</p>

`docs/06-operations/COST_ESTIMATE.md` §6 prices us-east-1 on 17 December 2026 `[source]` [1]–[7]: `t3.small` \$0.0208/h, `t3.micro` \$0.0104/h, gp3 \$0.08/GB-month, snapshots \$0.05/GB-month, public IPv4 \$0.005/h, S3 Standard \$0.023/GB-month; the gateway endpoint, basic CloudWatch metrics and Cloudflare DNS cost \$0. Usage is 15 sessions × 4 h = 60 h of runtime, with storage kept for 1.5 months.

<figure>
<div class="side"><span class="num">Figure 3</span><span class="src">Source: <code>COST_ESTIMATE.md</code> §6.2; unit prices [source] S1–S7, totals [estimated]</span></div>
<p class="cap">Storage that stays while the hosts are stopped costs more than the hosts: the two root volumes are the largest line.</p>
<img src="../assets/figures/report-cost-breakdown.png" alt="Horizontal bar chart of estimated project cost by resource in USD: EBS gp3 root volumes 1.92, EC2 app host 1.25, EBS gp3 data volume 1.20, EC2 DB host 0.62, public IPv4 0.30, S3 storage and requests 0.08, EBS snapshot 0.0027.">
</figure>

The total is **\$5.37**, 53.7% of the ≤ \$10 budget; 24×7 it would be \$28.58 a month `[estimated]`. Two charges were avoided by design: an idle Elastic IP at \$0.005/h (\$3.65 per 730 h) and a NAT Gateway at \$0.045/h (\$32.85 per 730 h) plus \$0.045/GB `[source]` [4].

<span class="runin">Cleanup and teardown.</span> Audit, remove T5 leftovers, delete the DNS record, run `infra/teardown.sh`, then a strict `verify_no_orphans.sh`. On 17 December 2026 this left 0 CSE363 resources `[measured]` (`COST_ESTIMATE.md` §6.5, `evidence/m3/62/`), after a fix to a JMESPath filter that had skipped custom route tables.

<span class="runin">Lessons learned.</span> The CSP defect passed every API test and failed in the first real browser, so the team now treats a browser run as part of testing. Scripts also needed a live run: the T7 demo, the teardown and the README each had a bug that only a real account showed. The lab's limits pushed the design towards simpler choices, and those turned out to be the cheapest ones too.

<span class="runin">Future work.</span> The M4 bonus, an authenticated MCP server that calls the API and never the database, is deferred (`SRS.md` §6; ADR-005 not yet written). Next come CloudWatch alarms with bounded log retention, a load test against the p95 target, and a formal decision on ADR-001.

<span class="runin">Conclusion.</span> All eight tests passed with recorded evidence, a redeploy from the README took 19 min 12 s, and teardown left nothing behind. Monitoring is the weakest part: it was enough to diagnose the tests, and alarms would come first before anyone relied on the service.

<h1 id="appendix-a" class="newpage app" data-num="A">Full architecture diagram</h1>

<figure class="plate">
<div class="side"><span class="num">Figure A1</span><span class="src">Source: <code>docs/05-diagrams/architecture-final-m3.puml</code></span></div>
<p class="cap">The repository's full M3 deployment diagram, with every subnet, security group, container and storage path. It is too dense for the body, so it is printed here at 132 mm so that it fits one page above 300 dpi.</p>
<img src="../05-diagrams/architecture-final-m3.png" alt="Full M3 deployment architecture: VPC with public and private subnets, the app and DB EC2 hosts with their containers, security groups, EBS volume, S3 bucket and gateway endpoint, and Cloudflare DNS.">
</figure>

<h1 id="appendix-b" class="newpage app" data-num="B">Team contributions</h1>

<div class="tcap"><div class="side"><span class="num">Table B1</span><span class="src">Source: <code>docs/08-report/CONTRIBUTION_LOG.md</code></span></div>Each member's lead area and the work the contribution log records against their name.</div>

<div class="t-team">

| Member | Lead area | Recorded contributions | Issue / PR |
|---|---|---|---|
| Ahmed Saleh | Solution Architect / Researcher | Day-0 governance; Proposal §§1–3; SRS review fixes and `R1`–`R8` / `T1`–`T8` mapping; Milestone B checkpoint evidence | #2, #9, #7, #34, #27 |
| Omar Mokhtar | AWS Compute & Networking | Initial architecture diagram; `VPC_NETWORKING.md`; CLI VPC/EC2 provisioning and T6 isolation checks; C4 diagrams; live 2-EC2 deployment | #3, #10, #19, #33, #21, #37, #26, #79 |
| Mohamed Abdelhady | Identity & Storage | Proposal §3 storage and IAM rationale; ADR-002 and `IAM_MATRIX.md` | #4, #12, #20 |
| Yomna Elmenawy | Docker & Deployment | Proposal §4.1 deployment plan; SRS review rewrite; API `Dockerfile`, `.dockerignore` and `compose.yaml` | #5, #11, #34, #24 |
| Mohamed Hany | Automation & Cost | M1 cost estimate and risk table; EC2 bootstrap, EBS Compose files, CI and recovery runbook | #6, #14, #25 |
| Sondous Adel | SRS Documentation | Initial SRS: overview, `FR-01`–`FR-11`, `NFR-01`–`NFR-08`, data model, API contracts, traceability | #18, #34 |

</div>

The log covers Milestones A and B and has no Milestone C entries yet, so this table does not attribute M3 work; the team should add those entries before submission.

<h1 id="appendix-c" class="newpage app" data-num="C">Key commands</h1>

The full runbook is in `README.md`. These are the commands an examiner would run, in order, from the repository root.

```bash
# Provision (AWS CLI v2, us-east-1)
./infra/vpc/provision_vpc.sh
./infra/ec2/provision_ec2.sh
./infra/storage/provision_storage.sh
./infra/dns/update_dns.sh --wait

# Session lifecycle
./infra/ec2/manage_instances.sh stop
./infra/ec2/manage_instances.sh start

# T7 automation and audit
./infra/ops/t7_cli_demo.sh --health
./infra/ops/verify_no_orphans.sh --allow-running

# T5 snapshot drill
./infra/ops/ebs_snapshot_restore.sh create
./infra/ops/ebs_snapshot_restore.sh verify
./infra/ops/ebs_snapshot_restore.sh cleanup

# Teardown
./infra/dns/update_dns.sh --delete
./infra/teardown.sh
./infra/ops/verify_no_orphans.sh     # must print RESULT: PASS
```

<h1 id="appendix-d" class="app" data-num="D">References</h1>

Every URL below is copied from an ADR or from `COST_ESTIMATE.md` §6.6; the pricing pages were read on 17 December 2026.

<ol class="refs">
<li><span class="rn">[1]</span>Amazon Web Services. Amazon EC2 On-Demand Pricing. <a href="https://aws.amazon.com/ec2/pricing/on-demand/">https://aws.amazon.com/ec2/pricing/on-demand/</a> (COST_ESTIMATE S1; ADR-001)</li>
<li><span class="rn">[2]</span>Amazon Web Services. Amazon EBS Pricing. <a href="https://aws.amazon.com/ebs/pricing/">https://aws.amazon.com/ebs/pricing/</a> (S2)</li>
<li><span class="rn">[3]</span>Amazon Web Services. Amazon S3 Pricing. <a href="https://aws.amazon.com/s3/pricing/">https://aws.amazon.com/s3/pricing/</a> (S3)</li>
<li><span class="rn">[4]</span>Amazon Web Services. Amazon VPC Pricing. <a href="https://aws.amazon.com/vpc/pricing/">https://aws.amazon.com/vpc/pricing/</a> (S4)</li>
<li><span class="rn">[5]</span>Amazon Web Services. Gateway endpoints. <a href="https://docs.aws.amazon.com/vpc/latest/privatelink/gateway-endpoints.html">https://docs.aws.amazon.com/vpc/latest/privatelink/gateway-endpoints.html</a> (S5)</li>
<li><span class="rn">[6]</span>Amazon Web Services. Amazon CloudWatch Pricing. <a href="https://aws.amazon.com/cloudwatch/pricing/">https://aws.amazon.com/cloudwatch/pricing/</a> (S6)</li>
<li><span class="rn">[7]</span>Cloudflare. Plans. <a href="https://www.cloudflare.com/plans/">https://www.cloudflare.com/plans/</a> (S7)</li>
<li><span class="rn">[8]</span>Amazon Web Services. How Amazon EBS snapshots work. <a href="https://docs.aws.amazon.com/ebs/latest/userguide/how_snapshots_work.html">https://docs.aws.amazon.com/ebs/latest/userguide/how_snapshots_work.html</a> (ADR-001, ADR-002)</li>
<li><span class="rn">[9]</span>Amazon Web Services. Amazon ECS task execution IAM role. <a href="https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_execution_IAM_role.html">https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_execution_IAM_role.html</a> (ADR-001)</li>
<li><span class="rn">[10]</span>Amazon Web Services. AWS Fargate Pricing. <a href="https://aws.amazon.com/fargate/pricing/">https://aws.amazon.com/fargate/pricing/</a> (ADR-001)</li>
<li><span class="rn">[11]</span>Amazon Web Services. What is AWS App Runner? <a href="https://docs.aws.amazon.com/apprunner/latest/dg/what-is-apprunner.html">https://docs.aws.amazon.com/apprunner/latest/dg/what-is-apprunner.html</a> (ADR-001)</li>
<li><span class="rn">[12]</span>Amazon Web Services. Amazon EBS volumes. <a href="https://docs.aws.amazon.com/ebs/latest/userguide/ebs-volumes.html">https://docs.aws.amazon.com/ebs/latest/userguide/ebs-volumes.html</a> (ADR-002)</li>
<li><span class="rn">[13]</span>Amazon Web Services. Blocking public access to your Amazon S3 storage. <a href="https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html">https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html</a> (ADR-002)</li>
<li><span class="rn">[14]</span>Amazon Web Services. Using versioning in S3 buckets. <a href="https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html">https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html</a> (ADR-002)</li>
<li><span class="rn">[15]</span>Amazon Web Services. Sharing objects with presigned URLs. <a href="https://docs.aws.amazon.com/AmazonS3/latest/userguide/ShareObjectPreSignedURL.html">https://docs.aws.amazon.com/AmazonS3/latest/userguide/ShareObjectPreSignedURL.html</a> (ADR-002)</li>
<li><span class="rn">[16]</span>Amazon Web Services. IAM roles for Amazon EC2. <a href="https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/iam-roles-for-amazon-ec2.html">https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/iam-roles-for-amazon-ec2.html</a> (ADR-002)</li>
<li><span class="rn">[17]</span>HashiCorp. Terraform AWS Provider documentation. <a href="https://registry.terraform.io/providers/hashicorp/aws/latest/docs">https://registry.terraform.io/providers/hashicorp/aws/latest/docs</a> (ADR-003)</li>
<li><span class="rn">[18]</span>HashiCorp. Manage sensitive data. <a href="https://developer.hashicorp.com/terraform/language/manage-sensitive-data">https://developer.hashicorp.com/terraform/language/manage-sensitive-data</a> (ADR-003)</li>
<li><span class="rn">[19]</span>Amazon Web Services. AWS CLI v2 User Guide. <a href="https://docs.aws.amazon.com/cli/latest/userguide/welcome.html">https://docs.aws.amazon.com/cli/latest/userguide/welcome.html</a> (ADR-003)</li>
<li><span class="rn">[20]</span>Amazon Web Services. AWS CloudFormation: AWS::S3::Bucket. <a href="https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/aws-resource-s3-bucket.html">https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/aws-resource-s3-bucket.html</a> (ADR-003)</li>
<li><span class="rn">[21]</span>Amazon Web Services. AWS CloudFormation: deleting a stack. <a href="https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/using-cfn-deleting-stacks.html">https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/using-cfn-deleting-stacks.html</a> (ADR-003)</li>
<li><span class="rn">[22]</span>Cloudflare. Proxy status. <a href="https://developers.cloudflare.com/dns/proxy-status/">https://developers.cloudflare.com/dns/proxy-status/</a> (ADR-006)</li>
<li><span class="rn">[23]</span>Let's Encrypt. Challenge types: HTTP-01. <a href="https://letsencrypt.org/docs/challenge-types/#http-01-challenge">https://letsencrypt.org/docs/challenge-types/#http-01-challenge</a> (ADR-006)</li>
<li><span class="rn">[24]</span>Caddy. Automatic HTTPS. <a href="https://caddyserver.com/docs/automatic-https">https://caddyserver.com/docs/automatic-https</a> (ADR-006)</li>
<li><span class="rn">[25]</span>Amazon Web Services. Elastic IP addresses. <a href="https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/elastic-ip-addresses-eip.html">https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/elastic-ip-addresses-eip.html</a> (ADR-006)</li>
<li><span class="rn">[26]</span>sslip.io. <a href="https://sslip.io/">https://sslip.io/</a> (ADR-006)</li>
</ol>
