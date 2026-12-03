---
name: cse363-adr-writer
description: >-
  Guides drafting and reviewing <= 1-page Architecture Decision Records (ADRs)
  in docs/04-adr/ matching the exact 7-field CSE363 Section 6 table, with
  explicit measured/estimated/opinion evidence tags and ADR-first stack discipline.
---

# CSE363 ADR Writer

Use this skill whenever an undecided technology, cloud topology choice, containerization pattern, database engine, reverse proxy, observability stack, or Bonus MCP / AI Agent architecture choice must be made.

> **ADR-First Policy:** No undecided framework, language, database, proxy, or MCP SDK may be implemented in code until its ADR in `docs/04-adr/` is written, reviewed by `.agents/agents/architecture-adr-reviewer.md`, and marked `Accepted`.

## File Naming & Location
Store every ADR in `docs/04-adr/` using zero-padded sequential numbering:
```text
docs/04-adr/ADR-001-<short-kebab-slug>.md
docs/04-adr/ADR-002-<short-kebab-slug>.md
```

## Mandatory 7-Field CSE363 Section 6 Table

Every ADR MUST fit within **<= 1 page** when exported to PDF (via `.agents/skills/pdf-exporter/scripts/export_pdf.sh`) and contain all **7 required fields**:

```markdown
# ADR-XXX: <Concise Decision Title>

| Field | Details |
| --- | --- |
| **1. Decision ID, Title & Status** | `ADR-XXX` — `<Title>` \| Status: `Proposed` / `Accepted` / `Superseded` \| Date: `YYYY-MM-DD` \| Scope: `Core (R#)` or `Bonus` |
| **2. Context & Problem** | 2–4 concise sentences describing the architectural problem, requirement(s) addressed (`R1`–`R8` / Bonus), and why a decision is needed now. |
| **3. Drivers & Constraints** | Bullet list of hard constraints (e.g., AWS Academy Learner Lab `us-east-1`/`us-west-2`, `LabInstanceProfile` only, no NAT GW, 4h stop/start ephemeral IP, DB never published, MCP calls App API only, team skill/time budget). |
| **4. Options Considered** | Compare 2–3 realistic options concisely:<br>- **Option A:** summary, key pros, key cons.<br>- **Option B:** summary, key pros, key cons.<br>- **Option C (optional):** summary, key pros, key cons. |
| **5. Chosen Option & Rationale** | State the selected option clearly and justify why it best satisfies the drivers over the rejected alternatives. |
| **6. Consequences & Trade-offs** | Explicit positive outcomes, negative trade-offs, operational risks, and concrete mitigations (including security and cleanup impact). |
| **7. Evidence & Revisit Trigger** | List every supporting claim with an explicit evidence tag (`[measured]`, `[estimated]`, or `[opinion]`), plus the clear condition under which this ADR should be revisited. |
```

## Strict Evidence Labeling Rules
Every single supporting claim in Field 7 (and any metrics cited in Fields 4–6) MUST carry one of these three labels:
- **`[measured]`** — Directly observed from a real local or AWS Learner Lab run with reproducible command/log evidence (link to the verification log file). Never mark estimates or assumptions as `[measured]`.
- **`[estimated]`** — Calculated from pricing tables, sizing math, or documented vendor specs (e.g., `[estimated] t3.micro memory footprint ~180 MB based on vendor docs`).
- **`[opinion]`** — Qualitative engineering judgment or team familiarity trade-off (e.g., `[opinion] team familiarity reduces implementation risk within the semester timeline`).

## Quality Checklist Before Marking `Accepted`
1. **<= 1 Page Limit:** Export or preview the ADR and verify it stays strictly within 1 single page (target ~300–450 words total).
2. **Real Alternatives:** Never write strawman options; compare at least 2 credible alternatives.
3. **Learner Lab & Security Compliance:** Verify the chosen option obeys `.agents/rules/aws-learner-lab-guardrails.md`, `.agents/rules/docker-compose-standards.md`, and (for Bonus) `.agents/rules/mcp-security-standards.md`.
4. **Zero Fabrication & Zero PII:** Confirm no fabricated benchmarks and no personal emails appear anywhere in the ADR.
5. **Traceability:** Update any ADR index table in `docs/04-adr/README.md` (if present) and reference the ADR ID in linked GitHub issues/PRs and diagrams.
