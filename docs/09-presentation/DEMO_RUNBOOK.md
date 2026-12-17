# CSE363 Final Demo Runbook

UniCircle Student Activity Hub · CSE363 Cloud Computing · 17 December 2026

This runbook is for the 12-15 minute final presentation. Every AWS command below is taken from `README.md` or from a script under `infra/`; no flag is invented here. The file holds no domain, IP address, account ID, bucket name, token or password: values stay in the untracked `infra/config.env`, `infra/state.env` and `~/.aws/credentials`.

**One-time setup (outside README):** between sessions the operator files live in `~/.config/unicircle/config.env` and `~/.config/unicircle/state.env`. Steps 4-5 copy them into `infra/`; step 6 restricts them.

## 1. Roles and how the deck runs

| Job | Owner |
|---|---|
| Terminal operator | Omar Mokhtar (`@Omaral-Mukhtar`) |
| Browser driver and demo speaker | Sondous Adel (`@Sondous-Adel`) |
| Timekeeper | Ahmed Saleh (`@AbooSalh`) |
| Screenshot fallback | Yomna Elmenawy (`@yomnaElmenawy`) |
| Question lead | the owner of the area, per section 6 |

- Notes are read in **PowerPoint presenter view** on the presenting laptop (the PPTX), not from the PDF.
- The timekeeper follows the timing table in the slide 1 notes and signals at each target.
- Each speaker advances their own slides; during the live demo Sondous advances the deck and drives the browser.

## 2. T-30 minutes: start the lab and check health

1. Open the AWS Academy Learner Lab page and click **AWS Details**.
2. Copy the three credential values into `~/.aws/credentials` under the `[default]` profile.
3. Confirm the AWS CLI version: `aws --version` (expect `aws-cli/2.x`).
4. Copy the operator config into the repo: `cp ~/.config/unicircle/config.env infra/config.env`.
5. Copy the saved resource state into the repo: `cp ~/.config/unicircle/state.env infra/state.env`.
6. Restrict both files: `chmod 600 infra/config.env infra/state.env`.
7. Read the venue's public IP: `MY_CIDR="$(curl -fsS https://checkip.amazonaws.com)/32"`.
8. Write it into the operator CIDR: `sed -i "s|^OPERATOR_CIDR=.*|OPERATOR_CIDR=\"${MY_CIDR}\"|" infra/config.env`.
9. Confirm the two settings: `grep -E '^(DEPLOY_MODE|UPDATE_DNS)=' infra/config.env` (expect `2-ec2` and `true`).
10. Start both hosts: `./infra/ec2/manage_instances.sh start` (the measured start total was 319 s).
11. Re-load the refreshed values into this shell: `source infra/config.env && source infra/state.env`.
12. Check the public health endpoint: `curl -fsS --resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP" "https://$APP_DOMAIN/health"` (expect the body `{"status":"ok"}`).
13. Check the HTTP redirect: `curl -sS -o /dev/null -w "%{http_code}\n" --resolve "$APP_DOMAIN:80:$APP_PUBLIC_IP" "http://$APP_DOMAIN/health"` (expect `308`).
14. Open `https://<APP_DOMAIN>` and sign in as `student1@example.test`, then sign out.
15. Sign in as `organizer1@example.test`, create the activity **CSE363 Demo** (capacity 1, no poster), then sign out.
16. Open the PPTX in presenter view and the two backup screenshots from `docs/07-verification/evidence/m3/56/` and `docs/07-verification/evidence/m3/64/shots/` in a second window.
17. Put both laptops on mains power and turn notifications off.
18. Give Sondous the click path in section 3 and the timekeeper the timing table on slide 1.

If step 12 or 14 fails, do section 4 before touching the demo. If a seeded account cannot sign in, the stack must be redeployed with `SEED_SAMPLE_DATA=true` in the host env file (README steps 5a/5b) before the demo; the app has no sign-up page.

## 3. Live click path

Synthetic accounts only. The password is the team's untracked `SEED_USER_PASSWORD`; never say it, type it on screen, or copy it into the deck or this file. These are the same steps as slide 4.

1. Sign in as `student1@example.test`.
2. Open the activity **CSE363 Demo**.
3. Register for it.
4. Switch account: sign out, then sign in as `organizer1@example.test`.
5. Edit the activity's capacity.
6. Upload a poster.
7. Export the attendee roster.
8. Archive the activity.

If any step stalls for more than ten seconds, stop clicking and go to section 4.

## 4. Fallbacks

| Trigger | One action | Then say |
|---|---|---|
| The IP or DNS changed | Rerun `./infra/ec2/manage_instances.sh start` (it refreshes `APP_PUBLIC_IP` and runs the DNS sync when `UPDATE_DNS=true`), or run `./infra/dns/update_dns.sh --wait` alone. | "The lab restarted, so the address moved; the start script is repointing it." |
| DNS still stale in the browser | Switch the laptop to a phone hotspot, which has a fresh resolver, or wait out the 60 s TTL. | "The record is DNS-only with a 60-second TTL, so this resolves in a moment." |
| You need a quick check without DNS | Use the `curl --resolve` check from step 12, or the Cloudflare DoH query `curl -fsS -H 'accept: application/dns-json' "https://cloudflare-dns.com/dns-query?name=$APP_DOMAIN&type=A"`. | "That is the resolver's negative cache, not the deployment." |
| The certificate is slow | Recheck step 12 every minute; Caddy retries the Let's Encrypt order on its own. | "Caddy is still issuing the certificate; the HTTP redirect already works." |
| A seeded login fails | Switch to backup slides 17-18 (`docs/07-verification/evidence/m3/56/`, `docs/07-verification/evidence/m3/64/shots/`) and note that the stack needs a `SEED_SAMPLE_DATA=true` redeploy. | "The seeded demo accounts are not available, so here is the recorded run." |
| The student registration fails | Jump to backup slide 17 (student registration). | "Here is the recorded student run." |
| The organizer steps fail | Jump to backup slide 18 (organizer roster export). | "Here is the recorded organizer run." |
| The lab is down or credentials expired | Jump to backup slides 17-18. | "The lab session dropped, so here is the recorded run." |
| The poster upload fails | Show backup slide 18 and name D1. | "This is the CSP defect we found; it was fixed in PR #104." |
| No internet at all | Jump to backup slides 17-18. | "Offline, so we run the backup slides." |

## 5. After the demo

1. Stop both hosts: `./infra/ec2/manage_instances.sh stop`.
2. Confirm they are stopped: `./infra/ec2/manage_instances.sh status`.
3. Copy the refreshed state back: `cp infra/state.env ~/.config/unicircle/state.env`.
4. Close the Learner Lab session.

`stop` clears `APP_PUBLIC_IP` in `state.env` because the public IPv4 is ephemeral; that is expected.

## 6. Who answers which question

| Lead area | Member | Answers questions about |
|---|---|---|
| 1. Solution Architect / Researcher | Ahmed Saleh | the problem and users, ADRs, architecture choices, research findings, the 19 min 12 s redeploy |
| 2. AWS Compute & Networking | Omar Mokhtar | EC2 types and AZ, VPC and subnets, security groups, the 2 allowed and 3 blocked paths, IP and DNS behaviour, stop/start |
| 3. Identity & Storage | Mohamed Abdelhady | IAM and `LabInstanceProfile`, EBS and `/mnt/db-data`, S3 versioning and presigned URLs, snapshot and restore |
| 4. Docker & Deployment | Yomna Elmenawy | Dockerfile and image size, non-root runtime, Compose services and health checks, persistence, the failure drill |
| 5. Automation & Cost | Mohamed Hany | the AWS CLI script, teardown audit, the cost table and hidden charges, monitoring |
| 6. SRS Documentation | Sondous Adel | requirements, the two workflows, T1-T8 evidence, the report, the demo UI |

Rule: the owner answers first. Anyone else may add one sentence, then hand back.
