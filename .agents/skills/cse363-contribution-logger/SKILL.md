---
name: cse363-contribution-logger
description: >-
  Generates a privacy-safe Markdown summary of Git commits and merged GitHub
  PRs per contributor for docs/08-report/CONTRIBUTION_LOG.md using
  scripts/update_contribution_log.sh.
---

# CSE363 Contribution Logger

Use this skill at milestone checkpoints and before final report submission to generate an accurate, verifiable, privacy-safe summary of team contributions from Git history and merged GitHub Pull Requests.

> **Academic Integrity & Privacy Rules:**
> - Never fabricate or inflate contributor counts—always generate summaries directly from real Git history (`git log`) and real GitHub PRs (`gh pr list --state merged`).
> - Never include personal email addresses in `docs/08-report/CONTRIBUTION_LOG.md`. The bundled script uses Git author names and GitHub handles only.

## Script Usage

Run `.agents/skills/cse363-contribution-logger/scripts/update_contribution_log.sh`:

```bash
# Preview Markdown summary on stdout
.agents/skills/cse363-contribution-logger/scripts/update_contribution_log.sh

# Filter commits since a specific date or relative window
.agents/skills/cse363-contribution-logger/scripts/update_contribution_log.sh --since "2026-10-01"

# Offline / sandbox mode (skip gh PR lookup)
.agents/skills/cse363-contribution-logger/scripts/update_contribution_log.sh --no-gh

# Append the generated snapshot directly to docs/08-report/CONTRIBUTION_LOG.md
.agents/skills/cse363-contribution-logger/scripts/update_contribution_log.sh \
  --append docs/08-report/CONTRIBUTION_LOG.md
```

## Workflow
1. Ensure your local `main` branch is up to date (`git fetch origin` / `git pull --ff-only`) so all merged commits are counted.
2. Run the script to preview the Markdown table on stdout first.
3. Verify that contributor names are clean (no raw email addresses or duplicate aliases; map aliases in `.mailmap` if needed without exposing private emails).
4. Append the verified snapshot to `docs/08-report/CONTRIBUTION_LOG.md` (either via `--append` or manually merging into the report section) and add brief qualitative notes on each member's owned deliverables/requirements (`R1`–`R8` / Bonus).
