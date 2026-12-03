#!/usr/bin/env bash
set -euo pipefail

# Summarize Git commits and merged GitHub PRs per contributor into a
# privacy-safe Markdown section (never outputs email addresses) suitable for
# appending to docs/08-report/CONTRIBUTION_LOG.md.

SINCE_FILTER=""
APPEND_TARGET=""
USE_GH=1

usage() {
  cat <<'EOF'
Usage:
  update_contribution_log.sh [--since <date-or-expr>] [--append <markdown-file>] [--no-gh]

Options:
  --since <expr>   Pass --since=<expr> to git log (e.g. "2026-10-01", "2 weeks ago").
  --append <file>  Append the generated Markdown report to <file> instead of stdout.
  --no-gh          Skip querying GitHub merged PRs via `gh pr list`.
  -h, --help       Show this help message.
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --since)
        if [[ $# -lt 2 ]]; then
          echo "ERROR: --since requires a value." >&2
          exit 1
        fi
        SINCE_FILTER="$2"
        shift 2
        ;;
      --append)
        if [[ $# -lt 2 ]]; then
          echo "ERROR: --append requires a file path." >&2
          exit 1
        fi
        APPEND_TARGET="$2"
        shift 2
        ;;
      --no-gh)
        USE_GH=0
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        echo "ERROR: Unknown argument: $1" >&2
        usage >&2
        exit 1
        ;;
    esac
  done
}

generate_report() {
  local now_utc repo_branch head_sha
  now_utc="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  if ! repo_branch="$(git symbolic-ref --short HEAD 2>/dev/null)"; then
    repo_branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'unknown')"
  fi

  echo "## Contribution Snapshot (${now_utc})"
  echo ""
  if [[ -n "${SINCE_FILTER}" ]]; then
    echo "- **Branch:** \`${repo_branch}\` | **Filter:** \`--since \"${SINCE_FILTER}\"\`"
  else
    echo "- **Branch:** \`${repo_branch}\` | **Scope:** Full Git history"
  fi

  if ! git rev-parse --verify HEAD >/dev/null 2>&1; then
    echo "- **HEAD:** _(no commits yet)_"
    echo ""
    echo "_No commits found in this repository yet._"
    echo ""
    return 0
  fi

  head_sha="$(git rev-parse --short HEAD)"
  echo "- **HEAD:** \`${head_sha}\`"
  echo ""

  echo "### Commits by Contributor"
  echo ""
  echo "| Contributor | Commits | Recent Commit Subjects (up to 3) |"
  echo "| --- | ---: | --- |"

  local git_args=("--no-merges")
  if [[ -n "${SINCE_FILTER}" ]]; then
    git_args+=("--since=${SINCE_FILTER}")
  fi

  local shortlog_out
  shortlog_out="$(git shortlog -sn "${git_args[@]}" HEAD 2>/dev/null || true)"

  if [[ -z "${shortlog_out}" ]]; then
    echo "| _(none)_ | 0 | No non-merge commits in selected range |"
  else
    local line count author subjects
    while IFS= read -r line; do
      [[ -z "${line}" ]] && continue
      count="$(awk '{print $1}' <<< "${line}")"
      author="$(sed -E 's/^[[:space:]]*[0-9]+[[:space:]]+//' <<< "${line}")"
      subjects="$(git log "${git_args[@]}" -F --author="${author}" -n 3 --pretty=format:'%s' HEAD 2>/dev/null \
        | sed 's/|/\\|/g' \
        | paste -sd '; ' - || true)"
      printf '| %s | %s | %s |\n' "${author}" "${count}" "${subjects:-_n/a_}"
    done <<< "${shortlog_out}"
  fi

  echo ""
  echo "### Merged Pull Requests (GitHub)"
  echo ""

  if [[ "${USE_GH}" -eq 0 ]]; then
    echo "_Skipped (\`--no-gh\` enabled)._"
    echo ""
    return 0
  fi

  if ! command -v gh >/dev/null 2>&1; then
    echo "_GitHub CLI (\`gh\`) not installed; run with authenticated \`gh\` to include merged PR metrics._"
    echo ""
    return 0
  fi

  local pr_json=""
  if ! pr_json="$(gh pr list --state merged --limit 200 --json number,title,author,mergedAt 2>/dev/null)"; then
    echo "_Unable to query merged PRs via \`gh pr list\` (not authenticated, offline, or no GitHub remote configured)._"
    echo ""
    return 0
  fi

  if command -v python3 >/dev/null 2>&1; then
    python3 - "${pr_json}" <<'PY'
import json
import sys
from collections import defaultdict

prs = json.loads(sys.argv[1] or "[]")
if not prs:
    print("_No merged pull requests found._")
    sys.exit(0)

by_author = defaultdict(list)
for pr in prs:
    author = (pr.get("author") or {}).get("login") or "unknown"
    num = pr.get("number")
    title = str(pr.get("title") or "").replace("|", "\\|")
    by_author[author].append(f"#{num} {title}")

print("| GitHub Handle | Merged PRs | Recent Merged PRs (up to 3) |")
print("| --- | ---: | --- |")
for author, items in sorted(by_author.items(), key=lambda kv: (-len(kv[1]), kv[0])):
    sample = "; ".join(items[:3])
    print(f"| @{author} | {len(items)} | {sample} |")
PY
  else
    echo "_python3 unavailable to parse \`gh pr list\` JSON output._"
  fi
  echo ""
}

main() {
  parse_args "$@"

  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "ERROR: Must be run inside a Git repository." >&2
    exit 1
  fi

  if [[ -n "${APPEND_TARGET}" ]]; then
    mkdir -p "$(dirname "${APPEND_TARGET}")"
    {
      echo ""
      generate_report
    } >> "${APPEND_TARGET}"
    echo "Appended contribution snapshot to: ${APPEND_TARGET}"
  else
    generate_report
  fi
}

main "$@"
