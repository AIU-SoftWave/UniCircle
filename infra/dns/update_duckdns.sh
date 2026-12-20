#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — DuckDNS A-Record Sync for APP_DOMAIN (ADR-006 amendment)
# Points <DUCKDNS_SUBDOMAIN>.duckdns.org at the ephemeral public IPv4 of
# unicircle-app-ec2 after every AWS Academy Learner Lab restart.
# Free alternative to the Cloudflare zone in update_dns.sh, with the same options.
# Uses curl + python3 (no jq). The token never appears in argv or output.
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

DEFAULT_ENV_FILE="${UNICIRCLE_DUCKDNS_ENV:-${HOME}/.config/unicircle/duckdns.env}"
STATE_FILE="${UNICIRCLE_STATE_FILE:-${INFRA_DIR}/state.env}"
DUCKDNS_API="${DUCKDNS_API:-https://www.duckdns.org/update}"
HTTP_TIMEOUT_SECONDS="${HTTP_TIMEOUT_SECONDS:-30}"
WAIT_TIMEOUT_SECONDS="${WAIT_TIMEOUT_SECONDS:-180}"

ENV_FILE=""
IP_OVERRIDE=""
DRY_RUN=false
DELETE=false
WAIT=false

usage() {
  cat <<'EOF'
Usage:
  infra/dns/update_duckdns.sh [options]

Points <DUCKDNS_SUBDOMAIN>.duckdns.org (APP_DOMAIN) at the current public
IPv4 of unicircle-app-ec2.

Configuration (environment overrides the env file):
  DUCKDNS_SUBDOMAIN  Subdomain only, e.g. unicircle-demo (for unicircle-demo.duckdns.org)
  DUCKDNS_TOKEN      Account token from https://www.duckdns.org (keep secret)

Options:
  --env-file <path>  Env file to read (default: $UNICIRCLE_DUCKDNS_ENV or
                     ~/.config/unicircle/duckdns.env)
  --ip <addr>        Target public IPv4 (default: APP_PUBLIC_IP from infra/state.env)
  --dry-run          Print the intended change with the IP redacted; no API call
  --delete           Clear the record's IP (used at teardown)
  --wait             After an update, poll public DNS until the name returns the new IP
  --timeout <secs>   Upper bound for --wait (default: 180)
  -h, --help         Show this help

Exit codes:
  0  Success (or dry run printed)
  1  Validation, API, or DNS propagation error

Never commit the env file or share DUCKDNS_TOKEN.
EOF
}

log() { printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

while (( $# )); do
  case "$1" in
    --env-file)
      (( $# >= 2 )) && [[ -n "$2" && "$2" != --* ]] || die "--env-file requires a path. See --help."
      ENV_FILE="$2"; shift 2 ;;
    --ip)
      (( $# >= 2 )) && [[ -n "$2" && "$2" != --* ]] || die "--ip requires an IPv4 address. See --help."
      IP_OVERRIDE="$2"; shift 2 ;;
    --dry-run) DRY_RUN=true; shift ;;
    --delete) DELETE=true; shift ;;
    --wait) WAIT=true; shift ;;
    --timeout)
      (( $# >= 2 )) && [[ "$2" =~ ^[0-9]+$ ]] || die "--timeout requires a number of seconds."
      WAIT_TIMEOUT_SECONDS="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "Unknown option: $1" ;;
  esac
done

command -v curl >/dev/null 2>&1 || die "curl is required."
command -v python3 >/dev/null 2>&1 || die "python3 is required."

# Tracing stays off from here so `bash -x` can never print the token.
{ set +x; } 2>/dev/null

# Environment values win over the env file, so save them before sourcing it.
env_subdomain="${DUCKDNS_SUBDOMAIN:-}"
env_token="${DUCKDNS_TOKEN:-}"
ENV_FILE="${ENV_FILE:-${DEFAULT_ENV_FILE}}"
if [[ -f "${ENV_FILE}" ]]; then
  perms="$(stat -c '%a' "${ENV_FILE}" 2>/dev/null || echo 600)"
  [[ "${perms}" == "600" || "${perms}" == "400" ]] \
    || log "WARNING: ${ENV_FILE} has mode ${perms}; run: chmod 600 ${ENV_FILE}"
  # shellcheck source=/dev/null
  source "${ENV_FILE}"
fi
DUCKDNS_SUBDOMAIN="${env_subdomain:-${DUCKDNS_SUBDOMAIN:-}}"
DUCKDNS_TOKEN="${env_token:-${DUCKDNS_TOKEN:-}}"

[[ -n "${DUCKDNS_SUBDOMAIN}" ]] || die "DUCKDNS_SUBDOMAIN is not set (env or ${ENV_FILE})."
[[ -n "${DUCKDNS_TOKEN}" ]] || die "DUCKDNS_TOKEN is not set (env or ${ENV_FILE})."
DUCKDNS_SUBDOMAIN="${DUCKDNS_SUBDOMAIN%.duckdns.org}"
[[ "${DUCKDNS_SUBDOMAIN}" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]] \
  || die "DUCKDNS_SUBDOMAIN must be a single lowercase label such as unicircle-demo."
[[ "${DUCKDNS_TOKEN}" =~ ^[0-9a-fA-F-]{36}$ ]] || die "DUCKDNS_TOKEN does not look like a DuckDNS token (UUID)."
APP_DOMAIN="${DUCKDNS_SUBDOMAIN}.duckdns.org"

is_public_ipv4() {
  python3 -I - "$1" <<'PY'
import ipaddress, sys
try:
    ip = ipaddress.IPv4Address(sys.argv[1])
except ValueError:
    sys.exit(1)
sys.exit(0 if ip.is_global else 1)
PY
}

TARGET_IP=""
if [[ "${DELETE}" == false ]]; then
  TARGET_IP="${IP_OVERRIDE}"
  if [[ -z "${TARGET_IP}" && -f "${STATE_FILE}" ]]; then
    TARGET_IP="$(sed -n 's/^APP_PUBLIC_IP="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "${STATE_FILE}" | tail -n1)"
  fi
  [[ -n "${TARGET_IP}" ]] || die "No target IP: pass --ip or run infra/ec2/manage_instances.sh start first."
  is_public_ipv4 "${TARGET_IP}" || die "Target IP is not a public IPv4 address."
fi

if [[ "${DRY_RUN}" == true ]]; then
  if [[ "${DELETE}" == true ]]; then
    log "[dry-run] Would clear the A record for ${APP_DOMAIN}."
  else
    log "[dry-run] Would point ${APP_DOMAIN} at <APP_PUBLIC_IP> (redacted)."
  fi
  exit 0
fi

# The token goes to curl through a config on stdin, so it never shows in `ps`.
call_duckdns() {
  local query="$1" body
  body="$(printf 'url = "%s?%s"\n' "${DUCKDNS_API}" "${query}" \
    | curl -fsS --proto '=https' --tlsv1.2 --max-time "${HTTP_TIMEOUT_SECONDS}" --config -)" \
    || die "DuckDNS API request failed (network or HTTP error)."
  [[ "${body}" == OK* ]] || die "DuckDNS rejected the request (check DUCKDNS_SUBDOMAIN and DUCKDNS_TOKEN)."
}

if [[ "${DELETE}" == true ]]; then
  call_duckdns "domains=${DUCKDNS_SUBDOMAIN}&token=${DUCKDNS_TOKEN}&clear=true"
  log "Cleared the A record for ${APP_DOMAIN}."
  exit 0
fi

call_duckdns "domains=${DUCKDNS_SUBDOMAIN}&token=${DUCKDNS_TOKEN}&ip=${TARGET_IP}"
log "Updated ${APP_DOMAIN} to the current APP_PUBLIC_IP."

[[ "${WAIT}" == true ]] || exit 0

# Ask public resolvers over DoH, so a stale local cache can't hide the change.
resolve_a() {
  local name="$1"
  curl -fsS --max-time 10 -H 'accept: application/dns-json' \
    "https://cloudflare-dns.com/dns-query?name=${name}&type=A" 2>/dev/null \
    | python3 -I -c 'import json,sys
d=json.load(sys.stdin)
print(" ".join(a["data"] for a in d.get("Answer", []) if a.get("type") == 1))' 2>/dev/null || true
}

log "Waiting up to ${WAIT_TIMEOUT_SECONDS}s for public DNS to return the new IP..."
deadline=$(( SECONDS + WAIT_TIMEOUT_SECONDS ))
while (( SECONDS < deadline )); do
  if [[ " $(resolve_a "${APP_DOMAIN}") " == *" ${TARGET_IP} "* ]]; then
    log "DNS OK: ${APP_DOMAIN} resolves to the current APP_PUBLIC_IP."
    exit 0
  fi
  sleep 5
done
die "Timed out after ${WAIT_TIMEOUT_SECONDS}s waiting for ${APP_DOMAIN} to resolve to the new IP."
