#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — EC2 Session Lifecycle Manager (start | stop | status)
# Role 2: AWS Compute & Networking (@Omaral-Mukhtar)
# Handles 4-hour AWS Academy Learner Lab stop/start resets, ephemeral IPv4
# refresh, and idempotent sg-app SSH CIDR rotation.
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${INFRA_DIR}/config.env"
STATE_FILE="${INFRA_DIR}/state.env"

usage() {
  cat <<'EOF'
Usage:
  infra/ec2/manage_instances.sh <start|stop|status>

Commands:
  start   Start Private DB EC2 first, then Public App EC2; wait for health;
          refresh APP_PUBLIC_IP in infra/state.env; rotate OPERATOR_CIDR in sg-app.
          When UPDATE_DNS=true (infra/config.env or environment), also point
          APP_DOMAIN at the refreshed APP_PUBLIC_IP: DNS_PROVIDER=cloudflare
          (default) runs infra/dns/update_dns.sh --wait; DNS_PROVIDER=duckdns
          runs infra/dns/update_duckdns.sh --wait.
  stop    Stop Public App EC2 and Private DB EC2 cleanly to conserve Learner Lab credits.
  status  Show current EC2 states, private/public IPs, and sg-app TCP/22 allowlist.
EOF
}

log() {
  printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

save_state_var() {
  local key="$1"
  local value="$2"
  local tmp_file
  touch "${STATE_FILE}"
  chmod 600 "${STATE_FILE}"
  tmp_file="$(mktemp)"
  grep -v "^${key}=" "${STATE_FILE}" > "${tmp_file}" || true
  printf '%s="%s"\n' "${key}" "${value}" >> "${tmp_file}"
  mv "${tmp_file}" "${STATE_FILE}"
  chmod 600 "${STATE_FILE}"
}

discover_instance_id() {
  local name_tag="$1"
  local id
  id="$(aws ec2 describe-instances \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
              "Name=tag:Name,Values=${name_tag}" \
              "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query 'Reservations[0].Instances[0].InstanceId' --output text)"
  if [[ "${id}" == "None" ]]; then
    id=""
  fi
  printf '%s' "${id}"
}

rotate_ssh_cidr() {
  local sg_id="$1"
  local desired_cidr="$2"
  local existing_cidrs cidr
  local -a existing_arr=()

  if [[ -z "${desired_cidr}" || "${desired_cidr}" == *"<OPERATOR_IP>"* ]]; then
    die "Set OPERATOR_CIDR to your current IP/32 in ${CONFIG_FILE} before running start."
  fi
  if [[ ! "${desired_cidr}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then
    die "OPERATOR_CIDR must be a single-host /32 CIDR (got: ${desired_cidr})."
  fi

  # shellcheck disable=SC2016
  existing_cidrs="$(aws ec2 describe-security-groups \
    --region "${AWS_REGION}" \
    --group-ids "${sg_id}" \
    --query 'SecurityGroups[0].IpPermissions[?FromPort==`22` && ToPort==`22` && IpProtocol==`tcp`].IpRanges[].CidrIp' \
    --output text)"

  if [[ -n "${existing_cidrs}" && "${existing_cidrs}" != "None" ]]; then
    read -r -a existing_arr <<< "${existing_cidrs}"
  fi

  for cidr in "${existing_arr[@]}"; do
    if [[ "${cidr}" != "${desired_cidr}" ]]; then
      log "Revoking stale SSH CIDR on sg-app (${sg_id}): ${cidr}"
      aws ec2 revoke-security-group-ingress \
        --region "${AWS_REGION}" \
        --group-id "${sg_id}" \
        --protocol tcp --port 22 --cidr "${cidr}" >/dev/null 2>&1 || true
    fi
  done

  if ! grep -qwF "${desired_cidr}" <<< "${existing_cidrs}"; then
    log "Authorizing OPERATOR_CIDR (${desired_cidr}) on sg-app (${sg_id}) port 22/tcp..."
    aws ec2 authorize-security-group-ingress \
      --region "${AWS_REGION}" \
      --group-id "${sg_id}" \
      --ip-permissions "[{\"IpProtocol\":\"tcp\",\"FromPort\":22,\"ToPort\":22,\"IpRanges\":[{\"CidrIp\":\"${desired_cidr}\",\"Description\":\"Operator SSH and bastion entry\"}]}]" >/dev/null
  else
    log "OPERATOR_CIDR (${desired_cidr}) already authorized on sg-app (${sg_id})."
  fi
}

refresh_dns_if_enabled() {
  local dns_script provider_name
  if [[ "${UPDATE_DNS}" != "true" ]]; then
    return 0
  fi
  case "${DNS_PROVIDER}" in
    cloudflare) dns_script="${INFRA_DIR}/dns/update_dns.sh"; provider_name="Cloudflare" ;;
    duckdns) dns_script="${INFRA_DIR}/dns/update_duckdns.sh"; provider_name="DuckDNS" ;;
    *) die "Unknown DNS_PROVIDER '${DNS_PROVIDER}' (expected cloudflare or duckdns)." ;;
  esac
  if [[ ! -f "${dns_script}" ]]; then
    die "UPDATE_DNS=true but ${dns_script} is missing."
  fi
  log "UPDATE_DNS=true: syncing ${provider_name} A record for APP_DOMAIN via infra/dns/$(basename "${dns_script}") --wait..."
  if ! bash "${dns_script}" --wait; then
    die "EC2 instances are running, but the ${provider_name} DNS update failed. Fix its env file and re-run: infra/dns/$(basename "${dns_script}") --wait"
  fi
}

# --- 1. Parse Arguments & Load Config ---
if [[ $# -ne 1 ]]; then
  usage >&2
  exit 1
fi
ACTION="$1"
if [[ "${ACTION}" == "-h" || "${ACTION}" == "--help" ]]; then
  usage
  exit 0
fi
if [[ "${ACTION}" != "start" && "${ACTION}" != "stop" && "${ACTION}" != "status" ]]; then
  usage >&2
  die "Unknown command: ${ACTION}"
fi

if [[ ! -f "${CONFIG_FILE}" ]]; then
  die "Missing ${CONFIG_FILE}. Run: cp infra/config.env.example infra/config.env"
fi

# shellcheck source=/dev/null
source "${CONFIG_FILE}"
if [[ -f "${STATE_FILE}" ]]; then
  # shellcheck source=/dev/null
  source "${STATE_FILE}"
fi

AWS_REGION="${AWS_REGION:-us-east-1}"
PROJECT_TAG="${PROJECT_TAG:-CSE363}"
OPERATOR_CIDR="${OPERATOR_CIDR:-}"
UPDATE_DNS="${UPDATE_DNS:-false}"
DNS_PROVIDER="${DNS_PROVIDER:-cloudflare}"

if ! command -v aws >/dev/null 2>&1 || [[ "$(aws --version 2>&1)" != aws-cli/2.* ]]; then
  die "AWS CLI v2 is required."
fi
if [[ "${AWS_REGION}" != "us-east-1" && "${AWS_REGION}" != "us-west-2" ]]; then
  die "AWS_REGION must be us-east-1 or us-west-2 (got: ${AWS_REGION})."
fi

aws sts get-caller-identity --region "${AWS_REGION}" --query Account --output text >/dev/null \
  || die "AWS STS credentials are invalid or expired."

APP_INSTANCE_ID="${APP_INSTANCE_ID:-$(discover_instance_id unicircle-app-ec2)}"
DB_INSTANCE_ID="${DB_INSTANCE_ID:-$(discover_instance_id unicircle-db-ec2)}"

if [[ -z "${SG_APP_ID:-}" ]]; then
  SG_APP_ID="$(aws ec2 describe-security-groups \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=group-name,Values=unicircle-sg-app" \
    --query 'SecurityGroups[0].GroupId' --output text)"
  if [[ "${SG_APP_ID}" == "None" ]]; then
    SG_APP_ID=""
  fi
fi

# --- 2. Execute Subcommand ---
case "${ACTION}" in
  start)
    if [[ -z "${APP_INSTANCE_ID}" ]]; then
      die "No unicircle-app-ec2 instance found. Run infra/ec2/provision_ec2.sh first."
    fi

    START_EPOCH="$(date +%s)"
    WAIT_IDS=()

    if [[ -n "${DB_INSTANCE_ID}" ]]; then
      log "Starting Private DB EC2 first (${DB_INSTANCE_ID})..."
      aws ec2 start-instances --region "${AWS_REGION}" --instance-ids "${DB_INSTANCE_ID}" >/dev/null
      aws ec2 wait instance-running --region "${AWS_REGION}" --instance-ids "${DB_INSTANCE_ID}"
      WAIT_IDS+=("${DB_INSTANCE_ID}")
      log "Private DB EC2 (${DB_INSTANCE_ID}) is running."
    fi

    log "Starting Public App EC2 (${APP_INSTANCE_ID})..."
    aws ec2 start-instances --region "${AWS_REGION}" --instance-ids "${APP_INSTANCE_ID}" >/dev/null
    aws ec2 wait instance-running --region "${AWS_REGION}" --instance-ids "${APP_INSTANCE_ID}"
    WAIT_IDS+=("${APP_INSTANCE_ID}")

    log "Waiting for instance-status-ok (2/2 checks) on: ${WAIT_IDS[*]}..."
    aws ec2 wait instance-status-ok --region "${AWS_REGION}" --instance-ids "${WAIT_IDS[@]}"
    DONE_EPOCH="$(date +%s)"
    log "[measured] Session start completed in $((DONE_EPOCH - START_EPOCH))s"

    APP_PUBLIC_IP="$(aws ec2 describe-instances --region "${AWS_REGION}" --instance-ids "${APP_INSTANCE_ID}" \
      --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
    APP_PRIVATE_IP="$(aws ec2 describe-instances --region "${AWS_REGION}" --instance-ids "${APP_INSTANCE_ID}" \
      --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)"
    save_state_var "APP_INSTANCE_ID" "${APP_INSTANCE_ID}"
    save_state_var "APP_PUBLIC_IP" "${APP_PUBLIC_IP}"
    save_state_var "APP_PRIVATE_IP" "${APP_PRIVATE_IP}"

    DB_PRIVATE_IP=""
    if [[ -n "${DB_INSTANCE_ID}" ]]; then
      DB_PRIVATE_IP="$(aws ec2 describe-instances --region "${AWS_REGION}" --instance-ids "${DB_INSTANCE_ID}" \
        --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)"
      save_state_var "DB_INSTANCE_ID" "${DB_INSTANCE_ID}"
      save_state_var "DB_PRIVATE_IP" "${DB_PRIVATE_IP}"
    fi

    if [[ -n "${SG_APP_ID}" ]]; then
      rotate_ssh_cidr "${SG_APP_ID}" "${OPERATOR_CIDR}"
    fi

    refresh_dns_if_enabled

    cat <<EOF
Session ready:
  APP_INSTANCE_ID = ${APP_INSTANCE_ID}
  APP_PUBLIC_IP   = ${APP_PUBLIC_IP} (ephemeral — update local DNS/client config if needed)
  APP_PRIVATE_IP  = ${APP_PRIVATE_IP}
  DB_INSTANCE_ID  = ${DB_INSTANCE_ID:-<none>}
  DB_PRIVATE_IP   = ${DB_PRIVATE_IP:-<none>}
EOF
    ;;

  stop)
    STOP_IDS=()
    if [[ -n "${APP_INSTANCE_ID}" ]]; then
      STOP_IDS+=("${APP_INSTANCE_ID}")
    fi
    if [[ -n "${DB_INSTANCE_ID}" ]]; then
      STOP_IDS+=("${DB_INSTANCE_ID}")
    fi
    if [[ ${#STOP_IDS[@]} -eq 0 ]]; then
      log "No running or stopped UniCircle EC2 instances found."
      exit 0
    fi

    log "Stopping EC2 instance(s) to conserve Learner Lab credits: ${STOP_IDS[*]}..."
    aws ec2 stop-instances --region "${AWS_REGION}" --instance-ids "${STOP_IDS[@]}" >/dev/null
    aws ec2 wait instance-stopped --region "${AWS_REGION}" --instance-ids "${STOP_IDS[@]}"
    save_state_var "APP_PUBLIC_IP" ""
    log "All UniCircle EC2 instances are stopped (ephemeral public IPv4 released)."
    ;;

  status)
    log "EC2 instance status in ${AWS_REGION} (Project=${PROJECT_TAG}):"
    # shellcheck disable=SC2016
    aws ec2 describe-instances \
      --region "${AWS_REGION}" \
      --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
                "Name=instance-state-name,Values=pending,running,stopping,stopped" \
      --query 'Reservations[].Instances[].[Tags[?Key==`Name`]|[0].Value,InstanceId,InstanceType,State.Name,Placement.AvailabilityZone,PrivateIpAddress,PublicIpAddress]' \
      --output table

    if [[ -n "${SG_APP_ID}" ]]; then
      # shellcheck disable=SC2016
      CURRENT_SSH="$(aws ec2 describe-security-groups \
        --region "${AWS_REGION}" \
        --group-ids "${SG_APP_ID}" \
        --query 'SecurityGroups[0].IpPermissions[?FromPort==`22` && ToPort==`22`].IpRanges[].CidrIp' \
        --output text)"
      printf 'sg-app (%s) TCP/22 allowlist: %s\n' "${SG_APP_ID}" "${CURRENT_SSH:-<none>}"
    fi
    ;;
esac
