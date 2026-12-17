# UniCircle — Final Discussion Rehearsal & Demo Fallback Runbook

> **Deck:** [`docs/09-presentation/UniCircle_Discussion_Deck_CSE363.pptx`](../09-presentation/UniCircle_Discussion_Deck_CSE363.pptx) (15 content slides + Slide 16 Demo Fallback Appendix; source [`docs/09-presentation/discussion-deck.json`](../09-presentation/discussion-deck.json))  
> **Companion Deck Reference:** See also [`docs/09-presentation/DEMO_RUNBOOK.md`](../09-presentation/DEMO_RUNBOOK.md) (PR `#106` 18-slide Marp deck)  
> **Target Duration:** `13:30` across 6 speakers (`1:30` safety buffer under the `15:00` CSE363 cap; every speaker `>= 2:00`, above the `90 s` individual minimum)  
> **Security Note:** This file contains zero raw EC2 IPs, operator CIDRs, domains, AWS Account IDs, tokens, or passwords. Real values live only in untracked `infra/config.env`, `infra/state.env`, `~/.config/unicircle/cloudflare.env`, and `~/.aws/credentials`.

---

## 1. 6-Member Speaking Order & Cumulative Timestamps (`0:00 → 13:30`)

| Order | Section | Slides | Speaker / Owner | GitHub | Lead Area | Duration | Cumulative Window | Handoff Cue |
| :---: | :--- | :---: | :--- | :--- | :--- | :---: | :---: | :--- |
| **1** | **Section 1: Problem & Architecture** | Slides 1–3 | **Ahmed Saleh** | `@AbooSalh` | 1. Solution Architect / Team Leader | `2:00` (`120 s`) | `0:00 → 2:00` | *"Now I will hand over to Yomna to walk through our live request path and run the end-to-end demo."* |
| **2** | **Section 2: Live Workflow & Demo** | Slides 4–5 *(+ Slide 16 Fallback)* | **Yomna Elmenawy** | `@yomnaElmenawy` | 4. Docker & Deployment | `3:00` (`180 s`) | `2:00 → 5:00` | *"That completes the live user workflow—now Mohamed Abdelhady will cover our containers, EBS persistence, and S3 storage controls."* |
| **3** | **Section 3: Docker & Storage** | Slides 6–8 | **Mohamed Abdelhady** | `@Slim-Hady` | 3. Identity & Storage | `2:30` (`150 s`) | `5:00 → 7:30` | *"Next, Omar will show how our VPC, security groups, and IAM boundaries enforce least privilege in T6."* |
| **4** | **Section 4: AWS Security** | Slides 9–10 | **Omar Mokhtar** | `@Omaral-Mukhtar` | 2. AWS Compute & Networking | `2:00` (`120 s`) | `7:30 → 9:30` | *"Next, Mohamed Hany will present our AWS CLI automation, failure recovery drill, and cost controls."* |
| **5** | **Section 5: Automation & Operations** | Slides 11–12 | **Mohamed Hany** | `@muhammedhanii` | 5. Automation & Cost | `2:00` (`120 s`) | `9:30 → 11:30` | *"Finally, Sondous will synthesize our T1–T8 validation matrix, ADR research trade-offs, and honest limitations."* |
| **6** | **Section 6: Validation, Research & Limitations** | Slides 13–15 | **Sondous Adel** | `@Sondous-Adel` | 6. Testing & Documentation | `2:00` (`120 s`) | `11:30 → 13:30` | *"Thank you—we are ready for your questions."* |
| — | **Buffer / Q&A Transition** | — | All 6 Owners | — | Lead owner answers first | `1:30` (`90 s`) | `13:30 → 15:00` | Panel Q&A begins on time |

### Rehearsal Rules
- Present using **PowerPoint Presenter View** on [`UniCircle_Discussion_Deck_CSE363.pptx`](../09-presentation/UniCircle_Discussion_Deck_CSE363.pptx) so every speaker sees their exact `[measured]` / `[estimated]` numbers, talking points, and handoff cue in the speaker notes.
- Every content slide (Slides 2–16) displays its **Section Header & Speaker/Owner Name** in the top-right badge so transitions stay unmistakable without verbal confusion (Slide 1 is a clean team cover).
- **Timekeeper (`Ahmed Saleh`):** Give a silent hand signal at `30 s` remaining in each section and at `0:00`.

---

## 2. Pre-Discussion EC2 Startup & Verification Checklist (`T-30 min`)

Run these steps 30 minutes before the discussion on the operator workstation (`Omar Mokhtar`):

1. **Refresh AWS Academy Learner Lab Credentials:**
   - Start the Learner Lab session, open **AWS Details**, and update `~/.aws/credentials` (`[default]`).
   - Verify CLI v2 and active STS session:
     ```bash
     aws --version
     aws sts get-caller-identity --region us-east-1 --query Account --output text
     ```
2. **Load Untracked Operator Config & Refresh Venue Operator IP:**
   ```bash
   cp ~/.config/unicircle/config.env infra/config.env
   cp ~/.config/unicircle/state.env infra/state.env
   chmod 600 infra/config.env infra/state.env

   MY_CIDR="$(curl -fsS https://checkip.amazonaws.com)/32"
   sed -i "s|^OPERATOR_CIDR=.*|OPERATOR_CIDR=\"${MY_CIDR}\"|" infra/config.env
   grep -E '^(DEPLOY_MODE|UPDATE_DNS)=' infra/config.env   # Expect: 2-ec2 and true
   ```
3. **Start Both EC2 Instances (Automatic IP, SG `/32` & DNS Refresh):**
   ```bash
   ./infra/ec2/manage_instances.sh start
   source infra/config.env && source infra/state.env
   ```
   - `manage_instances.sh start` boots `unicircle-db-ec2` first, then `unicircle-app-ec2`, refreshes `APP_PUBLIC_IP` in `infra/state.env`, rotates `<OPERATOR_IP>/32` in `sg-app`, and invokes `./infra/dns/update_dns.sh --wait` when `UPDATE_DNS="true"` (measured total start + DNS sync: `319 s` in `M3_T3_PERSISTENCE.md`).
4. **Refresh SSH Host Key & Verify Public HTTPS + Internal SSH Loopback Tunnel:**
   ```bash
   # Refresh known_hosts for the new ephemeral public IPv4
   ssh-keygen -R "$APP_PUBLIC_IP" 2>/dev/null || true
   ssh-keyscan -H "$APP_PUBLIC_IP" >> ~/.ssh/known_hosts

   # Public HTTPS liveness, HTTP redirect, and blocked public readiness
   curl -fsS --resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP" "https://$APP_DOMAIN/health"
   # Expected: {"status":"ok"}
   curl -sS -o /dev/null -w "%{http_code}\n" --resolve "$APP_DOMAIN:80:$APP_PUBLIC_IP" "http://$APP_DOMAIN/health"
   # Expected: 308
   curl -sS -o /dev/null -w "%{http_code}\n" --resolve "$APP_DOMAIN:443:$APP_PUBLIC_IP" "https://$APP_DOMAIN/health/ready"
   # Expected: 404

   # Open SSH loopback tunnel for internal /health/ready demo (keep open in terminal tab)
   ssh -n -i "$KEY_PATH" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new \
     -N -L 18080:127.0.0.1:8080 "ec2-user@$APP_PUBLIC_IP" &
   TUNNEL_PID=$!
   sleep 2
   curl -fsS http://127.0.0.1:18080/health/ready
   # Expected: {"status":"ready","database":"ok"}
   ```
5. **Pre-Stage Synthetic Demo Activity in Browser:**
   - Open `https://<APP_DOMAIN>` in a clean browser profile (never display real passwords or terminal secrets on screen).
   - Sign in as `organizer1@example.test`, create & publish **`CSE363 Demo`** (capacity `1`, no poster yet), then sign out.
   - Verify `student1@example.test` can sign in and see **`CSE363 Demo`**, then sign out so the live demo starts cleanly at `/login`.
6. **Stage Presentation & Backup Windows:**
   - Open [`docs/09-presentation/UniCircle_Discussion_Deck_CSE363.pptx`](../09-presentation/UniCircle_Discussion_Deck_CSE363.pptx) in Presenter View.
   - Keep [`docs/09-presentation/backup-roster-exported.png`](../09-presentation/backup-roster-exported.png) open in a secondary window in case the panel asks to see the organizer CSV export screenshot during fallback.
   - Plug laptops into power and enable Do Not Disturb.

---

## 3. Exact 10-Second Demo Fallback Trigger (Jump to Slide 16)

**Hard Rule:** Never spend presentation time debugging DNS, Wi-Fi, or AWS Learner Lab timeouts live.

### Trigger Conditions
Activate the fallback **immediately** if **any** of the following occurs during Section 2 (Slides 4–5):
1. Any `curl`, SSH loopback check, login, registration, poster upload, or CSV export **stalls for more than `10 seconds`** or returns an unexpected `5xx` / timeout.
2. The AWS Academy Learner Lab session auto-stops or rotates the ephemeral public IPv4 mid-demo.
3. Venue Wi-Fi or local DNS resolver caches `NXDOMAIN` and switching to a phone hotspot takes longer than `10 seconds`.

### Exact 3-Step Execution
1. **Stop clicking / typing** at the 10-second mark (timekeeper signals if needed).
2. **Jump straight to Slide 16:** In PowerPoint Presenter View, type **`16`** then press **`Enter`** (displays **Slide 16 — Demo Fallback Appendix: Redacted Live-Verified Output** with the verified T1 table and Playwright registration screenshot).
3. **Deliver the calm 1-sentence bridge & narrate Slide 16:**
   > *"The venue network / Learner Lab session hit a connectivity delay, so instead of burning Q&A time debugging, I am switching to Slide 16 to walk through our redacted live-verified capture from 17 December 2026."*
4. **Return smoothly to Section 3:** After finishing the 6-row walkthrough (~60 s), type **`6`** then **`Enter`** in PowerPoint to jump straight to Slide 6 and hand off cleanly to **Mohamed Abdelhady**.

---

## 4. Post-Discussion Shutdown & Final Teardown Hygiene

### Immediately After Discussion (Conserve Learner Lab Credits)
```bash
kill "$TUNNEL_PID" 2>/dev/null || true
./infra/ec2/manage_instances.sh stop
./infra/ec2/manage_instances.sh status   # Confirm both hosts show state: stopped
cp infra/state.env ~/.config/unicircle/state.env
```

### Final Course Cleanup (Once Grading Is Confirmed)
Because stopped EBS volumes still accrue `~$2.08/month` (`26 GiB × $0.08/GiB-month` `[estimated]`), execute full teardown once grading is complete:
```bash
./infra/dns/update_dns.sh --delete
./infra/teardown.sh
./infra/ops/verify_no_orphans.sh         # Must exit 0 with RESULT: PASS
```
