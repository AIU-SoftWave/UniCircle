#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(git -C "${SKILL_DIR}" rev-parse --show-toplevel 2>/dev/null || (cd "${SKILL_DIR}/../../.." && pwd))"

usage() {
  cat <<'EOF'
Usage: export_bundle.sh [OPTIONS]

One-command CSE363 milestone packager:
  1. Re-renders .puml diagrams under docs/05-diagrams/ to PNG using
     uml-architecture-diagrams and cloud-diagrams skills.
  2. Exports existing milestone Markdown docs (PROPOSAL, BRD, SRS, FINAL_REPORT)
     to PDF and DOCX in <output-dir>.
  3. Exports docs/09-presentation/SLIDES.md to PPTX in <output-dir>.
  4. Prints a clean manifest summary of exported artifacts.

Options:
  --output-dir DIR   Destination directory (default: <repo-root>/dist/exports)
  --skip-diagrams    Skip PlantUML PNG diagram re-rendering
  --skip-pdf         Skip PDF exports
  --skip-docx        Skip DOCX exports
  --skip-pptx        Skip PPTX slide export
  -h, --help         Show this help message
EOF
}

OUTPUT_DIR="${REPO_ROOT}/dist/exports"
SKIP_DIAGRAMS="false"
SKIP_PDF="false"
SKIP_DOCX="false"
SKIP_PPTX="false"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --output-dir)
      if [[ $# -lt 2 ]]; then
        echo "Error: --output-dir requires a directory path." >&2
        exit 1
      fi
      OUTPUT_DIR="$2"
      shift 2
      ;;
    --output-dir=*)
      OUTPUT_DIR="${1#*=}"
      shift
      ;;
    --skip-diagrams)
      SKIP_DIAGRAMS="true"
      shift
      ;;
    --skip-pdf)
      SKIP_PDF="true"
      shift
      ;;
    --skip-docx)
      SKIP_DOCX="true"
      shift
      ;;
    --skip-pptx)
      SKIP_PPTX="true"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

mkdir -p "${OUTPUT_DIR}"

UML_RENDER_SH="${REPO_ROOT}/.agents/skills/uml-architecture-diagrams/scripts/render_png.sh"
CLOUD_RENDER_SH="${REPO_ROOT}/.agents/skills/cloud-diagrams/scripts/render_png.sh"
PDF_EXPORT_SH="${REPO_ROOT}/.agents/skills/pdf-exporter/scripts/export_pdf.sh"
DOCX_EXPORT_SH="${SCRIPT_DIR}/export_docx.sh"
PPTX_EXPORT_SH="${REPO_ROOT}/.agents/skills/pptx-exporter/scripts/export_pptx.sh"

EXPORTED_FILES=()
SKIPPED_ITEMS=()
FAILED_ITEMS=()

echo "========================================================================"
echo "AIU · CSE363 Milestone Export Bundle"
echo "  Repository : ${REPO_ROOT}"
echo "  Output Dir : ${OUTPUT_DIR}"
echo "========================================================================"

# ---------------------------------------------------------------------------
# Step 1: Re-render PlantUML diagrams under docs/05-diagrams/
# ---------------------------------------------------------------------------
echo ""
echo "[1/3] Diagrams (docs/05-diagrams/*.puml -> PNG)"
DIAGRAMS_DIR="${REPO_ROOT}/docs/05-diagrams"

if [[ "${SKIP_DIAGRAMS}" == "true" ]]; then
  echo "  Skipped (--skip-diagrams)."
  SKIPPED_ITEMS+=("Diagrams (--skip-diagrams)")
elif [[ ! -d "${DIAGRAMS_DIR}" ]]; then
  echo "  Directory not found (${DIAGRAMS_DIR}); skipping diagram rendering."
  SKIPPED_ITEMS+=("Diagrams (docs/05-diagrams/ not found)")
else
  PUML_FILES=()
  while IFS= read -r -d '' file; do
    PUML_FILES+=("${file}")
  done < <(find "${DIAGRAMS_DIR}" -type f -name '*.puml' -print0 | sort -z)

  if [[ ${#PUML_FILES[@]} -eq 0 ]]; then
    echo "  No .puml files found under ${DIAGRAMS_DIR}."
    SKIPPED_ITEMS+=("Diagrams (no .puml files)")
  else
    for puml in "${PUML_FILES[@]}"; do
      rel_puml="${puml#"${REPO_ROOT}/"}"
      renderer=""

      # Route AWS/cloud diagrams to cloud-diagrams renderer, UML diagrams to uml-architecture-diagrams
      if [[ "${rel_puml}" == *cloud* || "${rel_puml}" == *aws* || "${rel_puml}" == *deployment* ]] \
        || grep -qiE 'awslib|AWSCommon|cloud-diagrams' "${puml}" 2>/dev/null; then
        if [[ -f "${CLOUD_RENDER_SH}" ]]; then
          renderer="${CLOUD_RENDER_SH}"
        elif [[ -f "${UML_RENDER_SH}" ]]; then
          renderer="${UML_RENDER_SH}"
        fi
      else
        if [[ -f "${UML_RENDER_SH}" ]]; then
          renderer="${UML_RENDER_SH}"
        elif [[ -f "${CLOUD_RENDER_SH}" ]]; then
          renderer="${CLOUD_RENDER_SH}"
        fi
      fi

      if [[ -z "${renderer}" ]]; then
        echo "  [WARN] No diagram renderer script found for ${rel_puml}" >&2
        SKIPPED_ITEMS+=("Diagram: ${rel_puml} (renderer script missing)")
        continue
      fi

      echo "  Rendering ${rel_puml} via $(basename "$(dirname "$(dirname "${renderer}")")")..."
      if bash "${renderer}" "${puml}"; then
        png_path="${puml%.puml}.png"
        if [[ -f "${png_path}" ]]; then
          EXPORTED_FILES+=("${png_path}")
        fi
      else
        echo "  [FAIL] Could not render ${rel_puml}" >&2
        FAILED_ITEMS+=("Diagram: ${rel_puml}")
      fi
    done
  fi
fi

# ---------------------------------------------------------------------------
# Step 2: Export Milestone Markdown Deliverables (PDF & DOCX)
# ---------------------------------------------------------------------------
echo ""
echo "[2/3] Milestone Documents (PDF & DOCX)"

MILESTONE_DOCS=(
  "docs/00-proposal/PROPOSAL.md"
  "docs/01-brd/BRD.md"
  "docs/02-srs/SRS.md"
  "docs/08-report/FINAL_REPORT.md"
)

for rel_doc in "${MILESTONE_DOCS[@]}"; do
  abs_doc="${REPO_ROOT}/${rel_doc}"
  stem="$(basename "${rel_doc%.*}")"

  if [[ ! -f "${abs_doc}" ]]; then
    echo "  [SKIP] Not present yet: ${rel_doc}"
    SKIPPED_ITEMS+=("${rel_doc} (file not present)")
    continue
  fi

  if [[ "${SKIP_PDF}" != "true" ]]; then
    pdf_out="${OUTPUT_DIR}/${stem}.pdf"
    if [[ -f "${PDF_EXPORT_SH}" ]]; then
      echo "  Exporting ${rel_doc} -> ${pdf_out}"
      if bash "${PDF_EXPORT_SH}" "${abs_doc}" "${pdf_out}"; then
        EXPORTED_FILES+=("${pdf_out}")
      else
        echo "  [FAIL] PDF export failed for ${rel_doc}" >&2
        FAILED_ITEMS+=("PDF: ${rel_doc}")
      fi
    else
      echo "  [WARN] pdf-exporter script missing: ${PDF_EXPORT_SH}" >&2
      FAILED_ITEMS+=("PDF: ${rel_doc} (script missing)")
    fi
  fi

  if [[ "${SKIP_DOCX}" != "true" ]]; then
    docx_out="${OUTPUT_DIR}/${stem}.docx"
    echo "  Exporting ${rel_doc} -> ${docx_out}"
    if bash "${DOCX_EXPORT_SH}" "${abs_doc}" "${docx_out}"; then
      EXPORTED_FILES+=("${docx_out}")
    else
      echo "  [FAIL] DOCX export failed for ${rel_doc}" >&2
      FAILED_ITEMS+=("DOCX: ${rel_doc}")
    fi
  fi
done

# ---------------------------------------------------------------------------
# Step 3: Export Presentation Slide Deck (PPTX)
# ---------------------------------------------------------------------------
echo ""
echo "[3/3] Presentation Deck (PPTX)"

SLIDES_REL="docs/09-presentation/SLIDES.md"
SLIDES_ABS="${REPO_ROOT}/${SLIDES_REL}"

if [[ "${SKIP_PPTX}" == "true" ]]; then
  echo "  Skipped (--skip-pptx)."
  SKIPPED_ITEMS+=("Slides (--skip-pptx)")
elif [[ ! -f "${SLIDES_ABS}" ]]; then
  echo "  [SKIP] Not present yet: ${SLIDES_REL}"
  SKIPPED_ITEMS+=("${SLIDES_REL} (file not present)")
else
  pptx_out="${OUTPUT_DIR}/SLIDES.pptx"
  if [[ -f "${PPTX_EXPORT_SH}" ]]; then
    echo "  Exporting ${SLIDES_REL} -> ${pptx_out}"
    if bash "${PPTX_EXPORT_SH}" "${SLIDES_ABS}" "${pptx_out}"; then
      EXPORTED_FILES+=("${pptx_out}")
    else
      echo "  [FAIL] PPTX export failed for ${SLIDES_REL}" >&2
      FAILED_ITEMS+=("PPTX: ${SLIDES_REL}")
    fi
  else
    echo "  [WARN] pptx-exporter script missing: ${PPTX_EXPORT_SH}" >&2
    FAILED_ITEMS+=("PPTX: ${SLIDES_REL} (script missing)")
  fi
fi

# ---------------------------------------------------------------------------
# Manifest Summary
# ---------------------------------------------------------------------------
echo ""
echo "========================================================================"
echo "Export Manifest"
echo "========================================================================"

if [[ ${#EXPORTED_FILES[@]} -eq 0 ]]; then
  echo "  No files exported."
else
  printf "  %-36s  %-8s  %s\n" "FILE" "SIZE" "PATH"
  printf "  %-36s  %-8s  %s\n" "------------------------------------" "--------" "----"
  for artifact in "${EXPORTED_FILES[@]}"; do
    if [[ -f "${artifact}" ]]; then
      fname="$(basename "${artifact}")"
      fsize="$(du -h "${artifact}" | awk '{print $1}')"
      rel_path="${artifact#"${REPO_ROOT}/"}"
      printf "  %-36s  %-8s  %s\n" "${fname}" "${fsize}" "${rel_path}"
    fi
  done
fi

if [[ ${#SKIPPED_ITEMS[@]} -gt 0 ]]; then
  echo ""
  echo "Skipped (${#SKIPPED_ITEMS[@]}):"
  for item in "${SKIPPED_ITEMS[@]}"; do
    echo "  - ${item}"
  done
fi

if [[ ${#FAILED_ITEMS[@]} -gt 0 ]]; then
  echo ""
  echo "Failed (${#FAILED_ITEMS[@]}):" >&2
  for item in "${FAILED_ITEMS[@]}"; do
    echo "  - ${item}" >&2
  done
  exit 1
fi

echo ""
echo "Bundle export complete."
