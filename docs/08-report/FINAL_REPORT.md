<section class="cover">
<p class="title">UniCircle<br>on AWS</p>
<p class="subtitle">CSE363 final project report</p>
<p class="finding">A fresh clone reached a healthy public HTTPS endpoint in 19 min 12 s, all eight course tests passed, and the project spend is estimated at $5.37 of a $10 budget.</p>
<p class="finding-src">Sources: M3_FRESH_CLONE_REDEPLOY.md [measured]; T1–T8 records [measured]; COST_ESTIMATE.md §6.3 [estimated].</p>
<hr class="rule">
<div class="authors">
<div><b>Ahmed Saleh</b><span>Solution Architect / Researcher</span></div>
<div><b>Omar Mokhtar</b><span>AWS Compute &amp; Networking</span></div>
<div><b>Mohamed Abdelhady</b><span>Identity &amp; Storage</span></div>
<div><b>Yomna Elmenawy</b><span>Docker &amp; Deployment</span></div>
<div><b>Mohamed Hany</b><span>Automation &amp; Cost</span></div>
<div><b>Sondous Adel</b><span>Testing &amp; Documentation</span></div>
</div>
<p class="ai-note">Drafted with AI assistance from the team’s merged evidence; each section is to be reviewed by its named owner (AI use declared in docs/08-report/AI_DECLARATION.md). Section owner = accountable reviewer.</p>
<p class="course">CSE363 Cloud Computing, Alamein International University<br>17 December 2026</p>
<p class="foot">https://github.com/AIU-SoftWave/UniCircle · 17 December 2026</p>
</section>

<section class="contents">
<p class="ctitle">Contents</p>
<p class="summary-label">Summary</p>
<p class="summary">UniCircle is a student activity hub for the university’s student families. The team deployed it on AWS Academy Learner Lab as two EC2 hosts in one VPC: a public host for the Caddy proxy and the .NET API, and a private host for PostgreSQL on an EBS volume. Files live in a private, versioned S3 bucket reached by presigned URLs. All eight course tests passed on 17 December 2026 <code>[measured]</code>. The stack was then torn down to zero resources and redeployed from the README alone, where a real browser found one security-header defect that the API tests had missed; it was fixed and re-verified on that stack, which is now stopped and kept for the live demo.</p>
<p class="list-label">Sections</p>
<ol class="toc">
<li><a href="#introduction"><span class="n">1</span>Introduction</a></li>
<li><a href="#architecture"><span class="n">2</span>Architecture</a></li>
<li><a href="#implementation"><span class="n">3</span>Implementation</a></li>
<li><a href="#research"><span class="n">4</span>Research and trade-offs</a></li>
<li><a href="#verification"><span class="n">5</span>Verification and recovery</a></li>
<li><a href="#cost"><span class="n">6</span>Cost, reflection and conclusion</a></li>
<li class="app"><a href="#appendix-a"><span class="n">A</span>Full architecture diagram</a></li>
<li class="app"><a href="#appendix-b"><span class="n">B</span>Durations and cost charts</a></li>
<li class="app"><a href="#appendix-c"><span class="n">C</span>Team contributions</a></li>
<li class="app"><a href="#appendix-d"><span class="n">D</span>Key commands (excerpt)</a></li>
<li class="app"><a href="#appendix-e"><span class="n">E</span>References</a></li>
</ol>
<p class="legend">Evidence tags: <code>[measured]</code> recorded by the team in a linked record; <code>[estimated]</code> derived or modelled; <code>[source]</code> cited published fact; <code>[opinion]</code> team judgement.</p>
</section>

<h1 id="introduction" class="newpage" data-num="1">Introduction</h1>

<p class="owner">Section owner: Sondous Adel, with Ahmed Saleh</p>

<p class="standfirst">Student families run their activities through chat groups, spreadsheets and personal file links. UniCircle puts discovery, seat-limited registration and versioned files behind one HTTPS address.</p>

<span class="runin">Problem and users.</span> Students miss deadlines announced in scattered groups, organisers lose count of seats, and revised rulebooks circulate next to old copies (`PROPOSAL.md` §1). *Students* browse, register, cancel and upload a CV; *Organizers* and *Admins* manage their families’ activities, files and rosters. All accounts and data are synthetic (`*@example.test`).

<span class="runin">Scope.</span> The course grades `R1` to `R8`: EC2, VPC, IAM, EBS, S3, Docker, AWS CLI, and operations with cost. The SRS (`docs/02-srs/SRS.md`) maps them onto `NFR-01` to `NFR-08` and adds the functional requirements in Table 1. The M4 bonus is out of scope (Section 6).

<div class="tcap"><div class="side"><span class="num">Table 1</span><span class="src">Source: <code>docs/02-srs/SRS.md</code> §2, §7 [source]</span></div>All eleven functional requirements are “Must”, and SRS §7 traces each one to a passed test.</div>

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

<p class="standfirst">A public EC2 host answers the browser, a private one holds the data, and there is no NAT Gateway, Elastic IP or managed database.</p>

ADR-000 fixes the stack: .NET 10 API, React and Vite, PostgreSQL 16, Caddy 2. The private DB host is the specification’s optional bonus extension, so PostgreSQL binds to its private IP across hosts (the exception in rule 1 of `docker-compose-standards.md`); the local `compose.yaml` shows the Compose-network isolation that `R6` grades.

<figure>
<div class="side"><span class="num">Figure 1</span><span class="src">Source: <code>docs/assets/figures/arch-report.puml</code>; topology from <code>M3_FINAL_DEPLOYMENT.md</code> [measured] and <code>infra/vpc/provision_vpc.sh</code>. Full diagram: Appendix A.</span></div>
<p class="cap">A browser request reaches the database only through Caddy and the API on the public host. The API reaches S3 through the internet gateway; only the private DB host uses the gateway endpoint. Line key: navy, request path; black, S3 traffic.</p>
<img src="../assets/figures/arch-report.png" alt="Request and data path: browser to Caddy to API on the app EC2, API to PostgreSQL on the private DB EC2. The API presigns and stores objects in the private S3 bucket over the internet gateway; the browser uploads to the bucket by presigned URL; the DB EC2 reaches S3 for dnf packages through the S3 gateway endpoint.">
</figure>

<span class="runin">Data flow.</span> Caddy serves the front end and proxies `/api` to the API, which queries PostgreSQL on private port 5432. For a file, the API checks rights and returns a presigned URL, and the browser sends the file straight to S3.

<span class="runin">AWS services.</span> Everything runs in `us-east-1a` (`M3_FINAL_DEPLOYMENT.md`):

- VPC `10.0.0.0/16`. The public route table sends `0.0.0.0/0` to the internet gateway; the private one holds only the local route and the S3 prefix list through a free gateway endpoint (`provision_vpc.sh`).
- App host: `t3.small`, public subnet `10.0.1.0/24`, Caddy and the API; the API reaches S3 over HTTPS through the internet gateway.
- DB host: `t3.micro`, private subnet `10.0.2.0/24`, no public IPv4; PostgreSQL data on a 10 GiB gp3 EBS volume at `/mnt/db-data`; `dnf` through the endpoint.
- A private S3 bucket: versioned, SSE-S3, Block Public Access on. Both hosts use `LabInstanceProfile`; no access keys in code.

<span class="runin">Network and security rationale.</span> Each tier is reachable only from the tier in front of it. `sg-app` admits 80 and 443 from anywhere and SSH only from the operator’s `/32`; `sg-db` admits 5432 and 22 (bastion SSH) only from `sg-app` (`provision_vpc.sh`). Without a NAT Gateway the DB host cannot pull images, so its PostgreSQL image is copied in through the bastion; that is slower, but it avoids the largest optional cost `[opinion]` (Section 6). From outside, HTTP redirects to HTTPS with a 308, `/health` returns 200 and `/health/ready` returns 404 `[measured]` (`M3_FINAL_DEPLOYMENT.md`, M3-FIN-5). Sign-in uses a cookie session, role checks and an `X-CSRF-TOKEN` header (ADR-004). Under the shared-responsibility model AWS secures the hardware and hypervisor; the team owns the OS, containers, security groups, IAM use and data.

<h1 id="implementation" data-num="3">Implementation</h1>

<p class="owner">Section owners: Omar Mokhtar (EC2/VPC), Mohamed Abdelhady (IAM/EBS/S3), Yomna Elmenawy (Docker), Mohamed Hany (CLI)</p>

<p class="standfirst">Every resource is created by a script in <code>infra/</code>, and each claim points to the record that measured it. Appendix D lists the key commands.</p>

## 3.1 Compute and network (`R1`, `R2`)

<p class="sub-owner">Omar Mokhtar</p>

`infra/vpc/provision_vpc.sh` builds the VPC, subnets, route tables, internet gateway, S3 endpoint and security groups. `infra/ec2/provision_ec2.sh` launches both hosts on Amazon Linux 2023, resolving the AMI at launch from the public SSM parameter, with IMDSv2 required and `LabInstanceProfile` attached. The `t3.small` (2 GB) app host keeps about 1.3 GB headroom after the OS, Docker, Caddy and the API, and a tuned PostgreSQL fits the 1 GB `t3.micro` `[estimated]` (ADR-000). `infra/scripts/ec2-bootstrap.sh` installs Docker and Compose on the app host; on the DB host, Docker is installed with `dnf` and the Compose plugin is copied through the bastion first (README §5); the DB host bootstraps first. Both scripts are idempotent and keep IDs in `infra/state.env`, outside Git. The public IPv4 changes at every lab restart, so `infra/ec2/manage_instances.sh start` boots the DB host, then the app host, refreshes the SSH rule and, when `UPDATE_DNS=true`, calls `infra/dns/update_dns.sh` to repoint the DNS record (ADR-006).

## 3.2 Identity and storage (`R3`–`R5`)

<p class="sub-owner">Mohamed Abdelhady</p>

`infra/storage/provision_storage.sh` creates the encrypted volume and the bucket in 29 s `[measured]`. `infra/storage/mount_data_volume.sh` mounts the volume at `/mnt/db-data` with an `fstab` entry, so it returns after every boot. The bucket has versioning, SSE-S3 and all four Block Public Access flags on. The API signs upload and download URLs with the instance-profile credentials. An instance role beats embedded keys because its credentials are temporary and rotated by AWS, so nothing secret sits in code or images `[source]` [16]. T6 showed both sides on the app host: `s3api head-bucket` and `s3 ls` succeeded, and `iam create-user` was denied `[measured]`; `docs/03-architecture/IAM_MATRIX.md` lists the rest.

<span class="runin">Where data lives.</span> A container’s writable layer is lost when the container is recreated. Locally, `compose.yaml` keeps the database in the `db_data` named volume, which survives recreation but stays on the host’s disk. On EC2, `infra/compose.ebs.yaml` binds the `db_data` named volume to `/mnt/db-data/postgres` on the EBS volume, which also survives an instance stop and can be snapshotted.

## 3.3 Containers (`R6`)

<p class="sub-owner">Yomna Elmenawy</p>

`compose.yaml` gives each service a health check, `restart: unless-stopped` and bounded logs. Locally the database sits on an `internal` network with no published port, and line 33 binds the API to `127.0.0.1:8080` by default, so only Caddy reaches it; `infra/compose.db-ec2.yaml` binds PostgreSQL to the DB host’s private IP. `.env.example` holds placeholders; real values stay outside Git in `~/.unicircle.env` and `~/.config/unicircle/cloudflare.env`. A multi-stage build on `aspnet:10.0-alpine` cut the API image from 1.33 GB to 189 MB, and the process now runs as `uid=1654(app)` instead of root `[measured]` on local WSL2 Docker, not on EC2 (`M3_DOCKER_IMAGE_IMPROVEMENTS.md`).

## 3.4 Automation (`R7`)

<p class="sub-owner">Mohamed Hany</p>

AWS CLI v2 is the primary tool (ADR-003). `infra/ops/t7_cli_demo.sh --health` runs 7 operations across EC2, EBS and S3, and `infra/ops/verify_no_orphans.sh` audits for leftovers `[measured]` (`M3_T7_AWS_CLI_AUTOMATION.md`). Against the console, the scripts are repeatable and auditable: version-controlled, ShellCheck-linted, and the same tag-guarded queries run after every lab reset. Their limit is that they show no topology and must pass IDs along explicitly `[opinion]`; AWS also rejected `tag:Project` on `describe-instance-status` `[measured]` (same record, T7-3). Following the README from a fresh clone into an empty account took 19 min 12 s to a public `/health` 200 and exposed 7 README gaps, fixed in PR #94 `[measured]` (`M3_FRESH_CLONE_REDEPLOY.md`).

<h1 id="research" data-num="4">Research and trade-offs</h1>

<p class="owner">Section owner: Ahmed Saleh</p>

<p class="standfirst">Four decisions shaped the deployment. Each record in <code>docs/04-adr/</code> holds the full alternatives and sources.</p>

## 4.1 ADR-001: EC2 with Docker Compose

<span class="runin">Status: Proposed</span> (built on, not yet formally accepted). <span class="runin">Question.</span> EC2 with Compose, ECS on Fargate, or App Runner? <span class="runin">Criteria.</span> Learner Lab IAM limits, `R1`–`R4` and T5, no NAT Gateway, simple teardown. <span class="runin">Reason.</span> Fargate in a private subnet needs a NAT Gateway or paid interface endpoints to pull images, plus an `ecsTaskExecutionRole` that Learner Lab restricts `[estimated]` [9], [10]. App Runner hides the VPC and security-group controls that `R1` to `R3` grade `[estimated]` [11]. Fargate also lacks direct EBS snapshot and restore drills (T5) without adding EFS or RDS, and App Runner cannot host the stateful EBS-backed database tier `[estimated]` (ADR-001). <span class="runin">Measured input.</span> On EC2 the team ran the EBS drill itself: snapshot 65 s, restore 4 s, verify 4 s (`M3_T5_EBS_SNAPSHOT_RESTORE.md`) `[measured]`. <span class="runin">Limitation.</span> Hosts are set up by hand, and an EC2 start with 2/2 status checks took 239 s (`M3_T3_PERSISTENCE.md`) `[measured]`.

## 4.2 ADR-002: EBS for the database, S3 for files

<span class="runin">Status: Accepted.</span> <span class="runin">Question.</span> Database and files split across EBS and S3, or EBS only, or S3 only? <span class="runin">Criteria.</span> Learner Lab safe, `R4`/T5 and `R5`/T4, low cost. <span class="runin">Reason.</span> A database needs a block device in its own zone, and EBS snapshots give point-in-time backups [12], [8]; S3 gives versioning, Block Public Access and presigned URLs with no custom code [13], [14], [15]. EBS alone loses object versions, and S3 alone cannot hold live database files `[estimated]`. <span class="runin">Measured input.</span> The T3 sentinel survived container recreation (56 s) and an EC2 stop and start with 0 manual recovery actions. The T5 restore showed the same file count (1303), `PG_VERSION=16` and a matching sentinel-file SHA-256. A v1 to v2 upload left 2 versions under one key, and an unsigned URL got 403 (`M3_T4_STORAGE_PROTECTION.md`), all `[measured]`. <span class="runin">Limitation.</span> EBS is tied to one zone.

## 4.3 ADR-003: AWS CLI first, Terraform optional

<span class="runin">Status: Accepted.</span> <span class="runin">Question.</span> CLI scripts alone, Terraform alongside them, or CloudFormation? <span class="runin">Criteria.</span> Learner Lab fit, clean teardown, no state in Git, `R7` intact. <span class="runin">Reason.</span> The course grades CLI automation directly (`R7`), so the CLI scripts stay primary [19]; Terraform adds plan previews and drift detection `[estimated]` [17]. CloudFormation cannot delete a stack whose versioned bucket still holds objects without a custom resource, and that needs an IAM role Learner Lab blocks `[estimated]` [20], [21]. <span class="runin">Measured input.</span> Terraform was verified live once: plan, apply, no drift, destroy, nothing left (`M2_TERRAFORM_IAC.md`) `[measured]`. <span class="runin">Limitation.</span> Terraform state is local and unencrypted and stays out of Git [18].

## 4.4 ADR-006: DNS-only record, not an Elastic IP

<span class="runin">Status: Accepted.</span> <span class="runin">Question.</span> A scripted DNS-only record, sslip.io-style names, an Elastic IP, or the Cloudflare proxy, to keep one hostname across new IPv4s? <span class="runin">Criteria.</span> Stable name, Caddy HTTP-01 works, no idle charges. <span class="runin">Reason.</span> IP-derived names change on every restart [26]. An Elastic IP is billed while idle [25], and the project’s guardrails ban unassociated ones (`.agents/rules/aws-learner-lab-guardrails.md`). The Cloudflare proxy would answer the HTTP-01 challenge itself and break Caddy’s certificate issuance `[estimated]` [22], [23], [24]. <span class="runin">Measured input.</span> After an EC2 start, DNS sync and propagation took 66 s with no manual step (`M3_T3_PERSISTENCE.md`) `[measured]`. <span class="runin">Limitation.</span> The record exposes the origin IP; the security groups limit what it can reach.

<h1 id="verification" data-num="5">Verification and recovery</h1>

<p class="owner">Section owner: Mohamed Hany, with all leads</p>

<p class="standfirst">T1–T8 ran on the first stack between 06:58 and 07:40 UTC on 17 December 2026, and all eight passed.</p>

<div class="tcap"><div class="side"><span class="num">Table 2</span><span class="src">Source: <code>TEST_RECORD_TEMPLATE.md</code> matrix; records in <code>docs/07-verification/</code>, suffix <code>.md</code> [measured]</span></div>Every test passed, and each result links to a record with redacted raw output.</div>

<div class="t-tests">

| Test | Req. | What was shown | Result | Evidence |
|-----|--------|----------------------------------------|-------|-------------------|
| T1 | `R1` | Student workflow in Chromium and by `curl`; organizer upload on the redeployed stack (PR #104) | <span class="pass">PASS</span> | <code>M3_T1_<wbr>REACHABILITY</code>, <code>M3_ORGANIZER_<wbr>BROWSER_<wbr>WORKFLOW</code> |
| T2 | `R6` | API and DB cooperate across hosts on private 5432; all containers `healthy`; logs shown | <span class="pass">PASS</span> | <code>M3_T2_<wbr>CONTAINER_<wbr>COOPERATION</code> |
| T3 | `R4`, `R6` | Container recreation 56 s; EC2 stop 38 s, start 319 s; 0 manual actions; poster SHA-256 matched | <span class="pass">PASS</span> | <code>M3_T3_<wbr>PERSISTENCE</code> |
| T4 | `R5` | 7/7: 2 versions on one key; presigned GET 200 within 15 min, denied after; unsigned 403 | <span class="pass">PASS</span> | <code>M3_T4_<wbr>STORAGE_<wbr>PROTECTION</code> |
| T5 | `R4` | Snapshot 65 s, restore 4 s, verify 4 s (1303 files), cleanup 13 s, no orphans | <span class="pass">PASS</span> | <code>M3_T5_<wbr>EBS_<wbr>SNAPSHOT_<wbr>RESTORE</code> |
| T6 | `R2`, `R3` | 13/13 checks: 2 allowed and 3 blocked paths; `iam create-user` denied; IMDSv2 required (app host) | <span class="pass">PASS</span> | <code>M3_T6_<wbr>SECURITY_<wbr>BOUNDARY_<wbr>IAM</code> |
| T7 | `R7` | `t7_cli_demo.sh --health`: 7 CLI operations over EC2, EBS and S3; orphan audit | <span class="pass">PASS</span> | <code>M3_T7_<wbr>AWS_<wbr>CLI_<wbr>AUTOMATION</code> |
| T8 | `R8` | DB container stopped: detected in 4 s, diagnosed in 11 s, recovered in 29 s | <span class="pass">PASS</span> | <code>M3_T8_<wbr>FAILURE_<wbr>RECOVERY</code> |

</div>

On the redeployed stack the roster CSV export (#51) has an S3 version ID `[measured]` (`M3_ROSTER_EXPORT_S3_VERSIONING.md`). Figure B1 charts the durations.

<span class="runin">Recovery against NFR-08.</span> The injected failure (T8) recovered in 29 s `[measured]`, well inside the 5-minute target. SRS `NFR-08` also asks for health “within 5 minutes after a lab stop/start”, and that path took 319 s `[measured]`, which is over the target; 239 s of it was AWS booting the hosts and passing 2/2 checks. The team reads it as a planned lifecycle operation rather than a failure recovery `[opinion]`.

<span class="runin signal">Defect D1: an invalid CSP source blocked poster uploads.</span> D1 was present while T1–T8 ran; API and `curl` tests do not enforce CSP, and the T1 browser run uploaded no file. On the redeployed stack at 08:32 UTC the organizer browser workflow (#52) failed at the upload step: the Caddy CSP listed `https://*.s3.*.amazonaws.com`, and `*` is valid only as the leftmost label. PR #104 listed the two regional S3 hosts, and the workflow passed on that stack `[measured]` (`M3_ORGANIZER_BROWSER_WORKFLOW.md`).

## Limitations

- <span class="runin">Resilience.</span> One Availability Zone, and each host is a single point of failure with no horizontal scaling. There are no scheduled snapshots: T5 was a manual drill, so RPO and RTO are undefined.
- <span class="runin">Monitoring.</span> No CloudWatch alarms and no log shipping: only free basic EC2 metrics, status checks, `docker stats` and container logs. That was enough to diagnose T8 `[opinion]`, but no alert would reach anyone.
- <span class="runin">Other NFR targets.</span> The SRS proposes an API p95 of at most 500 ms; it was not load-tested. Seat-limit correctness rests on a concurrency unit test rather than live load.

<h1 id="cost" data-num="6">Cost, reflection and conclusion</h1>

<p class="owner">Section owner: Mohamed Hany</p>

<p class="standfirst">Used the way Learner Lab intends, the project is estimated at $5.37, about half the budget <code>[estimated]</code>.</p>

`COST_ESTIMATE.md` §6 prices us-east-1 on 17 December 2026 `[source]` [1]–[7] for 15 sessions × 4 h of runtime with storage kept 1.5 months `[estimated]`. The total is estimated at **\$5.37**, 53.7% of the ≤ \$10 budget, and the two root volumes are its largest line at \$1.92 (Figure B2); 24×7 it would be \$28.58 a month `[estimated]`. Two charges were avoided by design: an idle Elastic IP at \$0.005/h (\$3.65 per 730 h) and a NAT Gateway at \$0.045/h (\$32.85 per 730 h) plus \$0.045/GB `[source]` [4].

<span class="runin">Cleanup and teardown.</span> From 07:46 to 07:51 UTC the team audited, removed T5 leftovers, deleted the DNS record, ran `infra/teardown.sh` and then a strict `verify_no_orphans.sh`, which found 0 CSE363 resources `[measured]` (`COST_ESTIMATE.md` §6.5). From 07:56 to 08:39 UTC the stack was redeployed from a fresh clone, and that is where D1 was found and fixed. The redeployed stack is now stopped and retained for the live demo; its gp3 volumes keep accruing `(16 + 10) GiB × $0.08/GiB-month = $2.08/month` `[estimated]` (§6.3). Its final teardown is a pending human step after the demo.

<span class="runin">Lessons learned.</span> The CSP defect passed every API test and failed in the first real browser, so a browser run is now part of testing. The T7 demo, the teardown and the README each had a bug that only a live account showed.

<span class="runin">Future work.</span> The M4 MCP bonus is deferred (`SRS.md` §6). Next: CloudWatch alarms, scheduled snapshots, a p95 load test and a decision on ADR-001.

<span class="runin">Conclusion.</span> All eight tests passed on the first stack, its teardown left nothing, and a 19 min 12 s README redeploy is where the browser defect was fixed and re-verified. That stack is stopped for the demo and torn down afterwards. Monitoring is the weakest part `[opinion]`: alarms come first before anyone relies on the service.

<h1 id="appendix-a" class="newpage app" data-num="A">Full architecture diagram</h1>

<figure class="plate">
<div class="side"><span class="num">Figure A1</span><span class="src">Source: <code>docs/05-diagrams/architecture-final-m3.puml</code></span></div>
<p class="cap">The repository’s full M3 deployment diagram, with every subnet, security group, container and storage path, as recorded in <code>M3_FINAL_DEPLOYMENT.md</code> [measured]. It is too dense for the body, so it is printed here at 132 mm so that it fits one page above 300 dpi.</p>
<img src="../05-diagrams/architecture-final-m3.png" alt="Full M3 deployment architecture: VPC with public and private subnets, the app and DB EC2 hosts with their containers, security groups, EBS volume, S3 bucket and gateway endpoint, and Cloudflare DNS.">
</figure>

<h1 id="appendix-b" class="newpage app" data-num="B">Durations and cost charts</h1>

<figure>
<div class="side"><span class="num">Figure B1</span><span class="src">Source: <code>M3_T3_PERSISTENCE.md</code>, <code>M3_T5_EBS_SNAPSHOT_RESTORE.md</code>, <code>M3_T8_FAILURE_RECOVERY.md</code> [measured]</span></div>
<p class="cap">The injected failure recovered in 29 s.</p>
<img src="../assets/figures/report-operational-durations.png" alt="Horizontal bar chart of measured operation durations in seconds, with a dashed line at the 300 s NFR-08 recovery target: T3 EC2 start plus DNS sync 319, T5 EBS snapshot 65, T3 container recreation 56, T3 EC2 stop 38, T8 fault to recovery 29 (highlighted), T5 cleanup 13, T5 read-only verify 4, T5 restore volume 4.">
</figure>

<figure>
<div class="side"><span class="num">Figure B2</span><span class="src">Source: <code>COST_ESTIMATE.md</code> §6.2; unit prices [source] [1]–[7], totals [estimated]</span></div>
<p class="cap">Storage that stays while the hosts are stopped costs more than the hosts: the two root volumes are the largest line.</p>
<img src="../assets/figures/report-cost-breakdown.png" alt="Horizontal bar chart of estimated project cost by resource in USD: EBS gp3 root volumes 1.92, EC2 app host 1.25, EBS gp3 data volume 1.20, EC2 DB host 0.62, public IPv4 0.30, S3 storage and requests 0.08, EBS snapshot 0.0027.">
</figure>

<h1 id="appendix-c" class="app" data-num="C">Team contributions</h1>

<div class="tcap"><div class="side"><span class="num">Table C1</span><span class="src">Source: <code>docs/08-report/CONTRIBUTION_LOG.md</code> [source]</span></div>Each member’s lead area and the Milestone A and B work the contribution log records against their name.</div>

<div class="t-team">

| Member | Lead area | Recorded contributions | Issue / PR |
|---|---|---|---|
| Ahmed Saleh | Solution Architect / Researcher | Day-0 governance; Proposal §§1–3; SRS review fixes and `R1`–`R8` / `T1`–`T8` mapping; Milestone B checkpoint evidence | #2, #9, #7, #34, #27 |
| Omar Mokhtar | AWS Compute & Networking | Initial architecture diagram; `VPC_NETWORKING.md`; CLI VPC/EC2 provisioning and T6 isolation checks; C4 diagrams; live 2-EC2 deployment | #3, #10, #19, #33, #21, #37, #26, #79 |
| Mohamed Abdelhady | Identity & Storage | Proposal §3 storage and IAM rationale; ADR-002 and `IAM_MATRIX.md` | #4, #12, #20 |
| Yomna Elmenawy | Docker & Deployment | Proposal §4.1 deployment plan; SRS review rewrite; API `Dockerfile`, `.dockerignore` and `compose.yaml` | #5, #11, #34, #24 |
| Mohamed Hany | Automation & Cost | M1 cost estimate and risk table; EC2 bootstrap, EBS Compose files, CI and recovery runbook | #6, #14, #25 |
| Sondous Adel | Testing & Documentation | Initial SRS: overview, `FR-01`–`FR-11`, `NFR-01`–`NFR-08`, data model, API contracts, traceability | #18, #34 |

</div>

<span class="runin">Milestone C (AI-assisted summary).</span> Draft PR #107 adds Milestone C rows recorded for Ahmed Saleh only: authentication and both user workflows (#47–#49); S3 presigned storage and the roster export (#50, #51, #90); the React UI (#52); Caddy and the two image improvements (#53, #54); the final deployment and DNS automation (#55); T1–T8 execution (#56–#61); cost and teardown (#62); the final diagram (#63); and the README with the fresh-clone redeploy (#64). The other members’ Milestone C rows remain the team’s action.

<h1 id="appendix-d" class="newpage app" data-num="D">Key commands (excerpt)</h1>

The full order is in `README.md` §3–§5: mounting `/mnt/db-data`, staging the offline DB artifacts through the bastion, and running `ec2-bootstrap.sh` on the DB host and then on the app host. The excerpt below shows the main commands from the repository root. `update_dns.sh --wait` can time out when the workstation holds a cached NXDOMAIN for the domain; public DNS may already resolve it.

```bash
# Provision (AWS CLI v2, us-east-1)
./infra/vpc/provision_vpc.sh
./infra/ec2/provision_ec2.sh
./infra/storage/provision_storage.sh
./infra/dns/update_dns.sh --wait

# Session lifecycle (DNS refresh needs UPDATE_DNS=true)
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

<h1 id="appendix-e" class="app" data-num="E">References</h1>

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
<li><span class="rn">[23]</span>Let’s Encrypt. Challenge types: HTTP-01. <a href="https://letsencrypt.org/docs/challenge-types/#http-01-challenge">https://letsencrypt.org/docs/challenge-types/#http-01-challenge</a> (ADR-006)</li>
<li><span class="rn">[24]</span>Caddy. Automatic HTTPS. <a href="https://caddyserver.com/docs/automatic-https">https://caddyserver.com/docs/automatic-https</a> (ADR-006)</li>
<li><span class="rn">[25]</span>Amazon Web Services. Elastic IP addresses. <a href="https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/elastic-ip-addresses-eip.html">https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/elastic-ip-addresses-eip.html</a> (ADR-006)</li>
<li><span class="rn">[26]</span>sslip.io. <a href="https://sslip.io/">https://sslip.io/</a> (ADR-006)</li>
</ol>
