# Project Idea Decision Matrix & Kickoff Alignment

> **Milestone:** M0 Kickoff -> M1 Proposal (`Sat 2026-12-05`)  
> **Organization:** `AIU-SoftWave` · **Tracked In:** Issue #1 (Idea & Repo Name Vote), Issue #2 (Tech Stack Preferences), Issue #3 (Lead Area Claim)

This document helps our 6-student **CSE363 Cloud Computing** team compare candidate project ideas objectively, propose additional teammate ideas, vote on the final project scope & repository name, and assign the 6 Lead Areas before drafting the Milestone 1 Proposal.

---

## 1. Candidate Ideas Scoring Matrix

Score each criterion from **1 (Low)** to **5 (High)** during kickoff. All candidates naturally support **two core workflows**, **EBS-backed transactional data**, **S3-backed file/media storage**, **HTTPS deployment on AWS Academy Learner Lab**, and an **optional M4 AI Agent & MCP Bonus**.

| # | Candidate Project Idea | Problem Fit & Campus Relevance (1–5) | Natural EBS + S3 Storage Fit (1–5) | 2-Workflow MVP Clarity (1–5) | Demo & T1–T8 Testability (1–5) | Optional M4 MCP Bonus Fit (1–5) | Total (/25) | Notes / Key Objects Stored in S3 |
| :-: | :--- | :-: | :-: | :-: | :-: | :-: | :-: | :--- |
| **1** | **Campus Lab Equipment Booking Hub** | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | Equipment photos, checkout/return inspection images, lab safety PDFs |
| **2** | **Campus Lost-and-Found Claim Desk** | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | Found-item photos, claim verification attachments |
| **3** | **Academic Advising Appointment & Document Portal** | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | Study plan PDFs, synthetic transcript/form uploads, meeting notes |
| **4** | **Campus Event Registration Hub** | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | Event posters/banners, speaker slides, generated ticket/QR assets |
| **5** | *[Teammate Idea — Add via PR or Issue #1]* | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | *TBD* | *[Describe S3 objects & EBS records]* |

---

## 2. Kickoff Voting Instructions (Issue #1)

1. **Propose Alternatives (Optional):** Any teammate may add a row (Option 5+) by commenting on **Issue #1** before the vote closes.
2. **Cast Your Vote in Issue #1:** Each of the 6 team members replies on **Issue #1** with:
   - **Top 2 Idea Choices** (1st choice = 2 points, 2nd choice = 1 point)
   - **Preferred Public Repository Name** under `AIU-SoftWave` (short, kebab-case, e.g., `cse363-<short-name>`)
   - **Optional Tech Stack Preferences** (recorded separately in **Issue #2** — all final stack choices are documented in Week 12 ADRs, not assumed upfront)
3. **Decision Rule:** Highest total score wins. In case of a tie, the team discusses trade-offs for 10 minutes and holds a runoff vote.
4. **Lock-In:** Once decided, update `README.md`, rename/create `AIU-SoftWave/<repo-name>`, and populate [`docs/00-proposal/PROPOSAL.md`](./PROPOSAL.md) before **Sat 2026-12-05**.

---

## 3. Six Lead Areas Claim Table (Issue #3)

Every teammate owns **one primary Lead Area** while contributing across issues/PRs as needed. Claim your preferred area in **Issue #3**:

| Lead Area | Primary Ownership & Deliverables | Assigned Member | GitHub Handle | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Area 1 — Solution Architect & Researcher** | Repo governance, ADRs (`docs/04-adr/`), PlantUML PNG diagrams (`docs/05-diagrams/`), AWS design review | Team Leader | `@AbooSalh` | **Assigned** |
| **Area 2 — Application Engineering** | Core web app workflows (`R1`, `R6`), SRS (`docs/02-srs/`), API contracts, synthetic seed data | *TBD via Issue #3* | *TBD* | Open |
| **Area 3 — Containerization & Compose** | Multi-service `Dockerfile`s, `compose.yaml`, healthchecks, non-root hardening (`R6`) | *TBD via Issue #3* | *TBD* | Open |
| **Area 4 — AWS Cloud, Storage & HTTPS** | EC2 (`LabInstanceProfile`), VPC/SG, EBS mount, S3 integration, reverse proxy & TLS (`R1`–`R5`, `R7`) | *TBD via Issue #3* | *TBD* | Open |
| **Area 5 — QA, Verification & Resilience** | Test suite, `T1–T8` verification records (`docs/07-verification/`), T8 failure simulation (`R8`) | *TBD via Issue #3* | *TBD* | Open |
| **Area 6 — Documentation, Report & Slides** | Proposal polish, final report, slides, `CONTRIBUTION_LOG.md`, `AI_DECLARATION.md` (`R8`) | *TBD via Issue #3* | *TBD* | Open |

> **Team Roster Pending Area Assignment (Issue #3):** `@yomnaElmenawy`, `@Omaral-Mukhtar`, `@muhammedhanii`, `@Slim-Hady`, `@Sondous-Adel`.
