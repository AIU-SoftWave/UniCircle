# Contributing Guide

Welcome to the **AIU-SoftWave CSE363 Cloud Computing** project repository! This guide defines how our 6-student team collaborates cleanly, tracks every requirement (`R1`–`R8`) and verification test (`T1`–`T8`), and keeps the repository audit-ready for grading.

> [!NOTE]
> All technology stack choices (programming language, framework, database, reverse proxy, and optional MCP stack) are intentionally **undecided on Day 0** and will be selected collaboratively at team kickoff and formalized in Week 12 ADRs (`docs/04-adr/`). Keep governance and workflow practices stack-agnostic.

---

## 1. Issue-First Workflow

All work starts with a GitHub Issue—no silent or untracked pushes to `main`.

1. Pick an existing issue (or create one using the templates in `.github/ISSUE_TEMPLATE/`).
2. Assign yourself and confirm the issue carries the appropriate labels:
   - **Lead Area**: `area:1-arch`, `area:2-app`, `area:3-container`, `area:4-aws`, `area:5-qa`, `area:6-docs` (plus `area:bonus-mcp` for M4)
   - **CSE363 Core Requirements**: `req:R1`, `req:R2`, `req:R3`, `req:R4`, `req:R5`, `req:R6`, `req:R7`, `req:R8`
   - **Verification Tests**: `verify:T1` through `verify:T8`
   - **Type**: `type:feature`, `type:infra`, `type:docs`, `type:adr`, `type:bug`, `type:test`, `type:chore`
   - **Priority**: `priority:P0-blocker`, `priority:P1-milestone`, `priority:P2-normal`
3. Create a branch from an up-to-date `main` referencing the issue number.
4. Open a Pull Request linking the issue with `Closes #<id>` (or `Refs #<id>` for partial milestones).

---

## 2. Branch Naming & Conventional Commits

### Branch Naming Convention

Use lowercase, hyphen-separated names tied to the GitHub issue number:

| Prefix | Use Case | Example |
| :--- | :--- | :--- |
| `feat/` | Application features, APIs, UI, or bonus MCP tools | `feat/12-booking-workflow` |
| `infra/` | AWS deployment scripts, reverse proxy, TLS, Docker/Compose, CI | `infra/18-ec2-userdata-setup` |
| `docs/` | Proposal, BRD, SRS, ADRs, diagrams, report, runbooks | `docs/04-adr-001-tech-stack` |
| `fix/` | Bug fixes, config corrections, incident resolutions | `fix/25-s3-presigned-url` |
| `test/` | Verification records (`T1`–`T8`), automated tests, load/failure scripts | `test/31-t8-failure-simulation` |

### Conventional Commits

Every commit message MUST follow [Conventional Commits](https://www.conventionalcommits.org/):

```text
<type>(<optional-scope>): <short imperative summary>
```

Allowed types:
- `feat:` — New user-facing or system capability
- `fix:` — Bug fix or defect correction
- `docs:` — Documentation, ADRs, diagrams, proposal, or report updates
- `infra:` — Cloud infrastructure, networking, TLS, S3/EBS, CI workflows
- `docker:` — Dockerfiles, Compose files, container healthchecks, image hardening
- `test:` — Verification tests (`T1`–`T8`), test scripts, QA evidence
- `chore:` — Repo hygiene, tooling, dependency updates, non-functional maintenance

Examples:
- `docs(adr): add ADR-001 application stack decision record`
- `docker(compose): add healthchecks and named EBS volume mount`
- `test(T8): record database restart recovery evidence`

---

## 3. Pull Request Rules & Review SLA

- **Protected `main`**: Never push directly to `main`. All changes land via Pull Request.
- **Gates**: Every PR requires:
  1. At least **1 teammate approval** (including the relevant `CODEOWNERS` reviewer when applicable).
  2. **All CI hygiene checks green** (`ci-hygiene.yml`).
  3. Complete PR template fields (`.github/PULL_REQUEST_TEMPLATE.md`) including redacted evidence and security self-check.
- **48-Hour Review SLA**: Assigned reviewers should review and respond within **48 hours** (or **12 hours** within 48 hours of a milestone deadline).
- **Squash Merge**: Prefer squash-and-merge with a clean Conventional Commit title so `main` history stays readable for grading.

---

## 4. Day-to-Day `gh` CLI Quick Reference

Clone the repository:

```bash
git clone https://github.com/AIU-SoftWave/UniCircle.git
cd UniCircle
```

Common GitHub CLI commands:

```bash
# List open issues or filter by area/requirement
gh issue list
gh issue list --label "req:R3"

# Inspect a specific issue
gh issue view 1

# Create a feature branch from latest main
git checkout main && git pull --ff-only
git checkout -b docs/4-proposal-draft

# Push and open a PR pre-filled from commit history & PR template
git push -u origin docs/4-proposal-draft
gh pr create --fill

# Check CI status on your current PR
gh pr checks

# Review and approve a teammate's PR
gh pr checkout <pr-number>
gh pr review <pr-number> --approve --body "Verified locally; LGTM."
```

---

## 5. Mandatory Grading Logs

Whenever you complete a meaningful task or open a PR:

1. **Contribution Log** — Add a row to [`docs/08-report/CONTRIBUTION_LOG.md`](docs/08-report/CONTRIBUTION_LOG.md) with your name, GitHub handle, Lead Area, task summary, date, Issue/PR link, and commit/evidence reference.
2. **AI Assistance Declaration** — If you used any AI assistant (for drafting, debugging, diagramming, or research), record the tool, assisted task, and how you personally verified/edited the output in [`docs/08-report/AI_DECLARATION.md`](docs/08-report/AI_DECLARATION.md).

---

## 6. Zero-Secrets Pre-Push Check (`gitleaks`)

Before pushing any commit, verify no secrets, `.env` files, keys, or tokens are staged or committed:

```bash
# Scan staged changes before committing
gitleaks protect --staged --verbose

# Scan the full local repository
gitleaks detect --source . --verbose
```

Also review [`SECURITY.md`](SECURITY.md) before committing logs, screenshots, or AWS command outputs.

---

## 7. Diagrams & Document Exporters

### Architecture & Workflow Diagrams (PNG-Only)

All diagrams live as PlantUML source files in `docs/05-diagrams/*.puml` and are exported strictly as **PNG** images (`plantuml -tpng`) so they render reliably in GitHub Markdown, PDFs, Slides, and Word documents:

```bash
plantuml -tpng docs/05-diagrams/<diagram-name>.puml
```

Commit both the `.puml` source and the generated `.png` output (never SVG-only or proprietary binary-only sources).

### Packaged Document Exporters (`.agents/skills/`)

Export tooling for course deliverables is packaged inside `.agents/skills/`:

- **PDF Export**: `.agents/skills/pdf-exporter/` (see its `SKILL.md` and helper scripts for exporting Markdown proposals, ADRs, and final reports to PDF under `dist/`).
- **PowerPoint Export**: `.agents/skills/pptx-exporter/` (see its `SKILL.md` and helper scripts for generating checkpoint/final presentation decks under `dist/`).
- **Word Export**: `.agents/skills/docx-exporter/` (see its `SKILL.md` and helper scripts for generating `.docx` deliverables under `dist/`).

> [!TIP]
> Generated deliverables in `dist/` are gitignored by default. Attach exported `.pdf`, `.pptx`, or `.docx` files to milestone GitHub Releases or submit them through the AIU course portal as required.
