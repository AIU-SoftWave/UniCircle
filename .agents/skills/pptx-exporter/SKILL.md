---
name: pptx-exporter
description: Export Marp Markdown slide decks or structured JSON slide specs into editable 16:9 PowerPoint (.pptx) decks and optional PDF handouts styled for Alamein International University (AIU) CSE363 Cloud Computing live demos.
---

# PPTX Exporter (`pptx-exporter`)

Generates editable 16:9 PowerPoint presentations (`.pptx`) and optional PDF handouts for the **AIU CSE363 Cloud Computing** live demo presentation.

Supports **two complementary workflows** so deck generation always succeeds — even in headless Linux/WSL environments without Chrome/Chromium:

1. **Markdown Slides → `.pptx` / `.pdf`** via `scripts/export_pptx.sh`
   - Uses `@marp-team/marp-cli` with `resources/slides-theme.css` when Chrome/Chromium is available.
   - Automatically falls back to `scripts/build_deck.py` (`python-pptx` + `Pillow`, zero browser required) in headless environments (`--engine auto`, default).
2. **Programmatic Native PowerPoint Generation** via `scripts/build_deck.py`
   - Accepts either a **Marp-style Markdown file** (`.md`) or a **JSON slide specification** (`.json`).
   - Produces 100% native editable shapes, crisp tables, KPI callout cards, aspect-ratio-safe PNG diagram frames, slide numbers, and speaker notes without needing a browser.

## Prerequisites

- **Marp workflow** (optional): `@marp-team/marp-cli` (`marp`) + Chromium/Chrome
- **Python native workflow** (zero-browser, always editable): `python3` with `python-pptx` and `Pillow` (`pip install python-pptx Pillow`)

## Usage

### Workflow 1: Export Markdown Slides (`export_pptx.sh`)

Run from any working directory:

```bash
# Auto engine (uses marp if Chrome/Chromium exists, else python-pptx)
.agents/skills/pptx-exporter/scripts/export_pptx.sh docs/09-presentation/SLIDES.md

# Explicit output path
.agents/skills/pptx-exporter/scripts/export_pptx.sh docs/09-presentation/SLIDES.md dist/exports/CSE363_Demo.pptx

# Force pure-Python native PowerPoint engine (no browser required)
.agents/skills/pptx-exporter/scripts/export_pptx.sh --engine python docs/09-presentation/SLIDES.md

# Force Marp CLI (with optional editable PPTX flag)
.agents/skills/pptx-exporter/scripts/export_pptx.sh --engine marp --editable docs/09-presentation/SLIDES.md

# Export PDF handout
.agents/skills/pptx-exporter/scripts/export_pptx.sh --pdf docs/09-presentation/SLIDES.md
```

When `[output]` is omitted, files are written to `<repo-root>/dist/exports/<input-basename>.pptx` (or `.pdf` with `--pdf`).

### Workflow 2: Programmatic Native Deck (`build_deck.py`)

```bash
# From a structured JSON spec (KPI cards, multi-column layouts, tables, PNG diagrams)
python3 .agents/skills/pptx-exporter/scripts/build_deck.py deck-spec.json dist/exports/CSE363_Demo.pptx

# Directly from a Marp Markdown file
python3 .agents/skills/pptx-exporter/scripts/build_deck.py docs/09-presentation/SLIDES.md dist/exports/CSE363_Demo.pptx
```

#### JSON Spec Example

```json
{
  "title": "Cloud Application Title",
  "subtitle": "CSE363 Cloud Computing — Live Demo Presentation",
  "course": "Alamein International University · CSE363 Cloud Computing",
  "footer": "AIU · CSE363 Cloud Computing",
  "slides": [
    {
      "layout": "title",
      "title": "Cloud Application Title",
      "subtitle": "Team Members · Semester · Instructor",
      "notes": "Introduce team and 12-15 minute demo structure."
    },
    {
      "layout": "kpi",
      "title": "Validation & Performance Summary",
      "kpis": [
        { "label": "p95 Latency", "value": "142 ms", "detail": "100 concurrent virtual users" },
        { "label": "Error Rate", "value": "0.0%", "detail": "Zero 5xx across 10-min run" },
        { "label": "Monthly Est.", "value": "$18.40", "detail": "AWS Free Tier / Student Budget" }
      ],
      "callout": "All automated smoke tests and load checks passed against the live AWS endpoint.",
      "notes": "Highlight benchmark methodology and AWS cost controls."
    }
  ]
}
```

Supported JSON `layout` values: `title`, `section`, `content`, `two_column`, `diagram`, `table`, `kpi`.

## CSE363 Section 9 Live-Demo Presentation Requirements (12–15 min)

Use `templates/slides-template.md` as your starting skeleton. Every CSE363 final presentation must cover these **5 required sections** (plus optional Bonus MCP slide):

| # | Required Section | Suggested Time | Key Evidence to Show |
| --- | --- | --- | --- |
| **1** | **Problem & Architecture** | 2–3 min | Problem statement, user personas, end-to-end architecture PNG diagram, cloud design choices. |
| **2** | **Live User Workflow** | 3–4 min | End-to-end live walkthrough of core features (auth, CRUD/processing, cloud storage/async flows). |
| **3** | **AWS Deployment & Security** | 2–3 min | Live AWS topology PNG, VPC/Subnets/Security Groups, IAM least privilege, HTTPS/secrets management. |
| **4** | **Docker & Storage** | 2–3 min | Multi-container Docker architecture, image build/registry flow, persistent DB & object storage setup. |
| **5** | **Validation, Research Findings & Limitations** | 2–3 min | Load/latency test metrics, cost analysis, research takeaways, known limitations & future work. |
| **Bonus** | **MCP Integration (Optional)** | 1 min | Model Context Protocol server/tool integration architecture and live capability demo (if implemented). |

## Included Assets

- `resources/slides-theme.css` — 16:9 Marp CSS theme (`@theme aiu-cse363`) with AIU Navy (`#1E3A8A`) and Crimson (`#B91C1C`) styling.
- `templates/slides-template.md` — Ready-to-use Marp slide skeleton aligned with CSE363 Section 9.
- `scripts/export_pptx.sh` — Unified Markdown-to-PPTX/PDF exporter with automatic browser detection and zero-browser fallback.
- `scripts/build_deck.py` — Native `python-pptx` + `Pillow` deck builder supporting `.md` and `.json` inputs.
