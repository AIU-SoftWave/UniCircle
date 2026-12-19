# Milestone C Submission Checklist

> **Source of truth:** `CSE363_Cloud_Computing_Project_Updated.pdf` §7 *Milestone C — Final submission* (Week 14), §8 *Minimum verification and demonstration standard* and §9 *Presentation and individual assessment*.
> **Status values:** `present` (in the repository and verified), `human` (a team member must complete this step outside the repository).
> **Last updated:** 2026-12-20 · Issues [#67](https://github.com/AIU-SoftWave/UniCircle/issues/67), [#77](https://github.com/AIU-SoftWave/UniCircle/issues/77)

The specification asks for **one team package or repository link on Canvas** (repository accessible to the teaching team) containing everything below.

## 1. Milestone C package (§7)

| # | §7 Milestone C bullet | Satisfying path(s) in this repository | Status |
| :---: | :--- | :--- | :---: |
| 1 | Complete source code and requirements/dependencies; Dockerfile(s), `compose.yaml`, `.dockerignore` and `.env.example` | `src/api/` (.NET 10 API), `src/web/` (React + Vite + TypeScript), `src/api/Dockerfile`, `src/web/Dockerfile`, `infra/caddy/Dockerfile`, `compose.yaml`, `.dockerignore`, `src/api/.dockerignore`, `src/web/.dockerignore`, `.env.example` | `present` |
| 2 | Organized README with prerequisites, local startup, AWS deployment, testing, troubleshooting and teardown | `README.md` → *Operational Runbooks*: Prerequisites, Local Startup, AWS Deployment (steps 1–7), Testing & Verification (`T1`–`T8`), Troubleshooting, Teardown & Cost Cleanup | `present` |
| 3 | High-quality AWS architecture diagram showing users, EC2, VPC/subnets, security groups, IAM, EBS, S3 and data flows | `docs/05-diagrams/architecture-final-m3.png` (editable source `architecture-final-m3.puml`), verified against the live deployment in Issue #63 | `present` |
| 4 | Cloud configuration evidence (screenshots or non-sensitive command outputs), scripts, representative logs and backup/restore evidence | Evidence: `docs/07-verification/evidence/` (`milestone-b/`, `m3/55/`–`m3/62/`, `m3/64/`). Scripts: `infra/` (provisioning, ops, teardown). Records: `docs/07-verification/M3_*.md`. Backup/restore: `docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md` + `docs/07-verification/evidence/m3/58/` | `present` |
| 5 | Technical report of approximately 5–10 pages (excluding cover, references and appendices) | `docs/08-report/FINAL_REPORT.md` and `docs/08-report/FINAL_REPORT.pdf` (8-page body pp. 3–10; 15 pages total with cover, references, and appendices; PR #108 / Issue #65) | `present` |
| 6a | Test-case evidence | `docs/07-verification/TEST_RECORD_TEMPLATE.md` (`T1`–`T8` master matrix), `docs/07-verification/M3_T1_*.md`–`M3_T8_*.md`, raw captures under `docs/07-verification/evidence/m3/` | `present` |
| 6b | Cost analysis | `docs/06-operations/COST_ESTIMATE.md` (project scenario, 24×7 scenario, hidden charges, teardown) | `present` |
| 6c | Source references | `docs/08-report/FINAL_REPORT.md` (References section), `docs/04-adr/`, and `docs/06-operations/COST_ESTIMATE.md` (sources S1–S7) | `present` |
| 6d | Individual contribution table | `docs/08-report/CONTRIBUTION_LOG.md` (refreshed in this PR). **Milestone C rows are currently recorded for `@AbooSalh` only; every other member must add their own rows before submission.** | `present` |
| 6e | AI-assistance declaration | `docs/08-report/AI_DECLARATION.md` (includes Milestone C rows through Issues #65–#67) | `present` |

## 2. `T1`–`T8` matrix check (§8)

§8 requires each test record to contain the **goal, input/steps, expected output, actual result, pass/fail outcome, date and an evidence reference**.

| Test | Record | Required fields | Outcome | Date | Matrix evidence ref |
| :---: | :--- | :---: | :---: | :---: | :--- |
| `T1` Reachability | `docs/07-verification/M3_T1_REACHABILITY.md` | 7/7 present | `Pass` | 2026-12-17 | `M3_T1_REACHABILITY.md` |
| `T2` Container cooperation | `docs/07-verification/M3_T2_CONTAINER_COOPERATION.md` | 7/7 present | `Pass` | 2026-12-17 | `M3_T2_CONTAINER_COOPERATION.md` |
| `T3` Persistence | `docs/07-verification/M3_T3_PERSISTENCE.md` | 7/7 present | `Pass` | 2026-12-17 | `M3_T3_PERSISTENCE.md` |
| `T4` Storage protection | `docs/07-verification/M3_T4_STORAGE_PROTECTION.md` | 7/7 present | `Pass` | 2026-12-17 | `M3_T4_STORAGE_PROTECTION.md` |
| `T5` Recovery | `docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md` | 7/7 present | `Pass` | 2026-12-17 | `M3_T5_EBS_SNAPSHOT_RESTORE.md` |
| `T6` Security | `docs/07-verification/M3_T6_SECURITY_BOUNDARY_IAM.md` | 7/7 present | `Pass` | 2026-12-17 | `M3_T6_SECURITY_BOUNDARY_IAM.md` |
| `T7` Automation | `docs/07-verification/M3_T7_AWS_CLI_AUTOMATION.md` | 7/7 present | `Pass` | 2026-12-17 | `M3_T7_AWS_CLI_AUTOMATION.md` |
| `T8` Operational failure | `docs/07-verification/M3_T8_FAILURE_RECOVERY.md` | 7/7 present | `Pass` | 2026-12-17 | `M3_T8_FAILURE_RECOVERY.md` |

**Matrix result:** all eight mandatory rows in `docs/07-verification/TEST_RECORD_TEMPLATE.md` are `Pass` with a date, executor and evidence reference. The optional Bonus 1–4 row is now `Pass` (2026-12-20, see §4). The Bonus is not part of the Core Milestone C package.

## 3. Canvas submission (human)

| Step | Owner | Status | Deadline |
| :--- | :--- | :---: | :--- |
| Submit the repository link (or team package) on Canvas; confirm the repository is accessible to the teaching team | Team member with Canvas access | `human` | `____________________` *(the team fills this in from Canvas; §7 places Milestone C in Week 14)* |

> The deadline is intentionally left blank: it must come from Canvas, not from a guess.

## 4. Related course deliverables outside the §7 package

| Requirement | Path / owner | Status |
| :--- | :--- | :---: |
| Presentation deck | `docs/09-presentation/SLIDES.md`, `UniCircle_Final_Demo_CSE363.pdf`, `UniCircle_Final_Demo_CSE363.pptx` (18 slides, 14 min 30 s timed across all 6 members + 2 backup slides; PR #106 / Issue #66) | `present` |
| Optional Bonus (AI agent + remote MCP): self-check, verification matrix and demo video | `docs/07-verification/M4_BONUS_SELF_CHECK.md` (10/10 `[x]`), `docs/07-verification/M4_BONUS_DEMO_VIDEO.md`, video: <https://drive.google.com/file/d/1pUnPcep8votnMNaViV_NFe8c9dmTnuEu/view?usp=sharing> (Issue #77) | `present` |
| Final demonstration, 12–15 minutes, all six members participate (§9) | Runbook & speaker assignment merged in `docs/09-presentation/DEMO_RUNBOOK.md`; live 6-member rehearsal & final teardown after demo remain human steps | `human` |

## 5. Open items before this checklist is complete

- [x] #65 merged → rows 5 and 6c flipped to `present` with report links.
- [x] #66 merged → presentation deck flipped to `present` with deck/runbook links.
- [x] Milestone C AI-declaration rows updated for Issues #65–#67.
- [x] Optional Bonus closed (#77): demo video linked, self-check 10/10, Bonus row in `TEST_RECORD_TEMPLATE.md` set to `Pass`.
- [ ] Each team member adds their own Milestone C rows to `docs/08-report/CONTRIBUTION_LOG.md`.
- [ ] Live 6-member demo rehearsal held within 15 minutes (Issue #66) and final teardown run after the demo.
- [ ] The Canvas deadline above is filled in and the repository link is submitted on Canvas by the team.
