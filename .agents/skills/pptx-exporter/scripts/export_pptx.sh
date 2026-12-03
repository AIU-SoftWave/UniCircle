#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(git -C "${SKILL_DIR}" rev-parse --show-toplevel 2>/dev/null || (cd "${SKILL_DIR}/../../.." && pwd))"

usage() {
  cat <<'EOF'
Usage: export_pptx.sh [OPTIONS] <slides.md|spec.json> [output.pptx|output.pdf]

Exports Marp Markdown slides or a JSON deck spec into an AIU CSE363 styled
16:9 PowerPoint (.pptx) or PDF handout.

Options:
  --engine auto|marp|python  Rendering engine (default: auto)
                             auto   - uses marp if Chrome/Chromium is available,
                                      else falls back to python-pptx (zero browser)
                             marp   - requires @marp-team/marp-cli + Chrome/Chromium
                             python - native editable PPTX via scripts/build_deck.py
  --pdf                      Export slide deck as PDF handout
  --editable                 Pass --pptx-editable to marp CLI (marp engine only)
  -h, --help                 Show this help message

Defaults:
  If [output] is omitted, writes to <repo-root>/dist/exports/<basename>.pptx
  (or .pdf when --pdf is specified).
EOF
}

ENGINE="auto"
EXPORT_PDF="false"
MARP_EDITABLE="false"
POSITIONAL=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --engine)
      if [[ $# -lt 2 ]]; then
        echo "Error: --engine requires a value (auto|marp|python)." >&2
        exit 1
      fi
      ENGINE="$2"
      shift 2
      ;;
    --engine=*)
      ENGINE="${1#*=}"
      shift
      ;;
    --pdf)
      EXPORT_PDF="true"
      shift
      ;;
    --editable)
      MARP_EDITABLE="true"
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

case "${ENGINE}" in
  auto|marp|python)
    ;;
  *)
    echo "Error: Invalid --engine '${ENGINE}'. Must be one of: auto, marp, python." >&2
    exit 1
    ;;
esac

if [[ ${#POSITIONAL[@]} -lt 1 || ${#POSITIONAL[@]} -gt 2 ]]; then
  echo "Error: Expected <slides.md|spec.json> and optional [output]." >&2
  usage >&2
  exit 1
fi

INPUT_FILE="${POSITIONAL[0]}"
if [[ ! -f "${INPUT_FILE}" ]]; then
  echo "Error: Input file not found: ${INPUT_FILE}" >&2
  exit 1
fi

INPUT_ABS="$(cd "$(dirname "${INPUT_FILE}")" && pwd)/$(basename "${INPUT_FILE}")"
INPUT_DIR="$(dirname "${INPUT_ABS}")"
INPUT_EXT="${INPUT_ABS##*.}"
INPUT_STEM="$(basename "${INPUT_ABS%.*}")"

if [[ ${#POSITIONAL[@]} -eq 2 ]]; then
  OUTPUT_FILE="${POSITIONAL[1]}"
  if [[ "${OUTPUT_FILE}" == *.pdf ]]; then
    EXPORT_PDF="true"
  fi
else
  if [[ "${EXPORT_PDF}" == "true" ]]; then
    OUTPUT_FILE="${REPO_ROOT}/dist/exports/${INPUT_STEM}.pdf"
  else
    OUTPUT_FILE="${REPO_ROOT}/dist/exports/${INPUT_STEM}.pptx"
  fi
fi

mkdir -p "$(dirname "${OUTPUT_FILE}")"

THEME_CSS="${SKILL_DIR}/resources/slides-theme.css"
BUILD_DECK_PY="${SCRIPT_DIR}/build_deck.py"
RESOURCE_PATH="${INPUT_DIR}:${REPO_ROOT}:${REPO_ROOT}/docs/05-diagrams"

find_browser() {
  if [[ -n "${CHROME_PATH:-}" && -x "${CHROME_PATH}" ]]; then
    printf '%s\n' "${CHROME_PATH}"
    return 0
  fi

  local candidate
  for candidate in \
    chromium \
    chromium-browser \
    google-chrome \
    google-chrome-stable \
    microsoft-edge \
    microsoft-edge-stable; do
    if command -v "${candidate}" >/dev/null 2>&1; then
      command -v "${candidate}"
      return 0
    fi
  done

  for candidate in \
    /usr/bin/chromium \
    /usr/bin/chromium-browser \
    /usr/bin/google-chrome \
    /opt/google/chrome/chrome; do
    if [[ -x "${candidate}" ]]; then
      printf '%s\n' "${candidate}"
      return 0
    fi
  done

  return 1
}

run_marp() {
  local browser_path="$1"
  local marp_args=(
    "${INPUT_ABS}"
    --allow-local-files
    --theme-set "${THEME_CSS}"
    -o "${OUTPUT_FILE}"
  )

  if [[ "${EXPORT_PDF}" == "true" ]]; then
    marp_args+=(--pdf)
  else
    marp_args+=(--pptx)
    if [[ "${MARP_EDITABLE}" == "true" ]]; then
      marp_args+=(--pptx-editable)
    fi
  fi

  CHROME_PATH="${browser_path}" marp "${marp_args[@]}"
}

run_python_builder() {
  local target_pptx="$1"
  if ! command -v python3 >/dev/null 2>&1; then
    echo "Error: python3 is required for the python PPTX engine." >&2
    exit 1
  fi
  python3 "${BUILD_DECK_PY}" "${INPUT_ABS}" "${target_pptx}" --resource-path "${RESOURCE_PATH}"
}

# JSON specs always route to the native python-pptx builder
if [[ "${INPUT_EXT}" == "json" || "${INPUT_EXT}" == "JSON" ]]; then
  if [[ "${EXPORT_PDF}" == "true" ]]; then
    echo "Error: Direct PDF export from JSON spec requires LibreOffice conversion from PPTX." >&2
    echo "Export .pptx first: python3 \"${BUILD_DECK_PY}\" \"${INPUT_ABS}\"" >&2
    exit 1
  fi
  run_python_builder "${OUTPUT_FILE}"
  exit 0
fi

HAS_MARP="false"
if command -v marp >/dev/null 2>&1; then
  HAS_MARP="true"
fi

BROWSER_BIN=""
if BROWSER_BIN="$(find_browser 2>/dev/null)"; then
  :
else
  BROWSER_BIN=""
fi

if [[ "${EXPORT_PDF}" == "true" ]]; then
  if [[ "${HAS_MARP}" == "true" && -n "${BROWSER_BIN}" ]]; then
    run_marp "${BROWSER_BIN}"
    FILE_SIZE="$(du -h "${OUTPUT_FILE}" | awk '{print $1}')"
    echo "Exported slide PDF (marp): ${OUTPUT_FILE} (${FILE_SIZE})"
    exit 0
  fi

  if command -v soffice >/dev/null 2>&1 || command -v libreoffice >/dev/null 2>&1; then
    LO_BIN="$(command -v soffice || command -v libreoffice)"
    TMP_DIR="$(mktemp -d)"
    TMP_PPTX="${TMP_DIR}/${INPUT_STEM}.pptx"
    echo "Note: Marp + Chrome/Chromium unavailable; building via python-pptx and converting to PDF via LibreOffice." >&2
    run_python_builder "${TMP_PPTX}"
    if "${LO_BIN}" --headless --convert-to pdf --outdir "${TMP_DIR}" "${TMP_PPTX}" >/dev/null; then
      mv "${TMP_DIR}/${INPUT_STEM}.pdf" "${OUTPUT_FILE}"
      rm -rf "${TMP_DIR}"
    else
      rm -rf "${TMP_DIR}"
      echo "Error: LibreOffice PDF conversion failed." >&2
      exit 1
    fi
    FILE_SIZE="$(du -h "${OUTPUT_FILE}" | awk '{print $1}')"
    echo "Exported slide PDF (python-pptx + LibreOffice): ${OUTPUT_FILE} (${FILE_SIZE})"
    exit 0
  fi

  echo "Error: Exporting slide PDF requires either '@marp-team/marp-cli' + Chrome/Chromium, or LibreOffice ('soffice')." >&2
  echo "Tip: Export native editable PPTX without a browser via: export_pptx.sh --engine python \"${INPUT_FILE}\"" >&2
  exit 1
fi

SELECTED_ENGINE="${ENGINE}"
if [[ "${SELECTED_ENGINE}" == "auto" ]]; then
  if [[ "${HAS_MARP}" == "true" && -n "${BROWSER_BIN}" ]]; then
    SELECTED_ENGINE="marp"
  else
    echo "Note: Marp CLI or Chrome/Chromium not detected; falling back to native python-pptx engine (zero browser required)." >&2
    SELECTED_ENGINE="python"
  fi
fi

if [[ "${SELECTED_ENGINE}" == "marp" ]]; then
  if [[ "${HAS_MARP}" != "true" ]]; then
    echo "Error: 'marp' CLI is not installed (npm install -g @marp-team/marp-cli)." >&2
    echo "Tip: Use --engine python for zero-browser native PPTX export." >&2
    exit 1
  fi
  if [[ -z "${BROWSER_BIN}" ]]; then
    echo "Error: Marp requires Chrome/Chromium (set CHROME_PATH or install chromium)." >&2
    echo "Tip: Use --engine python (or scripts/build_deck.py) for zero-browser native PPTX export." >&2
    exit 1
  fi
  run_marp "${BROWSER_BIN}"
  FILE_SIZE="$(du -h "${OUTPUT_FILE}" | awk '{print $1}')"
  echo "Exported PPTX (marp): ${OUTPUT_FILE} (${FILE_SIZE})"
else
  run_python_builder "${OUTPUT_FILE}"
fi
