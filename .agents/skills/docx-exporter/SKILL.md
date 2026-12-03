---
name: docx-exporter
description: Export GitHub-Flavored Markdown deliverables into clean, AIU CSE363-formatted Word (.docx) documents with optional python-docx table/margin polishing, and package all milestone diagrams, PDFs, DOCX files, and slides in one command.
---

# DOCX Exporter & Milestone Packager (`docx-exporter`)

Converts Markdown documents with embedded **PNG** diagrams into editable Microsoft Word (`.docx`) files and provides a one-command milestone bundler (`scripts/export_bundle.sh`) that refreshes all diagrams and exports every available CSE363 deliverable into `dist/exports/`.

## Prerequisites

- `pandoc` (required for Markdown → `.docx` conversion)
- `python3` + `python-docx` (optional; when installed, automatically applies AIU CSE363 A4 margins, table borders, navy header shading, alternating row tint, and header/footer polish)

## Usage

### 1. Export a Single Markdown Document to `.docx`

Run from any working directory:

```bash
.agents/skills/docx-exporter/scripts/export_docx.sh <input.md> [output.docx]
```

Options:
- `--title "Custom Title"` — Sets the Word document title metadata.
- `--reference-doc path/to/template.docx` — Applies a custom Pandoc Word reference template.
- `--no-polish` — Skips the optional `python-docx` table/margin post-processing pass.

When `[output.docx]` is omitted, writes to `<repo-root>/dist/exports/<input-basename>.docx`.

### 2. One-Command Milestone Bundle Packager (`export_bundle.sh`)

Re-renders all PlantUML PNG diagrams and exports every existing CSE363 milestone deliverable into `<repo-root>/dist/exports/`:

```bash
.agents/skills/docx-exporter/scripts/export_bundle.sh
```

What `export_bundle.sh` executes in order:
1. **Diagram Refresh** — Finds all `.puml` files under `docs/05-diagrams/` and renders them to **PNG** using `.agents/skills/uml-architecture-diagrams/scripts/render_png.sh` and `.agents/skills/cloud-diagrams/scripts/render_png.sh`.
2. **Document Exports (PDF + DOCX)** — For every existing milestone document below, runs both `pdf-exporter` and `docx-exporter`:
   - `docs/00-proposal/PROPOSAL.md`
   - `docs/01-brd/BRD.md`
   - `docs/02-srs/SRS.md`
   - `docs/08-report/FINAL_REPORT.md`
3. **Slide Deck Export (PPTX)** — Exports `docs/09-presentation/SLIDES.md` (if present) via `pptx-exporter`.
4. **Export Manifest** — Prints a summary table of generated deliverables, sizes, and any skipped or failed items.

#### Optional Flags for `export_bundle.sh`

```bash
.agents/skills/docx-exporter/scripts/export_bundle.sh \
  [--output-dir <dir>] \
  [--skip-diagrams] \
  [--skip-pdf] \
  [--skip-docx] \
  [--skip-pptx]
```

## Styling Applied by Optional `python-docx` Polish

- **Page setup**: A4 (`210mm × 297mm`), `20mm` left/right and `22mm` top/bottom margins
- **Running header**: `AIU · CSE363 Cloud Computing` in muted slate
- **Headings**: AIU Navy (`#1E3A8A`) with clean spacing and keep-with-next pagination
- **Tables**: Full-width crisp `#CBD5E1` borders, AIU Navy (`#1E3A8A`) header row with bold white text, repeating header row (`tblHeader`), and alternating `#F8FAFC` body shading
