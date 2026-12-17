#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — Cloudflare DNS A-Record Sync for APP_DOMAIN (Issue #55)
# Keeps a DNS-only (proxied=false) A record pointed at the ephemeral public IPv4
# of unicircle-app-ec2 after every AWS Academy Learner Lab restart.
# Uses Cloudflare API v4 with curl + python3 (no jq). See ADR-006.
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

DEFAULT_ENV_FILE="${UNICIRCLE_CF_ENV:-${HOME}/.config/unicircle/cloudflare.env}"
STATE_FILE="${UNICIRCLE_STATE_FILE:-${INFRA_DIR}/state.env}"
CF_API_BASE="${CF_API_BASE:-https://api.cloudflare.com/client/v4}"
CF_API_BASE="${CF_API_BASE%/}"
CF_TIMEOUT_SECONDS="${CF_TIMEOUT_SECONDS:-30}"
WAIT_TIMEOUT_SECONDS="${WAIT_TIMEOUT_SECONDS:-180}"

DESIRED_RECORD_TTL=60
ENV_FILE=""
IP_OVERRIDE=""
DRY_RUN=false
DELETE=false
WAIT=false
RESPONSE=""

usage() {
  cat <<'EOF'
Usage:
  infra/dns/update_dns.sh [options]

Synchronizes the DNS-only (proxied=false, TTL 60) Cloudflare A record for
APP_DOMAIN to the current public IPv4 of unicircle-app-ec2.

Configuration (environment overrides the env file):
  APP_DOMAIN     Bare hostname under CF_ZONE_NAME (for example unicircle.example.com)
  CF_ZONE_NAME   Cloudflare zone name (for example example.com)
  CF_API_TOKEN   Scoped API token with Zone:Read + Zone.DNS:Edit for that zone

Options:
  --env-file <path>  Env file to read (default: $UNICIRCLE_CF_ENV or
                     ~/.config/unicircle/cloudflare.env)
  --ip <addr>        Target public IPv4 (default: APP_PUBLIC_IP from
                     infra/state.env)
  --dry-run          Print the intended change with IPs redacted; only read
                     endpoints are called
  --delete           Delete the A record (used at teardown)
  --wait             After an update, poll DNS resolution until APP_DOMAIN
                     returns the new IP (bounded by --timeout)
  --timeout <secs>   Upper bound for --wait (default: 180)
  -h, --help         Show this help

Exit codes:
  0  Success (or dry run printed)
  1  Validation, API, or DNS propagation error

Never commit the env file or share CF_API_TOKEN. The token is sent only in
the Authorization header and is never printed, even with bash -x.
EOF
}

log() {
  printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

while (( $# )); do
  case "$1" in
    --env-file)
      (( $# >= 2 )) && [[ -n "$2" && "$2" != --* ]] || die "--env-file requires a path. See --help."
      ENV_FILE="$2"
      shift 2
      ;;
    --ip)
      (( $# >= 2 )) && [[ -n "$2" && "$2" != --* ]] || die "--ip requires an IPv4 address. See --help."
      IP_OVERRIDE="$2"
      shift 2
      ;;
    --timeout)
      (( $# >= 2 )) && [[ -n "$2" && "$2" != --* ]] || die "--timeout requires a number of seconds. See --help."
      WAIT_TIMEOUT_SECONDS="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --delete)
      DELETE=true
      shift
      ;;
    --wait)
      WAIT=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      die "Unknown option: $1"
      ;;
  esac
done

# Defence in depth: xtrace would echo expanded secret values (CF_API_TOKEN).
if [[ $- == *x* ]]; then
  set +x
  printf 'NOTE: xtrace disabled so CF_API_TOKEN cannot leak into trace output.\n' >&2
fi

if [[ "${DELETE}" == true && "${WAIT}" == true ]]; then
  die "--wait cannot be combined with --delete (there is no record left to resolve)."
fi
if [[ ! "${WAIT_TIMEOUT_SECONDS}" =~ ^[0-9]+$ ]] || (( WAIT_TIMEOUT_SECONDS < 1 )); then
  die "--timeout must be a positive integer number of seconds (got: ${WAIT_TIMEOUT_SECONDS})."
fi

if [[ -z "${ENV_FILE}" ]]; then
  ENV_FILE="${DEFAULT_ENV_FILE}"
fi
if [[ ! -f "${ENV_FILE}" || ! -r "${ENV_FILE}" ]]; then
  die "Cloudflare env file not found: ${ENV_FILE}. Create it with: mkdir -p ~/.config/unicircle && cp infra/dns/cloudflare.env.example ~/.config/unicircle/cloudflare.env && chmod 600 ~/.config/unicircle/cloudflare.env"
fi

env_mode="$(stat -c '%a' -- "${ENV_FILE}" 2>/dev/null || true)"
if [[ -n "${env_mode}" && "${env_mode: -2}" != "00" ]]; then
  printf 'WARNING: %s has mode %s and is readable by other users; run: chmod 600 %s\n' \
    "${ENV_FILE}" "${env_mode}" "${ENV_FILE}" >&2
fi

load_env_file() {
  local file="$1" line key value
  while IFS= read -r line || [[ -n "${line}" ]]; do
    line="${line%$'\r'}"
    if [[ "${line}" =~ ^[[:space:]]*$ || "${line}" =~ ^[[:space:]]*# ]]; then
      continue
    fi
    line="${line#export }"
    [[ "${line}" == *=* ]] || continue
    key="${line%%=*}"
    key="${key//[[:space:]]/}"
    value="${line#*=}"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    if (( ${#value} >= 2 )) && [[ ( "${value}" == \"*\" && "${value}" == *\" ) || ( "${value}" == \'*\' && "${value}" == *\' ) ]]; then
      value="${value:1:${#value}-2}"
    fi
    case "${key}" in
      APP_DOMAIN|CF_ZONE_NAME|CF_API_TOKEN)
        if [[ -z "${!key:-}" ]]; then
          printf -v "${key}" '%s' "${value}"
        fi
        ;;
      *)
        ;;
    esac
  done < "${file}"
}

load_env_file "${ENV_FILE}"

APP_DOMAIN="${APP_DOMAIN:-}"
CF_ZONE_NAME="${CF_ZONE_NAME:-}"
CF_API_TOKEN="${CF_API_TOKEN:-}"

for required_var in APP_DOMAIN CF_ZONE_NAME CF_API_TOKEN; do
  if [[ -z "${!required_var:-}" ]]; then
    die "${required_var} is not set. Export it or add it to ${ENV_FILE} (see infra/dns/cloudflare.env.example)."
  fi
  if [[ "${!required_var}" == \<*\> ]]; then
    die "${required_var} still holds the placeholder ${!required_var}; set a real value in ${ENV_FILE}."
  fi
done

if [[ "${CF_API_TOKEN}" == *[[:space:]]* || ! "${CF_API_TOKEN}" =~ ^[A-Za-z0-9_.~-]+$ ]]; then
  die "CF_API_TOKEN contains unexpected characters; paste the token value only (no quotes or spaces)."
fi
if [[ "${CF_API_TOKEN}" =~ ^[0-9a-fA-F]{37}$ ]]; then
  die "CF_API_TOKEN looks like a Cloudflare Global API Key. Create a scoped API Token (Zone:Read, Zone.DNS:Edit for ${CF_ZONE_NAME}) instead."
fi

APP_DOMAIN="${APP_DOMAIN,,}"
CF_ZONE_NAME="${CF_ZONE_NAME,,}"

for required_tool in curl python3; do
  command -v "${required_tool}" >/dev/null 2>&1 || die "${required_tool} is required but was not found in PATH."
done

case "${CF_API_BASE}" in
  https://*) ;;
  http://127.0.0.1|http://127.0.0.1:*|http://localhost|http://localhost:*)
    log "WARNING: CF_API_BASE=${CF_API_BASE} is plain HTTP (loopback stub only; never use for real Cloudflare calls)."
    ;;
  *)
    die "CF_API_BASE must be an https:// URL (default: https://api.cloudflare.com/client/v4)."
    ;;
esac

python3 - "${APP_DOMAIN}" "${CF_ZONE_NAME}" <<'PY'
import ipaddress
import re
import sys

app_domain, zone_name = sys.argv[1], sys.argv[2]
label = re.compile(r"^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$")


def fail(message):
    print(f"ERROR: {message}", file=sys.stderr)
    raise SystemExit(1)


def check_host(name: str, var: str) -> None:
    if not name:
        fail(f"{var} is empty.")
    if "://" in name:
        fail(f"{var}={name!r} must be a bare hostname, not a URL (remove the scheme, e.g. https://).")
    if "*" in name:
        fail(f"{var}={name!r} must be an exact hostname, not a wildcard.")
    if any(ch in name for ch in "/:?@ "):
        fail(f"{var}={name!r} must be a bare hostname (no scheme, port, path, or spaces).")
    if len(name) > 253:
        fail(f"{var}={name!r} is longer than 253 characters.")
    try:
        ipaddress.ip_address(name)
    except ValueError:
        pass
    else:
        fail(f"{var}={name!r} is an IP address, not a DNS hostname.")
    if "." not in name:
        fail(f"{var}={name!r} must be a fully qualified domain name (for example unicircle.example.com).")
    for part in name.split("."):
        if not label.match(part):
            fail(f"{var}={name!r} is not a valid hostname (bad label {part!r}).")


check_host(zone_name, "CF_ZONE_NAME")
check_host(app_domain, "APP_DOMAIN")

if app_domain != zone_name and not app_domain.endswith("." + zone_name):
    fail(
        f"APP_DOMAIN={app_domain!r} is outside CF_ZONE_NAME={zone_name!r}; "
        f"use {app_domain.split('.', 1)[-1]!r} as the zone or pick a host under {zone_name!r}."
    )
PY

if [[ -n "${IP_OVERRIDE}" ]]; then
  TARGET_IP="${IP_OVERRIDE}"
elif [[ "${DELETE}" == true ]]; then
  TARGET_IP=""
else
  if [[ ! -f "${STATE_FILE}" ]]; then
    die "${STATE_FILE} not found. Run infra/ec2/provision_ec2.sh (or manage_instances.sh start) first, or pass --ip <addr>."
  fi
  TARGET_IP="$(sed -n 's/^APP_PUBLIC_IP=//p' "${STATE_FILE}" | tail -n 1)"
  TARGET_IP="${TARGET_IP%\"}"
  TARGET_IP="${TARGET_IP#\"}"
  TARGET_IP="${TARGET_IP%\'}"
  TARGET_IP="${TARGET_IP#\'}"
  TARGET_IP="${TARGET_IP//[[:space:]]/}"
  if [[ -z "${TARGET_IP}" ]]; then
    die "${STATE_FILE} has no APP_PUBLIC_IP (the instance may be stopped). Start it with infra/ec2/manage_instances.sh start or pass --ip <addr>."
  fi
fi

if [[ -n "${TARGET_IP}" ]]; then
  python3 - "${TARGET_IP}" <<'PY'
import ipaddress
import sys

raw = sys.argv[1].strip()
try:
    addr = ipaddress.IPv4Address(raw)
except ValueError:
    print(f"ERROR: {raw!r} is not a valid IPv4 address (expected a.b.c.d, got nothing like an EC2 public IPv4).", file=sys.stderr)
    raise SystemExit(1)
if not addr.is_global or addr.is_multicast:
    print(f"ERROR: refusing to publish non-public IPv4 {addr}; APP_PUBLIC_IP must be the EC2 public address.", file=sys.stderr)
    raise SystemExit(1)
PY
  TARGET_IP="$(printf '%s' "${TARGET_IP}" | tr -d '[:space:]')"
fi

# --- Cloudflare API v4 helpers (curl + python3, token kept out of argv) ---

cf_curl() {
  local method="$1" path="$2" body="${3-}"
  local -a args=(
    --silent --show-error --fail-with-body
    --request "${method}"
    --max-time "${CF_TIMEOUT_SECONDS}"
    --header 'Accept: application/json'
    --write-out '\n%{http_code}'
  )
  if [[ "${CF_API_BASE}" == https://* ]]; then
    args+=(--proto '=https' --proto-redir '=https' --tlsv1.2)
  fi
  if [[ -n "${body}" ]]; then
    args+=(--header 'Content-Type: application/json' --data "${body}")
  fi
  # The token travels in the request header read from stdin (never argv or disk).
  printf 'header = "Authorization: Bearer %s"\n' "${CF_API_TOKEN}" \
    | curl --config - "${args[@]}" "${CF_API_BASE}${path}"
}

print_api_errors() {
  local raw="$1"
  python3 - "${raw}" <<'PY'
import json
import sys

raw = sys.argv[1].strip()
if not raw:
    print("  (empty response body)", file=sys.stderr)
    raise SystemExit(0)
try:
    doc = json.loads(raw)
except json.JSONDecodeError:
    print("  (response was not JSON; check CF_API_BASE and network connectivity)", file=sys.stderr)
    raise SystemExit(0)
if not isinstance(doc, dict):
    print("  (unexpected JSON response shape)", file=sys.stderr)
    raise SystemExit(0)
errors = doc.get("errors") or []
if not errors:
    print("  (Cloudflare returned no error detail)", file=sys.stderr)
for err in errors:
    if isinstance(err, dict):
        print(f"  Cloudflare error {err.get('code')}: {err.get('message')}", file=sys.stderr)
PY
}

validate_api_success() {
  local raw="$1" context="$2"
  local parsed
  if ! parsed="$(python3 - "${raw}" <<'PY'
import json
import sys

raw = sys.argv[1].strip()
try:
    doc = json.loads(raw)
except json.JSONDecodeError as exc:
    print(f"  Cloudflare response was not valid JSON: {exc}", file=sys.stderr)
    raise SystemExit(1)
if not isinstance(doc, dict) or doc.get("success") is not True:
    raise SystemExit(1)
PY
)"; then
    printf 'ERROR: Cloudflare API call failed: %s\n' "${context}" >&2
    [[ -n "${parsed}" ]] && printf '%s\n' "${parsed}" >&2
    print_api_errors "${raw}" >&2
    return 1
  fi
  return 0
}

HINT=""

cf_call() {
  local method="$1" path="$2" context="$3" body="${4-}"
  local raw rc=0 http_status
  raw="$(cf_curl "${method}" "${path}" "${body}")" || rc=$?
  if [[ "${raw}" == *$'\n'* ]]; then
    http_status="${raw##*$'\n'}"
    RESPONSE="${raw%$'\n'*}"
  else
    http_status="000"
    RESPONSE="${raw}"
  fi

  if (( rc != 0 )); then
    printf 'ERROR: Cloudflare API %s %s failed (%s, curl exit %s, HTTP %s).\n' \
      "${method}" "${context}" "${path}" "${rc}" "${http_status}" >&2
    print_api_errors "${RESPONSE}" >&2
    case "${HINT}" in
      zone) printf 'HINT: check CF_ZONE_NAME and that CF_API_TOKEN has Zone:Read for that zone.\n' >&2 ;;
      write) printf 'HINT: check that CF_API_TOKEN is an active scoped token with Zone.DNS:Edit for CF_ZONE_NAME.\n' >&2 ;;
      *) printf 'HINT: check network connectivity to %s and that CF_API_TOKEN is valid.\n' "${CF_API_BASE}" >&2 ;;
    esac
    exit 1
  fi

  if ! validate_api_success "${RESPONSE}" "${method} ${context} (HTTP ${http_status})"; then
    case "${HINT}" in
      zone) printf 'HINT: check CF_ZONE_NAME and the Zone:Read permission on CF_API_TOKEN.\n' >&2 ;;
      write) printf 'HINT: check that CF_API_TOKEN has Zone.DNS:Edit for CF_ZONE_NAME.\n' >&2 ;;
      *) ;;
    esac
    exit 1
  fi
}

parse_zone_id() {
  python3 -c 'import json, sys
doc = json.loads(sys.argv[1])
for zone in doc.get("result") or []:
    if isinstance(zone, dict) and str(zone.get("name", "")).lower() == sys.argv[2]:
        print(zone["id"])
        raise SystemExit(0)
raise SystemExit(1)
' "${1}" "${2}"
}

build_record_payload() {
  python3 - "${APP_DOMAIN}" "${TARGET_IP}" "${DESIRED_RECORD_TTL}" <<'PY'
import json
import sys

name, content, ttl = sys.argv[1:4]
print(json.dumps({
    "type": "A",
    "name": name,
    "content": content,
    "ttl": int(ttl),
    "proxied": False,
    "comment": "UniCircle app EC2; managed by infra/dns/update_dns.sh",
}))
PY
}

resolve_a_records() {
  local name="$1"
  if command -v dig >/dev/null 2>&1; then
    dig +short +time=2 +tries=1 A "${name}" 2>/dev/null \
      | grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$' || true
    return 0
  fi
  python3 -c 'import socket, sys
try:
    infos = socket.getaddrinfo(sys.argv[1], None, socket.AF_INET)
except OSError:
    raise SystemExit(0)
for addr in sorted({info[4][0] for info in infos}):
    print(addr)
' "${name}"
}

wait_for_resolution() {
  local deadline=$(( $(date +%s) + WAIT_TIMEOUT_SECONDS ))
  local resolved
  log "Waiting up to ${WAIT_TIMEOUT_SECONDS}s for ${APP_DOMAIN} to resolve to ${TARGET_IP}..."
  while :; do
    resolved="$(resolve_a_records "${APP_DOMAIN}")"
    if grep -qxF "${TARGET_IP}" <<< "${resolved}"; then
      log "DNS propagation confirmed: ${APP_DOMAIN} resolves to ${TARGET_IP}."
      return 0
    fi
    if (( $(date +%s) >= deadline )); then
      printf 'ERROR: Cloudflare A record was updated, but %s did not resolve to the new IP within %ss (resolved: %s). Re-run with --wait after DNS propagates.\n' \
        "${APP_DOMAIN}" "${WAIT_TIMEOUT_SECONDS}" "${resolved//$'\n'/, }" >&2
      return 1
    fi
    sleep 5
  done
}

# --- 1. Look up the zone ID by name ---

HINT="zone"
cf_call GET "/zones?name=${CF_ZONE_NAME}&per_page=50" "zone lookup for ${CF_ZONE_NAME}"
if ! ZONE_ID="$(parse_zone_id "${RESPONSE}" "${CF_ZONE_NAME}")"; then
  die "No Cloudflare zone named '${CF_ZONE_NAME}' was found for this token. Check CF_ZONE_NAME (the zone must already be active in the account that owns CF_API_TOKEN)."
fi
log "Found Cloudflare zone ${CF_ZONE_NAME} (${ZONE_ID})."

# --- 2. Look up the existing A record for APP_DOMAIN ---

HINT=""
cf_call GET "/zones/${ZONE_ID}/dns_records?type=A&name=${APP_DOMAIN}&per_page=50" "A record lookup for ${APP_DOMAIN}"

record_fields="$(printf '%s' "${RESPONSE}" | python3 -c 'import json, sys
doc = json.load(sys.stdin)
for rec in doc.get("result") or []:
    if isinstance(rec, dict) and rec.get("type") == "A" and str(rec.get("name", "")).lower() == sys.argv[1]:
        print(rec.get("id", ""))
        print(rec.get("content", ""))
        print("true" if rec.get("proxied") else "false")
        print(rec.get("ttl", ""))
        break
' "${APP_DOMAIN}")"
RECORD_ID=""
RECORD_IP=""
RECORD_PROXIED=""
RECORD_TTL=""
if [[ -n "${record_fields}" ]]; then
  {
    IFS= read -r RECORD_ID
    IFS= read -r RECORD_IP
    IFS= read -r RECORD_PROXIED
    IFS= read -r RECORD_TTL
  } <<< "${record_fields}"
fi

# --- 3. Delete mode ---

if [[ "${DELETE}" == true ]]; then
  if [[ -z "${RECORD_ID}" ]]; then
    log "No A record exists for ${APP_DOMAIN}; nothing to delete."
    exit 0
  fi
  if [[ "${DRY_RUN}" == true ]]; then
    printf 'DRY RUN: would DELETE A record %s (id %s) currently pointing at <CURRENT_A_RECORD_IP>. No changes sent to Cloudflare.\n' \
      "${APP_DOMAIN}" "${RECORD_ID}"
    exit 0
  fi
  HINT="write"
  cf_call DELETE "/zones/${ZONE_ID}/dns_records/${RECORD_ID}" "delete A record for ${APP_DOMAIN}"
  log "Deleted A record ${APP_DOMAIN} (id ${RECORD_ID}) from zone ${CF_ZONE_NAME}."
  exit 0
fi

# --- 4. Create or update the DNS-only A record ---

needs_update=false
if [[ -z "${RECORD_ID}" ]]; then
  needs_update=true
  plan="CREATE A record ${APP_DOMAIN} -> <APP_PUBLIC_IP> (TTL ${DESIRED_RECORD_TTL}, proxied=false)"
elif [[ "${RECORD_IP}" != "${TARGET_IP}" || "${RECORD_PROXIED}" != "false" || "${RECORD_TTL}" != "${DESIRED_RECORD_TTL}" ]]; then
  needs_update=true
  plan="UPDATE A record ${APP_DOMAIN} (id ${RECORD_ID}): <CURRENT_A_RECORD_IP> -> <APP_PUBLIC_IP> (TTL ${DESIRED_RECORD_TTL}, proxied=false)"
else
  plan="NO CHANGE: A record ${APP_DOMAIN} already points at <APP_PUBLIC_IP> (TTL ${DESIRED_RECORD_TTL}, proxied=false)"
fi

if [[ "${DRY_RUN}" == true ]]; then
  printf 'DRY RUN (zone %s, id %s): %s. No changes sent to Cloudflare.\n' "${CF_ZONE_NAME}" "${ZONE_ID}" "${plan}"
  exit 0
fi

if [[ "${needs_update}" != true ]]; then
  log "A record ${APP_DOMAIN} already points at ${TARGET_IP} (TTL ${DESIRED_RECORD_TTL}, DNS-only); no change needed."
else
  payload="$(build_record_payload)"
  HINT="write"
  if [[ -z "${RECORD_ID}" ]]; then
    cf_call POST "/zones/${ZONE_ID}/dns_records" "create A record for ${APP_DOMAIN}" "${payload}"
    log "Created DNS-only A record ${APP_DOMAIN} -> ${TARGET_IP} (TTL ${DESIRED_RECORD_TTL}, proxied=false) in zone ${CF_ZONE_NAME}."
  else
    cf_call PUT "/zones/${ZONE_ID}/dns_records/${RECORD_ID}" "update A record for ${APP_DOMAIN}" "${payload}"
    log "Updated DNS-only A record ${APP_DOMAIN} -> ${TARGET_IP} (TTL ${DESIRED_RECORD_TTL}, proxied=false) in zone ${CF_ZONE_NAME}."
  fi
fi

if [[ "${WAIT}" == true ]]; then
  wait_for_resolution
fi
