---
marp: true
size: 16:9
theme: m3
paginate: true
title: "UniCircle runs on AWS from a fresh clone in 19 min 12 s"
description: "CSE363 final presentation and live demo, UniCircle Student Activity Hub"
---

<!-- _class: title -->
<!-- _footer: "Source: M3_FRESH_CLONE_REDEPLOY.md; TEST_RECORD_TEMPLATE.md" -->

# UniCircle runs on AWS from a fresh clone in 19 min 12 s and passed all eight course tests

AIU CSE363 Cloud Computing · 17 December 2026

<!--
Owner: Ahmed Saleh (@AbooSalh) · target 20 s
Say: "UniCircle runs on AWS from a fresh clone in 19 min 12 s, and it passed all eight course tests."
Numbers: 19 min 12 s = 1152 s [measured]; all eight T1-T8 records are Pass, checked 2026-12-17 [measured]. Sources: docs/07-verification/M3_FRESH_CLONE_REDEPLOY.md; docs/07-verification/TEST_RECORD_TEMPLATE.md.

Timing plan, 17 slides, 870 s = 14 min 30 s:

| # | Speaker | Slide | Target s |
|---|---|---|---|
| 1 | Ahmed Saleh | Title claim | 20 |
| 2 | Ahmed Saleh | Problem and users | 50 |
| 3 | Ahmed Saleh | Architecture | 60 |
| 4 | Sondous Adel | Two SRS workflows | 45 |
| 5 | Sondous Adel | Live demo | 105 |
| 6 | Omar Mokhtar | Allowed and blocked paths | 65 |
| 7 | Omar Mokhtar | Stop/start and IP change | 65 |
| 8 | Mohamed Abdelhady | IAM allowed vs denied | 45 |
| 9 | Mohamed Abdelhady | EBS survives recreate and restart | 45 |
| 10 | Mohamed Abdelhady | S3 versions and presigned URL | 45 |
| 11 | Mohamed Abdelhady | Snapshot and restore | 45 |
| 12 | Yomna Elmenawy | Image size and non-root | 50 |
| 13 | Yomna Elmenawy | Failure drill | 50 |
| 14 | Mohamed Hany | CLI automation and teardown | 45 |
| 15 | Mohamed Hany | Cost | 45 |
| 16 | Mohamed Hany | Research, limitations, D1 | 60 |
| 17 | Ahmed Saleh | Closing sentence | 30 |

Per member: Ahmed Saleh 160 s; Sondous Adel 150 s; Omar Mokhtar 130 s; Mohamed Abdelhady 180 s; Yomna Elmenawy 100 s; Mohamed Hany 150 s. Every member is above the 90 s minimum.

Hand-off: "First, the problem we set out to solve."
-->

---

<!-- _footer: "Source: docs/00-proposal/PROPOSAL.md §1; docs/02-srs/SRS.md" -->

# Students miss deadlines, organizers lose track of seat capacities

Revised files circulate as conflicting copies.

UniCircle is one hub for student families, activities and sign-ups.

- Students: find events, register
- Organizers: publish, upload posters, export rosters
- Admins: manage families and access

<!--
Owner: Ahmed Saleh (@AbooSalh) · target 50 s
Say: "Students miss deadlines, organizers lose track of seat capacities, and revised files circulate as conflicting copies. UniCircle is one hub that fixes all three, for student families, activities and sign-ups."
Numbers: 3 actors (Student, Organizer, Admin) [source: docs/02-srs/SRS.md, actor table]. Source: docs/00-proposal/PROPOSAL.md §1; docs/02-srs/SRS.md.
Hand-off: "Here is the shape of the deployment."
-->

---

<!-- _footer: "Source: M3_FINAL_DEPLOYMENT.md" -->

# Two EC2 hosts, one private database

![w:1136](../assets/figures/arch-slide.png)

<!--
Owner: Ahmed Saleh (@AbooSalh) · target 60 s
Say: "Two EC2 hosts in us-east-1a: the app host in the public subnet runs Caddy 2 and the .NET 10 API; the DB host in the private subnet runs PostgreSQL 16 on a dedicated gp3 volume. There is no NAT Gateway and no Elastic IP. Both hosts use LabInstanceProfile."
Numbers: 2 EC2 hosts, 2 subnets, 0 NAT Gateways, 0 Elastic IPs [measured]. Source: docs/07-verification/M3_FINAL_DEPLOYMENT.md.
Hand-off: "Sondous, the two workflows."
-->

---

<!-- _footer: "Source: M3_T1_REACHABILITY.md; M3_ORGANIZER_BROWSER_WORKFLOW.md" -->

# Two SRS workflows carry the demo: a student registers, an organizer publishes

**Student:** sign in → browse → register

**Organizer:** create → edit capacity → upload poster → export roster → archive

<!--
Owner: Sondous Adel (@Sondous-Adel) · target 45 s
Say: "The SRS comes down to two workflows we show today: a student signs in, browses and registers; an organizer signs in, creates an activity, edits capacity, uploads a poster, exports the roster and archives."
Numbers: 2 workflows; the organizer path has 6 steps [measured in the browser run]. Source: docs/07-verification/M3_T1_REACHABILITY.md; docs/07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md.
Hand-off: "Now the live demo."
-->

---

<!-- _footer: "Source: M3_T1_REACHABILITY.md; M3_ORGANIZER_BROWSER_WORKFLOW.md" -->

# Both workflows run live: a student registers, an organizer exports the roster

- `student1@example.test`: sign in, open an activity, register
- `organizer1@example.test`: create, upload poster, export CSV

<!--
Owner: Sondous Adel (@Sondous-Adel) · target 105 s
Say: "The student account registers for an activity; the organizer account creates one, uploads a poster and exports the roster CSV."
Accounts: student1@example.test and organizer1@example.test [source: README.md, synthetic seeded accounts; never a real address]. The password comes from the team's untracked env file, not from this deck.
Fallback [opinion]: if the app or the upload fails, show the cropped T1 and organizer screenshots from the merged evidence (docs/07-verification/evidence/m3/56/ and docs/07-verification/evidence/m3/64/shots/) and keep the same narration.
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

<p class="context">manual steps after an EC2 stop/start; stop 38 s, start 239 s, DNS sync 66 s, start total 319 s</p>

<!--
Owner: Omar Mokhtar (@Omaral-Mukhtar) · target 65 s
Say: "After a Learner Lab stop/start there are zero manual recovery steps. EC2 stop took 38 s, start with 2/2 status checks 239 s, DNS sync and propagation 66 s; the measured start total was 319 s. The sentinel poster's SHA-256 still matched."
Numbers: 0, 38, 239, 66, 319 s [measured]. Source: docs/07-verification/M3_T3_PERSISTENCE.md.
Hand-off: "Mohamed Abdelhady, identity and storage."
-->

---

<!-- _footer: "Source: M3_T6_SECURITY_BOUNDARY_IAM.md" -->

# IAM allows S3 listing through LabInstanceProfile and denies user creation

`s3 ls` → allowed

`iam create-user` → <span class="signal">AccessDenied</span>

IMDSv2 is required on both hosts.

<!--
Owner: Mohamed Abdelhady (@Slim-Hady) · target 45 s
Say: "With LabInstanceProfile, s3 ls is allowed, while iam create-user is denied with AccessDenied. IMDSv2 is required, so the instance metadata service cannot be reached the old way."
Numbers: the IAM pair is part of 13/13 checks [measured]. Source: docs/07-verification/M3_T6_SECURITY_BOUNDARY_IAM.md.
Hand-off: "The database data survives."
-->

---

<!-- _footer: "Source: M3_T3_PERSISTENCE.md" -->

# The database survives a container recreate and an EC2 stop/start

The sentinel poster's SHA-256 matched after both events, on the gp3 volume at `/mnt/db-data`.

<!--
Owner: Mohamed Abdelhady (@Slim-Hady) · target 45 s
Say: "The database is not in the container: it lives on the dedicated gp3 volume at /mnt/db-data. The sentinel poster's SHA-256 matched after a container recreate of 56 s and after an EC2 stop/start, with zero manual recovery actions."
Numbers: 56 s recreation, 0 manual recovery actions [measured]. Source: docs/07-verification/M3_T3_PERSISTENCE.md.
Hand-off: "S3 next."
-->

---

<!-- _footer: "Source: M3_T4_STORAGE_PROTECTION.md" -->

# S3 keeps both versions, signs a 15-minute URL, and refuses the rest

- `v1 → v2`: 2 versions on the same key
- presigned GET: 200 inside 15 min, denied after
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

# A 65-second snapshot restores in 4 seconds, and all 1303 files match

<p class="display-number">1303</p>

<p class="context">files matched on the restored volume: PG_VERSION 16 and the sentinel SHA-256; snapshot 65 s, restore 4 s</p>

<!--
Owner: Mohamed Abdelhady (@Slim-Hady) · target 45 s
Say: "The snapshot took 65 s, the restore volume 4 s, and the read-only verify 4 s: 1303 files, PG_VERSION 16 and the sentinel SHA-256 all matched. Cleanup took 13 s and verify_no_orphans.sh passed."
Numbers: 65, 4, 1303, 16, 4, 13 s [measured]. Source: docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md.
Hand-off: "Yomna, the containers."
-->

---

<!-- _class: number -->
<!-- _footer: "Source: M3_DOCKER_IMAGE_IMPROVEMENTS.md" -->

# The image drops from 1.33 GB to 189 MB and stops running as root

<p class="display-number">189 MB</p>

<p class="context">from 1.33 GB, about 86% smaller; the runtime user is uid 1654(app), not root</p>

<!--
Owner: Yomna Elmenawy (@yomnaElmenawy) · target 50 s
Say: "The image went from a single-stage sdk:10.0 at 1.33 GB to a multi-stage aspnet:10.0-alpine at 189 MB, about 86% smaller. The runtime user changed from uid 0 root to uid 1654 app."
Numbers: 1.33 GB, 189 MB, about 86%, uid 0, uid 1654 [measured]; cold build 29.838 s to 27.020 s and warm rebuild 12.756 s [measured]; dotnet test 13/13 [measured]. Source: docs/07-verification/M3_DOCKER_IMAGE_IMPROVEMENTS.md.
Hand-off: "What happens when a container dies."
-->

---

<!-- _footer: "Source: M3_T8_FAILURE_RECOVERY.md" -->

# A stopped database is detected in 4 s, diagnosed in 11 s, recovered in 29 s

1. `docker stop unicircle-db-1`
2. 4 s: detected, `/api/activities` returns 503
3. 11 s: diagnosed from API logs and a status check
4. 29 s: recovered, readiness returns 200

<!--
Owner: Yomna Elmenawy (@yomnaElmenawy) · target 50 s
Say: "We injected one fault by stopping the database container. It was detected in 4 s because /api/activities returned 503, diagnosed in 11 s from the API logs and describe-instance-status ok/ok, and recovered in 29 s with up -d --wait db and readiness 200."
Numbers: 4, 11, 29 s [measured]; NFR-08 target under 5 min = 300 s [source]. Source: docs/07-verification/M3_T8_FAILURE_RECOVERY.md.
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

<!-- _footer: "Source: COST_ESTIMATE.md §6" -->

# $5.37 keeps us under the $10 budget

![w:1136](../assets/figures/slide-cost-breakdown.png)

<!--
Owner: Mohamed Hany (@muhammedhanii) · target 45 s
Say: "The project scenario is $5.37: 15 sessions of 4 hours, 60 hours of runtime, and 1.5 months of retention. That is 53.7% of the $10 budget. Running 24x7 would be $28.58 a month. Unit prices come from sources S1-S7; the totals are estimates."
Numbers: $5.37 [estimated], 53.7% [estimated], $28.58/month for 24x7 [estimated]. Source: docs/06-operations/COST_ESTIMATE.md §6.
Hand-off: "What we learned."
-->

---

<!-- _footer: "Source: M3_ORGANIZER_BROWSER_WORKFLOW.md; ADR-006; M3_FINAL_DEPLOYMENT.md" -->

# Learner Lab shaped the design; the real defect was a CSP wildcard

- Finding: no NAT Gateway or Elastic IP; DNS is the stable name
- Limitation: the private DB host stages images offline through the bastion
- <span class="signal">D1</span>: the CSP source `*.s3.*.amazonaws.com` is invalid; two regional sources fixed it

<!--
Owner: Mohamed Hany (@muhammedhanii) · target 60 s
Say: "Three findings. Learner Lab shaped the design: no NAT Gateway, no Elastic IP, and a DNS-only A record per ADR-006. The limitation is that the private DB host cannot pull images, so they are staged offline through the bastion. The one real defect, D1, was an invalid CSP source, https://*.s3.*.amazonaws.com: the wildcard is only legal as the leftmost label, so Chromium blocked poster uploads. Listing the two regional endpoints fixed it in PR #104."
Numbers: D1 [measured]: the CSP source was invalid, and the two regional sources fixed it in PR #104. Source: docs/07-verification/M3_ORGANIZER_BROWSER_WORKFLOW.md; docs/04-adr/ADR-006-public-dns-cloudflare.md; docs/07-verification/M3_FINAL_DEPLOYMENT.md.
Hand-off: "Ahmed closes."
-->

---

<!-- _class: closing -->
<!-- _footer: "Source: M3_FRESH_CLONE_REDEPLOY.md; TEST_RECORD_TEMPLATE.md" -->

# The cloud is not the diagram; it is the 19 min 12 s from clone to eight passing tests

<!--
Owner: Ahmed Saleh (@AbooSalh) · target 30 s
Say: "The cloud is not the diagram; it is the 19 min 12 s from clone to eight passing tests."
Numbers: 19 min 12 s [measured]; 8/8 tests Pass. Source: docs/07-verification/M3_FRESH_CLONE_REDEPLOY.md; docs/07-verification/TEST_RECORD_TEMPLATE.md.
Hand-off: none; stop and invite questions.
-->
