---
marp: true
size: 16:9
theme: m3
paginate: true
title: "A fresh clone deploys in 19 min 12 s"
description: "CSE363 final presentation and live demo, UniCircle Student Activity Hub"
---

<!-- _class: title -->
<!-- _footer: "Source: M3_FRESH_CLONE_REDEPLOY.md; TEST_RECORD_TEMPLATE.md" -->

# A fresh clone deploys in 19&nbsp;min&nbsp;12&nbsp;s, and all eight course tests pass

AIU CSE363 Cloud Computing · 17 December 2026

<!--
Owner: Ahmed Saleh (@AbooSalh) · target 20 s
Say: "A fresh clone deploys on AWS in 19 min 12 s, and all eight course tests pass."
Numbers: 19 min 12 s = 1152 s [measured]; all eight T1-T8 records are Pass, checked 2026-12-17 [measured]. Sources: docs/07-verification/M3_FRESH_CLONE_REDEPLOY.md; docs/07-verification/TEST_RECORD_TEMPLATE.md.

Timing plan, 18 slides (2 are backup), 870 s = 14 min 30 s:

| # | Speaker | Slide | Target s |
|---|---|---|---|
| 1 | Ahmed Saleh | Title claim | 20 |
| 2 | Ahmed Saleh | Problem and users | 50 |
| 3 | Ahmed Saleh | Architecture | 60 |
| 4 | Sondous Adel | Sequence and live demo | 150 |
| 5 | Omar Mokhtar | Allowed and blocked paths | 65 |
| 6 | Omar Mokhtar | Stop/start and IP change | 65 |
| 7 | Mohamed Abdelhady | IAM allowed vs denied | 45 |
| 8 | Mohamed Abdelhady | EBS survives recreate and restart | 45 |
| 9 | Mohamed Abdelhady | S3 versions and presigned URL | 45 |
| 10 | Mohamed Abdelhady | Snapshot and restore | 45 |
| 11 | Yomna Elmenawy | Image size, non-root, T2 | 50 |
| 12 | Yomna Elmenawy | Failure drill | 50 |
| 13 | Mohamed Hany | CLI automation and teardown | 45 |
| 14 | Mohamed Hany | Cost | 45 |
| 15 | Mohamed Hany | Research, T1-T8, D1 | 60 |
| 16 | Ahmed Saleh | Closing sentence | 30 |
| 17-18 | - | Backup screenshots | 0 |

Per member: Ahmed Saleh 160 s; Sondous Adel 150 s; Omar Mokhtar 130 s; Mohamed Abdelhady 180 s; Yomna Elmenawy 100 s; Mohamed Hany 150 s. Every member is above the 90 s minimum.

Hand-off: "First, the problem we set out to solve."
-->

---

<!-- _footer: "Source: docs/00-proposal/PROPOSAL.md §1; docs/02-srs/SRS.md §4.1 users.role" -->

# Students miss deadlines, organizers lose track of seat capacities

Revised files circulate as conflicting copies.

UniCircle is one hub for student families, activities and sign-ups.

- Students: find events, register
- Organizers: publish, upload posters, export rosters
- Admins: same as organizers, across all families

<!--
Owner: Ahmed Saleh (@AbooSalh) · target 50 s
Say: "Students miss deadlines, organizers lose track of seat capacities, and revised files circulate as conflicting copies. UniCircle is one hub that fixes all three, for student families, activities and sign-ups."
Numbers: 3 roles (Student, Organizer, Admin) [source: docs/02-srs/SRS.md §4.1 users.role]. Source: docs/00-proposal/PROPOSAL.md §1; docs/02-srs/SRS.md §4.1 users.role.
Hand-off: "Here is the shape of the deployment."
-->

---

<!-- _footer: "Source: M3_FINAL_DEPLOYMENT.md" -->

# Two EC2 hosts, one private database

![w:1136](../assets/figures/arch-slide.png)

<!--
Owner: Ahmed Saleh (@AbooSalh) · target 60 s
Say: "Two EC2 hosts in us-east-1a: the app host in the public subnet runs Caddy 2 and the .NET 10 API; the DB host in the private subnet runs PostgreSQL 16 on a dedicated gp3 volume. There is no NAT Gateway and no Elastic IP. Both hosts use LabInstanceProfile. The API reaches S3 over HTTPS through the internet gateway; only the private DB host's route table uses the S3 gateway endpoint."
Numbers: 2 EC2 hosts, 2 subnets, 0 NAT Gateways, 0 Elastic IPs [measured]. Source: docs/07-verification/M3_FINAL_DEPLOYMENT.md; infra/vpc/provision_vpc.sh (the endpoint is attached to the private route table only).
Hand-off: "Sondous, the two workflows and the live demo."
-->

---

<!-- _footer: "Source: M3_T1_REACHABILITY.md; M3_ORGANIZER_BROWSER_WORKFLOW.md" -->

# Two workflows, one demo: a student registers, an organizer publishes

**Student** `student1@example.test`: sign in → open activity → register

**Organizer** `organizer1@example.test`: sign in → edit capacity → upload poster → export roster → archive

<!--
Owner: Sondous Adel (@Sondous-Adel) · target 150 s (40 s sequence + 110 s live demo)
Say: "The SRS comes down to two workflows, and we run both live: the student signs in, opens the activity and registers; the organizer signs in, edits its capacity, uploads a poster, exports the roster of that same activity and archives it."
Before the talk: the activity CSE363 Demo is created as organizer1@example.test with capacity left for one student; the runbook T-30 steps do this.
Demo driver: open CSE363 Demo for the student, then the same activity for the organizer. The live steps are exactly runbook §3.
Fallback [opinion]: if the app fails, jump to backup slide 17 (student registration, docs/07-verification/evidence/m3/56/) or backup slide 18 (organizer roster export, docs/07-verification/evidence/m3/64/shots/), and keep the same narration.
Source: docs/07-verification/M3_T1_REACHABILITY.md; docs/07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md.
Hand-off: "Omar, the network boundary."
-->

---

<!-- _footer: "Source: M3_T6_SECURITY_BOUNDARY_IAM.md" -->

# Only two paths are open: browser to 443, and app to database 5432

<div class="columns">
  <div>
    <p class="label allowed">Allowed · 2</p>
    <ul>
      <li>443 browser → proxy</li>
      <li>5432 app → db</li>
    </ul>
  </div>
  <div>
    <p class="label blocked">Blocked · 3</p>
    <ul>
      <li>5432 from outside</li>
      <li>SSH outside the operator /32</li>
      <li>8080 from outside</li>
    </ul>
  </div>
</div>

<!--
Owner: Omar Mokhtar (@Omaral-Mukhtar) · target 65 s
Say: "Two paths are allowed: 443 from the browser and 5432 from the app to the database on the private subnet. Three are blocked: 5432 from outside in three variants, SSH from outside the operator /32, and 8080 from outside."
Numbers: 2 allowed, 3 blocked, 13/13 checks [measured]. Source: docs/07-verification/M3_T6_SECURITY_BOUNDARY_IAM.md.
Hand-off: "And the host lifecycle."
-->

---

<!-- _class: number -->
<!-- _footer: "Source: M3_T3_PERSISTENCE.md" -->

# A stop and start needs zero manual steps

<p class="display-number">0</p>

<p class="context">manual steps after an EC2 stop/start; stop 38&nbsp;s, start 239&nbsp;s, DNS sync 66&nbsp;s, start total 319&nbsp;s</p>

<!--
Owner: Omar Mokhtar (@Omaral-Mukhtar) · target 65 s
Say: "After a Learner Lab stop/start there are zero manual recovery steps. EC2 stop took 38 s, start with 2/2 status checks 239 s, DNS sync and propagation 66 s; the measured start total was 319 s. The sentinel poster's SHA-256 still matched."
Numbers: 0, 38, 239, 66, 319 s [measured]. Note: the 319 s start is a planned lifecycle operation, not a failure recovery, so it is not compared with the 300 s NFR-08 target. Source: docs/07-verification/M3_T3_PERSISTENCE.md.
Hand-off: "Mohamed Abdelhady, identity and storage."
-->

---

<!-- _footer: "Source: M3_T6_SECURITY_BOUNDARY_IAM.md" -->

# IAM lets the hosts list S3 and denies user creation

`s3 ls` → allowed

`iam create-user` → <span class="signal">AccessDenied</span>

IMDSv2 is required (verified on the app host).

<!--
Owner: Mohamed Abdelhady (@Slim-Hady) · target 45 s
Say: "With LabInstanceProfile, s3 ls is allowed, while iam create-user is denied with AccessDenied. IMDSv2 is required, and we verified that on the app host."
Numbers: the IAM pair is part of 13/13 checks [measured]. Source: docs/07-verification/M3_T6_SECURITY_BOUNDARY_IAM.md.
Hand-off: "The database data survives."
-->

---

<!-- _footer: "Source: M3_T3_PERSISTENCE.md" -->

# The database survives a container recreate and an EC2 stop/start

The sentinel activity and registration rows, stored on the gp3 volume at `/mnt/db-data`, survived both events, and the S3 poster's SHA-256 still matched.

<!--
Owner: Mohamed Abdelhady (@Slim-Hady) · target 45 s
Say: "The database is not in the container: it lives on the dedicated gp3 volume at /mnt/db-data. The sentinel activity and registration rows survived a container recreate of 56 s and an EC2 stop/start with zero manual recovery actions, and the poster's SHA-256 in S3 still matched."
Numbers: 56 s recreation, 0 manual recovery actions [measured]. Source: docs/07-verification/M3_T3_PERSISTENCE.md.
Hand-off: "S3 next."
-->

---

<!-- _footer: "Source: M3_T4_STORAGE_PROTECTION.md" -->

# S3 keeps both versions, signs a <span class="nb">15-minute</span> URL, and refuses the rest

- `v1 → v2`: 2 versions on the same key
- presigned GET: 200 inside 15&nbsp;min, denied after
- unsigned URL: 403

<!--
Owner: Mohamed Abdelhady (@Slim-Hady) · target 45 s
Say: "Uploading v2 leaves two versions on the same key. The presigned GET returns 200 inside its 15-minute lifetime and is denied after it. A direct unsigned URL returns 403, and all four Block Public Access flags are ON."
Numbers: 2 versions, 15 min, 403, 4/4 Block Public Access flags, 7/7 checks [measured]. Source: docs/07-verification/M3_T4_STORAGE_PROTECTION.md.
Hand-off: "And the backup drill."
-->

---

<!-- _class: number -->
<!-- _footer: "Source: M3_T5_EBS_SNAPSHOT_RESTORE.md" -->

# A <span class="nb">65-second</span> snapshot restores in 4&nbsp;seconds with the same 1303&nbsp;files

<p class="display-number">1303</p>

<p class="context">same file count, PG_VERSION 16 and sentinel SHA-256 match; snapshot 65&nbsp;s, restore 4&nbsp;s</p>

<!--
Owner: Mohamed Abdelhady (@Slim-Hady) · target 45 s
Say: "The snapshot took 65 s, the restore volume 4 s, and the read-only verify 4 s. The restored volume has the same file count, 1303 files, with PG_VERSION 16 and the sentinel SHA-256 matching the live volume. Cleanup took 13 s and verify_no_orphans.sh passed."
Numbers: 65, 4, 1303, 16, 4, 13 s [measured]. The files were not compared one by one: the restored count equals the live count. Source: docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md.
Hand-off: "Yomna, the containers."
-->

---

<!-- _class: number -->
<!-- _footer: "Source: M3_DOCKER_IMAGE_IMPROVEMENTS.md" -->

# The image drops from 1.33 GB to <span class="nb">189 MB</span> and stops running as root

<p class="display-number">189<span class="unit">&#8239;MB</span></p>

<p class="context">from 1.33 GB, about 86% smaller; the runtime user is uid 1654(app), not root</p>

<!--
Owner: Yomna Elmenawy (@yomnaElmenawy) · target 50 s
Say: "The image went from a single-stage sdk:10.0 at 1.33 GB to a multi-stage aspnet:10.0-alpine at 189 MB, about 86% smaller. The runtime user changed from uid 0 root to uid 1654 app. T2 also passed: proxy, api and db were all healthy, and api reached db across hosts on private 5432."
Numbers: 1.33 GB, 189 MB, about 86%, uid 0, uid 1654 [measured]; cold build 29.838 s to 27.020 s and warm rebuild 12.756 s [measured]; dotnet test 13/13 [measured]; T2 all containers healthy [measured]. Sources: docs/07-verification/M3_DOCKER_IMAGE_IMPROVEMENTS.md; docs/07-verification/M3_T2_CONTAINER_COOPERATION.md.
Hand-off: "What happens when a container dies."
-->

---

<!-- _footer: "Source: M3_T8_FAILURE_RECOVERY.md" -->

# A stopped database is detected in 4&nbsp;s, diagnosed in 11&nbsp;s, recovered in 29&nbsp;s

1. `docker stop unicircle-db-1`
2. 4&nbsp;s: detected, `/api/activities` returns 503
3. 11&nbsp;s: diagnosed from API logs and a status check
4. 29&nbsp;s: recovered, readiness returns 200

<!--
Owner: Yomna Elmenawy (@yomnaElmenawy) · target 50 s
Say: "We injected one fault by stopping the database container. It was detected in 4 s because /api/activities returned 503, diagnosed in 11 s from the API logs and describe-instance-status ok/ok, and recovered in 29 s with up -d --wait db and readiness 200."
Numbers: 4, 11, 29 s [measured]; NFR-08 target under 5 min = 300 s [source]. The 319 s EC2 start in T3 is a planned lifecycle operation, not a recovery, so it is not compared with this target. Source: docs/07-verification/M3_T8_FAILURE_RECOVERY.md.
Hand-off: "Mohamed Hany, automation and cost."
-->

---

<!-- _class: number -->
<!-- _footer: "Source: M3_T7_AWS_CLI_AUTOMATION.md; COST_ESTIMATE.md §6.5" -->

# One script runs 7 CLI operations, and the teardown audit leaves nothing behind

<p class="display-number">7</p>

<p class="context">AWS CLI operations across EC2, EBS and S3 from one script; the strict teardown audit leaves 0 resources</p>

<!--
Owner: Mohamed Hany (@muhammedhanii) · target 45 s
Say: "infra/ops/t7_cli_demo.sh --health ran seven AWS CLI v2 operations across EC2, EBS and S3, and verify_no_orphans.sh ran as well. The strict teardown audit left zero CSE363 resources."
Numbers: 7 operations, 3 services, 0 orphans [measured]. Source: docs/07-verification/M3_T7_AWS_CLI_AUTOMATION.md; docs/06-operations/COST_ESTIMATE.md §6.5.
Hand-off: "What it costs."
-->

---

<!-- _class: cost -->
<!-- _footer: "Source: COST_ESTIMATE.md §6" -->

# Root EBS volumes lead at $1.92

<p class="context">$5.37 of the $10 budget [estimated]</p>

![w:1136](../assets/figures/slide-cost-breakdown.png)

<!--
Owner: Mohamed Hany (@muhammedhanii) · target 45 s
Say: "The bars show the project scenario in USD across 15 sessions plus 1.5 months of storage retention: $5.37 in total, 53.7% of the $10 budget. The largest line is the two 8 GiB root EBS volumes at $1.92, then the app host at $1.25. Running 24x7 would be $28.58 a month. Unit prices come from sources S1-S7; the totals are estimates."
Numbers: USD, 15 sessions + 1.5 months retention; $1.92 largest line [estimated], $5.37 [estimated], 53.7% [estimated], $28.58/month for 24x7 [estimated]. Source: docs/06-operations/COST_ESTIMATE.md §6.2.
Hand-off: "What we learned."
-->

---

<!-- _class: research -->
<!-- _footer: "Source: M3_FINAL_DEPLOYMENT.md; M3_ORGANIZER_BROWSER_WORKFLOW.md" -->

# Learner Lab shaped the design; all eight tests pass, and D1 was a CSP wildcard

- Finding: no NAT or Elastic IP; DNS is the stable name
- Limitation: private DB stages images via the app host over SSH
- <span class="signal">D1</span>: invalid CSP wildcard; two regional sources fixed it

| M3_T1_REACHABILITY | M3_T2_CONTAINER_COOPERATION |
|---|---|
| M3_T3_PERSISTENCE | M3_T4_STORAGE_PROTECTION |
| M3_T5_EBS_SNAPSHOT_RESTORE | M3_T6_SECURITY_BOUNDARY_IAM |
| M3_T7_AWS_CLI_AUTOMATION | M3_T8_FAILURE_RECOVERY |

<!--
Owner: Mohamed Hany (@muhammedhanii) · target 60 s
Say: "Three findings. Learner Lab shaped the design: no NAT Gateway, no Elastic IP, and a DNS-only A record per ADR-006. The limitation is that the private DB host cannot pull images, so they are staged through the app host over SSH. The one real defect, D1, was an invalid CSP source, https://*.s3.*.amazonaws.com: the wildcard is only legal as the leftmost label, so Chromium blocked poster uploads. Listing the two regional endpoints fixed it in PR #104. The table lists the eight merged T1-T8 records, all Pass."
Numbers: D1 [measured]: the CSP source was invalid, and the two regional sources fixed it in PR #104. Sources: docs/07-verification/M3_FINAL_DEPLOYMENT.md; docs/07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md; docs/04-adr/ADR-006-public-dns-cloudflare.md; docs/07-verification/TEST_RECORD_TEMPLATE.md.
Hand-off: "Ahmed closes."
-->

---

<!-- _class: closing -->
<!-- _footer: "Source: M3_FRESH_CLONE_REDEPLOY.md; TEST_RECORD_TEMPLATE.md" -->

# The cloud is not the diagram; it is the 19&nbsp;min&nbsp;12&nbsp;s from clone to eight passing tests

<!--
Owner: Ahmed Saleh (@AbooSalh) · target 30 s
Say: "The cloud is not the diagram; it is the 19 min 12 s from clone to eight passing tests."
Numbers: 19 min 12 s [measured]; 8/8 tests Pass. Source: docs/07-verification/M3_FRESH_CLONE_REDEPLOY.md; docs/07-verification/TEST_RECORD_TEMPLATE.md.
Hand-off: none; stop and invite questions. The backup slides 17-18 are next if the demo needs them.
-->

---

<!-- _class: backup -->
<!-- _footer: "Source: docs/07-verification/evidence/m3/56/t1-05-my-registrations.png" -->

# The student's registration is confirmed in the app

![w:1136](backup-t1-registered.png)

<!--
Owner: Sondous Adel (@Sondous-Adel) · backup, target 0 s
Use only when the live student workflow fails. The screenshot is cropped to the My Registrations card from docs/07-verification/evidence/m3/56/t1-05-my-registrations.png.
Source: docs/07-verification/evidence/m3/56/t1-05-my-registrations.png. Hand-off: return to slide 4 when the app is back.
-->

---

<!-- _class: backup -->
<!-- _footer: "Source: docs/07-verification/evidence/m3/64/shots/05_roster_exported.png" -->

# The organizer's roster export downloads as a CSV

![w:1136](backup-roster-exported.png)

<!--
Owner: Sondous Adel (@Sondous-Adel) · backup, target 0 s
Use only when the live organizer workflow fails. The screenshot is cropped to the Attendee Roster Export (CSV) card from docs/07-verification/evidence/m3/64/shots/05_roster_exported.png (activity: Synthetic M3 Fresh-Clone Workshop; export ID: 0a12d330-80a1-480b-a3ea-247eb2d9dffb).
Source: docs/07-verification/evidence/m3/64/shots/05_roster_exported.png. Hand-off: return to slide 4 when the app is back.
-->
