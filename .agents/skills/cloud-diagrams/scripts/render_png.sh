#!/usr/bin/env bash
set -euo pipefail

# Render AWS cloud, deployment, sequence, and ERD PlantUML (.puml) files
# strictly to PNG and verify that all outputs remain below 4096px.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
MAX_DIM=4096
TMP_SMOKE_DIR=""

cleanup() {
  if [[ -n "${TMP_SMOKE_DIR}" && -d "${TMP_SMOKE_DIR}" ]]; then
    rm -rf "${TMP_SMOKE_DIR}"
  fi
}
trap cleanup EXIT

usage() {
  cat <<'EOF'
Usage:
  render_png.sh --smoke-test
  render_png.sh <file.puml | directory> [<file.puml | directory> ...]

Options:
  --smoke-test   Render the skill's bundled template(s) into a temp directory
                 to verify PlantUML and PNG dimension checks.
  -h, --help     Show this help message.
EOF
}

resolve_plantuml() {
  if [[ -x "${HOME}/.local/bin/plantuml" ]]; then
    printf '%s\n' "${HOME}/.local/bin/plantuml"
    return 0
  fi
  if command -v plantuml >/dev/null 2>&1; then
    command -v plantuml
    return 0
  fi
  echo "ERROR: plantuml binary not found (checked ~/.local/bin/plantuml and PATH)." >&2
  return 1
}

check_plantuml_version() {
  local bin="$1"
  local ver_out=""
  ver_out="$("${bin}" -version 2>&1 | head -n 1 || true)"
  echo "Using PlantUML: ${bin} (${ver_out})"
  if [[ "${ver_out}" =~ 1\.20(1[0-9]|2[0-2])\. ]]; then
    echo "WARNING: Detected legacy PlantUML (< 1.2023). Prefer installing PlantUML 1.2023+ to ~/.local/bin/plantuml." >&2
  fi
}

expected_png_for() {
  local puml_file="$1"
  local puml_dir base_name custom_name
  puml_dir="$(dirname "${puml_file}")"
  base_name="$(basename "${puml_file}" .puml)"
  custom_name="$(awk '/^[[:space:]]*@startuml[[:space:]]+/{sub(/^[[:space:]]*@startuml[[:space:]]+/, ""); gsub(/[[:space:]\r]+$/, ""); print; exit}' "${puml_file}")"
  custom_name="${custom_name%.png}"
  if [[ -n "${custom_name}" ]]; then
    printf '%s/%s.png\n' "${puml_dir}" "${custom_name}"
  else
    printf '%s/%s.png\n' "${puml_dir}" "${base_name}"
  fi
}

check_png_dimensions() {
  local png_file="$1"
  local dims=""

  if [[ ! -f "${png_file}" ]]; then
    echo "ERROR: Expected PNG output not found: ${png_file}" >&2
    return 1
  fi

  if command -v python3 >/dev/null 2>&1; then
    dims="$(python3 - "${png_file}" <<'PY'
import struct
import sys

path = sys.argv[1]
try:
    from PIL import Image
    with Image.open(path) as img:
        w, h = img.size
    print(f"{w} {h}")
except Exception:
    with open(path, "rb") as f:
        header = f.read(24)
    if len(header) == 24 and header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR":
        w, h = struct.unpack(">II", header[16:24])
        print(f"{w} {h}")
    else:
        sys.exit(1)
PY
)" || dims=""
  fi

  if [[ -z "${dims}" ]] && command -v file >/dev/null 2>&1; then
    dims="$(file "${png_file}" | sed -nE 's/.*PNG image data,[[:space:]]*([0-9]+)[[:space:]]*x[[:space:]]*([0-9]+).*/\1 \2/p')"
  fi

  if [[ -z "${dims}" ]]; then
    echo "ERROR: Unable to determine PNG dimensions for ${png_file}" >&2
    return 1
  fi

  local width height
  read -r width height <<< "${dims}"
  if (( width >= MAX_DIM || height >= MAX_DIM )); then
    echo "ERROR: PNG reached/exceeded ${MAX_DIM}px clipping limit (${width}x${height}): ${png_file}" >&2
    return 1
  fi

  echo "OK: ${png_file} (${width}x${height})"
}

render_file() {
  local bin="$1"
  local puml_file="$2"
  local png_file

  if [[ ! -f "${puml_file}" ]]; then
    echo "ERROR: File not found: ${puml_file}" >&2
    return 1
  fi

  if grep -Eq '^[[:space:]]*!include(url)?[[:space:]]+https?://' "${puml_file}"; then
    echo "ERROR: External HTTP(S) !include detected in ${puml_file}; cloud diagrams must be offline-safe." >&2
    return 1
  fi

  "${bin}" -tpng "${puml_file}"
  png_file="$(expected_png_for "${puml_file}")"
  check_png_dimensions "${png_file}"
}

run_smoke_test() {
  local bin="$1"
  TMP_SMOKE_DIR="$(mktemp -d)"
  cp "${SKILL_DIR}/templates/"*.puml "${TMP_SMOKE_DIR}/"
  local count=0
  local f
  for f in "${TMP_SMOKE_DIR}"/*.puml; do
    render_file "${bin}" "${f}"
    count=$((count + 1))
  done
  echo "Smoke test passed: rendered and verified ${count} cloud diagram template PNG(s)."
}

main() {
  if [[ $# -eq 0 ]]; then
    usage >&2
    exit 1
  fi

  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
  esac

  local plantuml_bin
  plantuml_bin="$(resolve_plantuml)"
  check_plantuml_version "${plantuml_bin}"

  if [[ "$1" == "--smoke-test" ]]; then
    run_smoke_test "${plantuml_bin}"
    exit 0
  fi

  local targets=()
  local arg f
  for arg in "$@"; do
    if [[ -d "${arg}" ]]; then
      while IFS= read -r -d '' f; do
        targets+=("${f}")
      done < <(find "${arg}" -type f -name '*.puml' -print0 | sort -z)
    elif [[ -f "${arg}" ]]; then
      targets+=("${arg}")
    else
      echo "ERROR: Path not found: ${arg}" >&2
      exit 1
    fi
  done

  if [[ ${#targets[@]} -eq 0 ]]; then
    echo "ERROR: No .puml files found in the specified target(s)." >&2
    exit 1
  fi

  for f in "${targets[@]}"; do
    render_file "${plantuml_bin}" "${f}"
  done
}

main "$@"
