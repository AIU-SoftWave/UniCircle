#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(git -C "${SKILL_DIR}" rev-parse --show-toplevel 2>/dev/null || (cd "${SKILL_DIR}/../../.." && pwd))"

usage() {
  cat <<'EOF'
Usage: export_pdf.sh [--title "Custom Title"] [--css FILE] [--compact] <input.md> [output.pdf]

Exports a GitHub-Flavored Markdown file to an AIU CSE363 styled A4 PDF
using pandoc + weasyprint.

Options:
  --title TITLE   Set an explicit document title header in the PDF
  --css FILE      Use FILE as the stylesheet instead of the default report.css
                  (relative url() paths inside FILE resolve against FILE's directory)
  --compact       Use compact proposal.css stylesheet (auto-enabled for *PROPOSAL*.md)
  -h, --help      Show this help message

Defaults:
  If [output.pdf] is omitted, writes to <repo-root>/dist/exports/<basename>.pdf
EOF
}

CUSTOM_TITLE=""
CSS_OVERRIDE=""
COMPACT_MODE="false"
POSITIONAL=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --compact)
      COMPACT_MODE="true"
      shift
      ;;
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
    --css)
      if [[ $# -lt 2 ]]; then
        echo "Error: --css requires a value." >&2
        exit 1
      fi
      CSS_OVERRIDE="$2"
      shift 2
      ;;
    --css=*)
      CSS_OVERRIDE="${1#*=}"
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
  echo "Error: Expected <input.md> and optional [output.pdf]." >&2
  usage >&2
  exit 1
fi

INPUT_FILE="${POSITIONAL[0]}"
if [[ ! -f "${INPUT_FILE}" ]]; then
  echo "Error: Input Markdown file not found: ${INPUT_FILE}" >&2
  exit 1
fi

INPUT_ABS="$(cd "$(dirname "${INPUT_FILE}")" && pwd)/$(basename "${INPUT_FILE}")"
INPUT_DIR="$(dirname "${INPUT_ABS}")"
INPUT_STEM="$(basename "${INPUT_ABS%.*}")"

if [[ ${#POSITIONAL[@]} -eq 2 ]]; then
  OUTPUT_FILE="${POSITIONAL[1]}"
else
  OUTPUT_FILE="${REPO_ROOT}/dist/exports/${INPUT_STEM}.pdf"
fi

mkdir -p "$(dirname "${OUTPUT_FILE}")"
OUTPUT_ABS="$(cd "$(dirname "${OUTPUT_FILE}")" && pwd)/$(basename "${OUTPUT_FILE}")"

# Verify required tools
MISSING_TOOLS=()
if ! command -v pandoc >/dev/null 2>&1; then
  MISSING_TOOLS+=("pandoc")
fi
if ! command -v weasyprint >/dev/null 2>&1; then
  MISSING_TOOLS+=("weasyprint")
fi

if [[ ${#MISSING_TOOLS[@]} -gt 0 ]]; then
  echo "Error: Missing required tool(s): ${MISSING_TOOLS[*]}" >&2
  echo "Install pandoc (e.g. 'sudo apt-get install pandoc') and weasyprint (e.g. 'pip install weasyprint' or 'sudo apt-get install weasyprint')." >&2
  exit 1
fi

if [[ -n "${CSS_OVERRIDE}" ]]; then
  if [[ ! -f "${CSS_OVERRIDE}" ]]; then
    echo "Error: Stylesheet not found: ${CSS_OVERRIDE}" >&2
    exit 1
  fi
  # Absolute path keeps relative url() references inside the CSS resolving
  # against the stylesheet's own directory, wherever it lives.
  CSS_FILE="$(cd "$(dirname "${CSS_OVERRIDE}")" && pwd)/$(basename "${CSS_OVERRIDE}")"
elif [[ "${COMPACT_MODE}" == "true" || "${INPUT_STEM^^}" == *"PROPOSAL"* ]]; then
  CSS_FILE="${SKILL_DIR}/resources/proposal.css"
else
  CSS_FILE="${SKILL_DIR}/resources/report.css"
fi
if [[ ! -f "${CSS_FILE}" ]]; then
  echo "Error: Stylesheet not found: ${CSS_FILE}" >&2
  exit 1
fi

mkdir -p "$(dirname "${OUTPUT_FILE}")"

RESOURCE_PATH="${INPUT_DIR}:${REPO_ROOT}:${REPO_ROOT}/docs/05-diagrams"

PANDOC_ARGS=(
  "${INPUT_ABS}"
  --standalone
  --from=gfm
  --pdf-engine=weasyprint
  --css="${CSS_FILE}"
  --resource-path="${RESOURCE_PATH}"
)

if [[ -n "${CUSTOM_TITLE}" ]]; then
  PANDOC_ARGS+=(--metadata="title=${CUSTOM_TITLE}")
else
  PANDOC_ARGS+=(--metadata="pagetitle=${INPUT_STEM}")
fi

PANDOC_ARGS+=(-o "${OUTPUT_ABS}")

# Run from INPUT_DIR so WeasyPrint resolves relative PNG links (e.g. ../05-diagrams/*.png) accurately
(
  cd "${INPUT_DIR}"
  pandoc "${PANDOC_ARGS[@]}"
)

get_page_count() {
  local pdf_path="$1"
  local pages=""

  if command -v pdfinfo >/dev/null 2>&1; then
    pages="$(pdfinfo "${pdf_path}" 2>/dev/null | awk '/^Pages:/ {print $2; exit}')"
    if [[ -n "${pages}" ]]; then
      printf '%s\n' "${pages}"
      return 0
    fi
  fi

  if command -v python3 >/dev/null 2>&1; then
    pages="$(python3 - "${pdf_path}" <<'PYEOF'
import re
import sys

path = sys.argv[1]
for mod_name in ("pypdf", "PyPDF2"):
    try:
        mod = __import__(mod_name)
        reader = mod.PdfReader(path)
        print(len(reader.pages))
        sys.exit(0)
    except Exception:
        pass

try:
    with open(path, "rb") as fh:
        data = fh.read()
    # Count PDF /Page objects (excluding /Pages catalog nodes)
    matches = re.findall(rb"/Type\s*/Page\b(?!s)", data)
    if matches:
        print(len(matches))
        sys.exit(0)
except Exception:
    pass
PYEOF
    )"
    if [[ -n "${pages}" ]]; then
      printf '%s\n' "${pages}"
      return 0
    fi
  fi

  if command -v pdftoppm >/dev/null 2>&1; then
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    if pdftoppm -png -r 72 "${pdf_path}" "${tmp_dir}/page" >/dev/null 2>&1; then
      local count=0
      local f
      for f in "${tmp_dir}"/page-*.png; do
        if [[ -e "${f}" ]]; then
          count=$((count + 1))
        fi
      done
      rm -rf "${tmp_dir}"
      if [[ ${count} -gt 0 ]]; then
        printf '%s\n' "${count}"
        return 0
      fi
    else
      rm -rf "${tmp_dir}"
    fi
  fi

  printf '%s\n' "unknown"
}

PAGE_COUNT="$(get_page_count "${OUTPUT_FILE}")"
FILE_SIZE="$(du -h "${OUTPUT_FILE}" | awk '{print $1}')"

echo "Exported PDF: ${OUTPUT_FILE}"
echo "  Pages : ${PAGE_COUNT}"
echo "  Size  : ${FILE_SIZE}"
