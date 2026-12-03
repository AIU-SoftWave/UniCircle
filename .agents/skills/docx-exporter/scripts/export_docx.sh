#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(git -C "${SKILL_DIR}" rev-parse --show-toplevel 2>/dev/null || (cd "${SKILL_DIR}/../../.." && pwd))"

usage() {
  cat <<'EOF'
Usage: export_docx.sh [OPTIONS] <input.md> [output.docx]

Exports a GitHub-Flavored Markdown file (with embedded PNG diagrams) to a
Word (.docx) document via pandoc, with optional AIU CSE363 table/margin
polishing when python-docx is installed.

Options:
  --title TITLE           Set explicit document title metadata
  --reference-doc PATH    Use a custom Pandoc reference .docx template
  --no-polish             Skip optional python-docx styling pass
  -h, --help              Show this help message

Defaults:
  If [output.docx] is omitted, writes to <repo-root>/dist/exports/<basename>.docx
EOF
}

CUSTOM_TITLE=""
REFERENCE_DOC=""
ENABLE_POLISH="true"
POSITIONAL=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --title)
      if [[ $# -lt 2 ]]; then
        echo "Error: --title requires a value." >&2
        exit 1
      fi
      CUSTOM_TITLE="$2"
      shift 2
      ;;
    --title=*)
      CUSTOM_TITLE="${1#*=}"
      shift
      ;;
    --reference-doc)
      if [[ $# -lt 2 ]]; then
        echo "Error: --reference-doc requires a file path." >&2
        exit 1
      fi
      REFERENCE_DOC="$2"
      shift 2
      ;;
    --reference-doc=*)
      REFERENCE_DOC="${1#*=}"
      shift
      ;;
    --no-polish)
      ENABLE_POLISH="false"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      while [[ $# -gt 0 ]]; do
        POSITIONAL+=("$1")
        shift
      done
      ;;
    -*)
      echo "Error: Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
    *)
      POSITIONAL+=("$1")
      shift
      ;;
  esac
done

if [[ ${#POSITIONAL[@]} -lt 1 || ${#POSITIONAL[@]} -gt 2 ]]; then
  echo "Error: Expected <input.md> and optional [output.docx]." >&2
  usage >&2
  exit 1
fi

INPUT_FILE="${POSITIONAL[0]}"
if [[ ! -f "${INPUT_FILE}" ]]; then
  echo "Error: Input Markdown file not found: ${INPUT_FILE}" >&2
  exit 1
fi

if [[ -n "${REFERENCE_DOC}" && ! -f "${REFERENCE_DOC}" ]]; then
  echo "Error: Reference .docx template not found: ${REFERENCE_DOC}" >&2
  exit 1
fi

if ! command -v pandoc >/dev/null 2>&1; then
  echo "Error: Missing required tool 'pandoc'." >&2
  echo "Install pandoc (e.g. 'sudo apt-get install pandoc') and retry." >&2
  exit 1
fi

INPUT_ABS="$(cd "$(dirname "${INPUT_FILE}")" && pwd)/$(basename "${INPUT_FILE}")"
INPUT_DIR="$(dirname "${INPUT_ABS}")"
INPUT_STEM="$(basename "${INPUT_ABS%.*}")"

if [[ ${#POSITIONAL[@]} -eq 2 ]]; then
  OUTPUT_FILE="${POSITIONAL[1]}"
else
  OUTPUT_FILE="${REPO_ROOT}/dist/exports/${INPUT_STEM}.docx"
fi

mkdir -p "$(dirname "${OUTPUT_FILE}")"

RESOURCE_PATH="${INPUT_DIR}:${REPO_ROOT}:${REPO_ROOT}/docs/05-diagrams"

PANDOC_ARGS=(
  "${INPUT_ABS}"
  --from=gfm
  --resource-path="${RESOURCE_PATH}"
)

if [[ -n "${CUSTOM_TITLE}" ]]; then
  PANDOC_ARGS+=(--metadata="title=${CUSTOM_TITLE}")
fi

if [[ -n "${REFERENCE_DOC}" ]]; then
  PANDOC_ARGS+=(--reference-doc="${REFERENCE_DOC}")
fi

PANDOC_ARGS+=(-o "${OUTPUT_FILE}")

pandoc "${PANDOC_ARGS[@]}"

POLISHED="no"
if [[ "${ENABLE_POLISH}" == "true" ]] && command -v python3 >/dev/null 2>&1; then
  if python3 -c "import docx" >/dev/null 2>&1; then
    python3 - "${OUTPUT_FILE}" <<'PYEOF'
import sys
from docx import Document
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn
from docx.shared import Mm, Pt, RGBColor

NAVY_HEX = "1E3A8A"
ZEBRA_HEX = "F8FAFC"
BORDER_HEX = "CBD5E1"
NAVY_RGB = RGBColor(0x1E, 0x3A, 0x8A)
SLATE_RGB = RGBColor(0x47, 0x55, 0x69)
WHITE_RGB = RGBColor(0xFF, 0xFF, 0xFF)


def set_table_borders(table):
    tbl_pr = table._tbl.tblPr
    existing = tbl_pr.find(qn("w:tblBorders"))
    if existing is not None:
        tbl_pr.remove(existing)
    borders = parse_xml(
        f'<w:tblBorders {nsdecls("w")}>'
        f'  <w:top w:val="single" w:sz="6" w:space="0" w:color="{BORDER_HEX}"/>'
        f'  <w:bottom w:val="single" w:sz="6" w:space="0" w:color="{BORDER_HEX}"/>'
        f'  <w:left w:val="single" w:sz="4" w:space="0" w:color="{BORDER_HEX}"/>'
        f'  <w:right w:val="single" w:sz="4" w:space="0" w:color="{BORDER_HEX}"/>'
        f'  <w:insideH w:val="single" w:sz="4" w:space="0" w:color="{BORDER_HEX}"/>'
        f'  <w:insideV w:val="single" w:sz="4" w:space="0" w:color="{BORDER_HEX}"/>'
        f"</w:tblBorders>"
    )
    tbl_pr.append(borders)


def set_cell_shading(cell, fill_hex):
    tc_pr = cell._tc.get_or_add_tcPr()
    existing = tc_pr.find(qn("w:shd"))
    if existing is not None:
        tc_pr.remove(existing)
    shd = parse_xml(f'<w:shd {nsdecls("w")} w:fill="{fill_hex}"/>')
    tc_pr.append(shd)


def set_cell_margins(cell, top=80, bottom=80, left=120, right=120):
    tc_pr = cell._tc.get_or_add_tcPr()
    existing = tc_pr.find(qn("w:tcMar"))
    if existing is not None:
        tc_pr.remove(existing)
    tc_mar = OxmlElement("w:tcMar")
    for side, val in (("top", top), ("bottom", bottom), ("left", left), ("right", right)):
        node = OxmlElement(f"w:{side}")
        node.set(qn("w:w"), str(val))
        node.set(qn("w:type"), "dxa")
        tc_mar.append(node)
    tc_pr.append(tc_mar)


def mark_header_row(row):
    tr_pr = row._tr.get_or_add_trPr()
    if tr_pr.find(qn("w:tblHeader")) is None:
        tr_pr.append(OxmlElement("w:tblHeader"))


doc_path = sys.argv[1]
doc = Document(doc_path)

# A4 geometry with crisp academic margins and running header
for section in doc.sections:
    section.page_width = Mm(210)
    section.page_height = Mm(297)
    section.top_margin = Mm(22)
    section.bottom_margin = Mm(22)
    section.left_margin = Mm(20)
    section.right_margin = Mm(20)
    section.different_first_page_header_footer = True

    header = section.header
    if header.paragraphs:
        hp = header.paragraphs[0]
        if not hp.text.strip():
            hrun = hp.add_run("AIU · CSE363 Cloud Computing")
            hrun.font.size = Pt(8.5)
            hrun.font.color.rgb = SLATE_RGB

# Style headings in AIU Navy with keep-with-next
for para in doc.paragraphs:
    style_name = para.style.name if para.style else ""
    if style_name.startswith("Heading") or style_name == "Title":
        para.paragraph_format.keep_with_next = True
        for run in para.runs:
            run.font.color.rgb = NAVY_RGB

# Polish tables
for table in doc.tables:
    set_table_borders(table)
    for r_idx, row in enumerate(table.rows):
        if r_idx == 0:
            mark_header_row(row)
        for cell in row.cells:
            set_cell_margins(cell)
            if r_idx == 0:
                set_cell_shading(cell, NAVY_HEX)
                for p in cell.paragraphs:
                    for run in p.runs:
                        run.bold = True
                        run.font.color.rgb = WHITE_RGB
            elif r_idx % 2 == 0:
                set_cell_shading(cell, ZEBRA_HEX)

doc.save(doc_path)
PYEOF
    POLISHED="yes (python-docx)"
  else
    POLISHED="skipped (python-docx not installed)"
  fi
fi

FILE_SIZE="$(du -h "${OUTPUT_FILE}" | awk '{print $1}')"
echo "Exported DOCX: ${OUTPUT_FILE}"
echo "  Size   : ${FILE_SIZE}"
echo "  Polish : ${POLISHED}"
