---
name: pdf-exporter
description: Export GitHub-Flavored Markdown documents with embedded PNG diagrams into publication-grade A4 PDFs styled for Alamein International University (AIU) CSE363 Cloud Computing, with page-count verification and visual inspection guidance.
---

# PDF Exporter (`pdf-exporter`)

Converts Markdown deliverables (`.md`) with embedded **PNG** diagrams into crisp, print-ready A4 PDFs using `pandoc` + `weasyprint` and the AIU CSE363 stylesheet (`resources/report.css`).

## Prerequisites

- `pandoc` (GitHub-Flavored Markdown parser)
- `weasyprint` (HTML/CSS-to-PDF engine)
- `poppler-utils` (`pdfinfo` for exact page counts, `pdftoppm` for visual inspection)

## Usage

Run from any working directory — the script resolves its own skill directory and repository root dynamically:

```bash
.agents/skills/pdf-exporter/scripts/export_pdf.sh <input.md> [output.pdf]
```

With an explicit document title:

```bash
.agents/skills/pdf-exporter/scripts/export_pdf.sh --title "CSE363 Final Project Report" docs/08-report/FINAL_REPORT.md
```

With a custom stylesheet (overrides the default `report.css`, and `--compact`):

```bash
.agents/skills/pdf-exporter/scripts/export_pdf.sh --css docs/08-report/style/report.css docs/08-report/FINAL_REPORT.md
```

`--css` accepts a relative or absolute path. The script resolves it to an absolute
path before calling pandoc, so relative `url()` references inside the stylesheet
(for example `url("../assets/fonts/source-serif-4/SourceSerif4-Regular.ttf")`)
resolve against the stylesheet's own directory, not the current working directory.
Relative image paths in the Markdown still resolve against the input file's
directory, as before.

### Default Output Location

When `[output.pdf]` is omitted, the PDF is written to:

```text
<repo-root>/dist/exports/<input-basename>.pdf
```

The `dist/exports/` directory is created automatically.

### Diagram & Asset Resolution

The exporter automatically passes `--resource-path` covering:
1. The directory containing `<input.md>`
2. `<repo-root>`
3. `<repo-root>/docs/05-diagrams`

Keep all embedded diagrams as **PNG** files so relative paths (such as `../05-diagrams/architecture.png` or `architecture.png`) resolve consistently.

## CSE363 Page-Count Targets

Verify every exported PDF against the official CSE363 syllabus page limits:

| Deliverable | Target Page Count | Notes |
| --- | --- | --- |
| **Milestone A — Project Proposal** | **1–2 pages** | Concise problem statement, scope, cloud architecture overview, and team roles. |
| **Milestone C — Final Report** | **5–10 pages** | Excludes cover page, references, and appendices. Verify body pages separately. |

`export_pdf.sh` prints the exact page count and file size immediately after generating the PDF.

## Visual QA Inspection

Before submitting any milestone PDF, rasterize every page to PNG and inspect layout, page breaks, diagram legibility, and table alignment:

```bash
mkdir -p /tmp/pdf-preview
pdftoppm -png -r 150 dist/exports/FINAL_REPORT.pdf /tmp/pdf-preview/page
```

Check each rendered image (`/tmp/pdf-preview/page-*.png`) for:
- No orphaned headings at the bottom of a page
- Tables with repeating headers (`thead`) and unclipped columns
- Crisp, centered PNG diagrams that stay within page margins
- Clean running header (`AIU · CSE363 Cloud Computing`) and `Page X of Y` footer
- Exact adherence to the Milestone A (1–2 pages) or Milestone C (5–10 body pages) budget

## Styling Summary (`resources/report.css`)

- **Page geometry**: A4 (`210mm × 297mm`), balanced academic margins (`22mm` top/bottom, `20mm` left/right)
- **Palette**: AIU Navy (`#1E3A8A`), subtle Crimson accent (`#B91C1C`), Slate typography (`#1E293B`)
- **Pagination safeguards**: `break-after: avoid` on headings; `break-inside: avoid` on tables, figures, code blocks, and callouts; repeating `thead` across page splits
