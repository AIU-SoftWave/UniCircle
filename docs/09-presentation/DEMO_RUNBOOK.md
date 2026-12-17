# CSE363 Final Demo Runbook

UniCircle Student Activity Hub · CSE363 Cloud Computing · 17 December 2026

This runbook is for the 12-15 minute final presentation. Every command below is taken from `README.md` or from a script under `infra/`; no flag is invented here. The file holds no domain, IP address, account ID, bucket name, token or password: values stay in the untracked `infra/config.env`, `infra/state.env` and `~/.aws/credentials`.

## 1. Roles

| Job | Owner |
|---|---|
| Terminal operator | Omar Mokhtar (`@Omaral-Mukhtar`) |
| Browser driver | Sondous Adel (`@Sondous-Adel`) |
| Timekeeper | Ahmed Saleh (`@AbooSalh`) |
| Screenshot fallback | Yomna Elmenawy (`@yomnaElmenawy`) |
| Question lead | the owner of the area, per section 6 |

## 2. T-30 minutes: start the lab and check health

1. Open the AWS Academy Learner Lab page and click **AWS Details**.
2. Copy the three credential values into `~/.aws/credentials` under the `[default]` profile.
3. Confirm the AWS CLI version: `aws --version` (expect `aws-cli/2.x`).
4. Confirm the session: `aws sts get-caller-identity --region us-east-1 --query Account --output text`.
5. Copy the operator config into the repo: `cp ~/.config/unicircle/config.env infra/config.env`.
6. Copy the saved resource state into the repo: `cp ~/.config/unicircle/state.env infra/state.env`.
7. Restrict both files: `chmod 600 infra/config.env infra/state.env`.
8. Read the venue's public IP: `MY_CIDR="$(curl -fsS https://checkip.amazonaws.com)/32"`.
9. Write it into the operator CIDR: `sed -i "s|^OPERATOR_CIDR=.*|OPERATOR_CIDR=\"${MY_CIDR}\"|" infra/config.env`.
10. Confirm the two settings: `grep -E '^(DEPLOY_MODE|UPDATE_DNS)=' infra/config.env` (expect `2-ec2` and `true`).
11. Start both hosts: `./infra/ec2/manage_instances.sh start` (the measured start total was 319 s).
12. Load the deployment values into this shell: `source infra/config.env && source infra/state.env`.
13. Check the public health endpoint: `curl -fsS --resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP" "https://$APP_DOMAIN/health"` (expect `200 {"status":"ok"}`).
14. Check the HTTP redirect: `curl -sS -o /dev/null -w "%{http_code}\n" --resolve "$APP_DOMAIN:80:$APP_PUBLIC_IP" "http://$APP_DOMAIN/health"` (expect `308`).
15. Open `https://<APP_DOMAIN>` in the demo browser and sign in as `student1@example.test` to warm the page and the certificate.
16. Open the deck PDF in a second tab and the screenshot fallback folder in a third.
17. Put both laptops on mains power and turn notifications off.
18. Give the browser driver the click path in section 3 and the timekeeper the timing table on slide 1.

If step 13 fails, do section 4 before touching the demo.

## 3. Live click path

Synthetic accounts only. The password is the team's untracked `SEED_USER_PASSWORD`; never say it, type it on screen, or copy it into the deck or this file.

1. Open `https://<APP_DOMAIN>`.
2. Sign in as `student1@example.test`.
3. Filter the activity list by one student family.
4. Open one activity and point at the capacity line.
5. Click **Register**.
6. Open **My registrations** and show the new row.
7. Sign out.
8. Sign in as `organizer1@example.test`.
9. Create an activity with a title, a family, a time, a venue and a capacity.
10. Edit that activity's capacity.
11. Upload a poster and wait for the confirmation.
12. Export the attendee roster and download the CSV.
13. Archive the activity.
14. Hand back to the deck for slide 6.

If any step stalls for more than ten seconds, stop clicking and go to section 4.

## 4. Fallbacks

| Trigger | One action | Then say |
|---|---|---|
| The IP or DNS changed | Rerun `./infra/ec2/manage_instances.sh start` (it refreshes `APP_PUBLIC_IP` and runs the DNS sync when `UPDATE_DNS=true`), or run `./infra/dns/update_dns.sh --wait` alone. | "The lab restarted, so the address moved; the start script is repointing it." |
| DNS still stale in the browser | Switch the laptop to a phone hotspot, which has a fresh resolver, or wait out the 60 s TTL. | "The record is DNS-only with a 60-second TTL, so this resolves in a moment." |
| You need a quick check without DNS | Use the `curl --resolve` check from step 13, or the Cloudflare DoH query `curl -fsS -H 'accept: application/dns-json' "https://cloudflare-dns.com/dns-query?name=$APP_DOMAIN&type=A"`. | "That is the resolver's negative cache, not the deployment." |
| The certificate is slow | Recheck step 13 every minute; Caddy retries the Let's Encrypt order on its own. | "Caddy is still issuing the certificate; the HTTP redirect already works." |
| The lab is down or credentials expired | Switch to the screenshot slides from the merged T1 and #52 evidence. | "The lab session dropped, so here is the recorded run." |
| A synthetic login fails | Register a fresh account with the Register form, using `demo.student@example.test`. | "Seeding is off in this environment, so we register the demo user live." |
| The poster upload fails | Show the merged #52 screenshot and name D1. | "This is the CSP defect we found; it was fixed in PR #104." |
| No internet at all | Show the deck PDF and the screenshot slides only. | "Offline, so we run the evidence slides." |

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
