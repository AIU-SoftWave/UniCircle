#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — Project Resource / Orphan Audit (R8 cleanup evidence)
# Issues: #58 (T5 leftovers), #60 (T7 CLI evidence), #62 (teardown, zero orphans)
#
# Lists every Project=${PROJECT_TAG} resource in the region that can cost money
# or block teardown: EC2 instances (not terminated), EBS volumes, EBS snapshots
# (owner self), Elastic IPs, network interfaces, the custom VPC, project S3
# buckets, and the S3 Gateway VPC endpoint.
#
# Modes:
#   (default)        Strict post-teardown audit: any listed resource is an orphan.
#   --allow-running  Pre/post-drill audit while the stack is up: instances, the
#                    data volume, the bucket and the VPC are expected, so only
#                    T5 drill leftovers and Elastic IPs count as orphans.
#
# Exit status: 0 when no orphans remain, 1 when orphans are present.
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${INFRA_DIR}/config.env"
STATE_FILE="${INFRA_DIR}/state.env"

ALLOW_RUNNING="false"
MODE="strict"

usage() {
  cat <<'EOF'
Usage:
  infra/ops/verify_no_orphans.sh [--allow-running]

Options:
  --allow-running  Expect a live stack: EC2 instances, the EBS data volume, the
                   S3 bucket and the VPC are allowed. Only T5 drill leftovers
                   (unicircle-t5-restore volumes / unicircle-t5-snapshot
                   snapshots) and Elastic IPs count as orphans.
  -h, --help       Show this help text (works without AWS credentials).

Default (no option) is the strict post-teardown audit: every listed
Project=CSE363 resource counts as an orphan.

Exit status:
  0  no orphans remain
  1  one or more orphans remain
EOF
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

count_ids() {
  local ids="$1"
  if [[ -z "${ids}" || "${ids}" == "None" ]]; then
    printf '0'
    return 0
  fi
  wc -w <<< "${ids}" | tr -d '[:space:]'
}

format_ids() {
  local ids="$1"
  if [[ -z "${ids}" || "${ids}" == "None" ]]; then
    printf '<none>'
    return 0
  fi
  tr '\t\n' '  ' <<< "${ids}" | sed -E 's/ +/ /g; s/^ //; s/ $//'
}

redact_stream() {
  sed -E \
    -e 's/[0-9]{12}/<AWS_ACCOUNT_ID>/g' \
    -e 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<REDACTED_IP>/g'
}

render_row() {
  printf '| %-26s | %5s | %s |\n' "$1" "$2" "$3"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --allow-running)
      ALLOW_RUNNING="true"
      MODE="allow-running"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'ERROR: Unknown argument: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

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

if ! command -v aws >/dev/null 2>&1; then
  die "AWS CLI v2 is not installed or not in PATH."
fi
AWS_CLI_VERSION="$(aws --version 2>&1)"
if ! grep -q '^aws-cli/2\.' <<< "${AWS_CLI_VERSION}"; then
  die "AWS CLI v2 is required (found: ${AWS_CLI_VERSION})."
fi
if [[ "${AWS_REGION}" != "us-east-1" && "${AWS_REGION}" != "us-west-2" ]]; then
  die "AWS_REGION must be us-east-1 or us-west-2 (got: ${AWS_REGION})."
fi
if ! aws sts get-caller-identity --region "${AWS_REGION}" --query Account --output text >/dev/null 2>&1; then
  die "AWS STS credentials are invalid or expired. Refresh the Learner Lab session and retry."
fi

# --- Project-tagged resources -------------------------------------------------
PROJECT_INSTANCES="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)"

PROJECT_VOLUMES="$(aws ec2 describe-volumes \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
  --query 'Volumes[].VolumeId' --output text)"

PROJECT_SNAPSHOTS="$(aws ec2 describe-snapshots \
  --region "${AWS_REGION}" \
  --owner-ids self \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
  --query 'Snapshots[].SnapshotId' --output text)"

PROJECT_EIPS="$(aws ec2 describe-addresses \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
  --query 'Addresses[].AllocationId' --output text)"

PROJECT_ENIS="$(aws ec2 describe-network-interfaces \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
  --query 'NetworkInterfaces[].NetworkInterfaceId' --output text)"

PROJECT_VPCS="$(aws ec2 describe-vpcs \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
  --query 'Vpcs[].VpcId' --output text)"

# shellcheck disable=SC2016
PROJECT_VPCE="$(aws ec2 describe-vpc-endpoints \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
  --query 'VpcEndpoints[?State!=`deleted`].VpcEndpointId' --output text)"

PROJECT_BUCKETS=""
ALL_BUCKETS="$(aws s3api list-buckets --region "${AWS_REGION}" --query 'Buckets[].Name' --output text | tr '\t' '\n')"
while IFS= read -r bucket; do
  if [[ -z "${bucket}" ]]; then
    continue
  fi
  if [[ "${bucket}" == unicircle-cse363-* ]]; then
    PROJECT_BUCKETS+="${bucket}"$'\n'
  fi
done <<< "${ALL_BUCKETS}"
if [[ -n "${S3_BUCKET_NAME:-}" ]]; then
  if aws s3api head-bucket --bucket "${S3_BUCKET_NAME}" --region "${AWS_REGION}" >/dev/null 2>&1; then
    if ! grep -qxF "${S3_BUCKET_NAME}" <<< "${PROJECT_BUCKETS}"; then
      PROJECT_BUCKETS+="${S3_BUCKET_NAME}"$'\n'
    fi
  fi
fi

# --- T5 drill leftovers -------------------------------------------------------
T5_VOLUMES="$(aws ec2 describe-volumes \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=unicircle-t5-restore" \
  --query 'Volumes[].VolumeId' --output text)"

T5_SNAPSHOTS="$(aws ec2 describe-snapshots \
  --region "${AWS_REGION}" \
  --owner-ids self \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=unicircle-t5-snapshot" \
  --query 'Snapshots[].SnapshotId' --output text)"

# --- Region totals (used only for the non-CSE363 ignored count) --------------
TOTAL_INSTANCES="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)"
TOTAL_VOLUMES="$(aws ec2 describe-volumes --region "${AWS_REGION}" --query 'Volumes[].VolumeId' --output text)"
TOTAL_SNAPSHOTS="$(aws ec2 describe-snapshots --region "${AWS_REGION}" --owner-ids self --query 'Snapshots[].SnapshotId' --output text)"
TOTAL_EIPS="$(aws ec2 describe-addresses --region "${AWS_REGION}" --query 'Addresses[].AllocationId' --output text)"
TOTAL_ENIS="$(aws ec2 describe-network-interfaces --region "${AWS_REGION}" --query 'NetworkInterfaces[].NetworkInterfaceId' --output text)"
TOTAL_VPCS="$(aws ec2 describe-vpcs --region "${AWS_REGION}" --query 'Vpcs[].VpcId' --output text)"
# shellcheck disable=SC2016
TOTAL_VPCE="$(aws ec2 describe-vpc-endpoints --region "${AWS_REGION}" --query 'VpcEndpoints[?State!=`deleted`].VpcEndpointId' --output text)"

PROJECT_INSTANCE_COUNT="$(count_ids "${PROJECT_INSTANCES}")"
PROJECT_VOLUME_COUNT="$(count_ids "${PROJECT_VOLUMES}")"
PROJECT_SNAPSHOT_COUNT="$(count_ids "${PROJECT_SNAPSHOTS}")"
PROJECT_EIP_COUNT="$(count_ids "${PROJECT_EIPS}")"
PROJECT_ENI_COUNT="$(count_ids "${PROJECT_ENIS}")"
PROJECT_VPC_COUNT="$(count_ids "${PROJECT_VPCS}")"
PROJECT_VPCE_COUNT="$(count_ids "${PROJECT_VPCE}")"
PROJECT_BUCKET_COUNT="$(count_ids "${PROJECT_BUCKETS}")"
T5_VOLUME_COUNT="$(count_ids "${T5_VOLUMES}")"
T5_SNAPSHOT_COUNT="$(count_ids "${T5_SNAPSHOTS}")"

ignored_count=0
add_ignored() {
  local total
  local project
  total="$1"
  project="$2"
  if [[ "${total}" -gt "${project}" ]]; then
    ignored_count=$((ignored_count + total - project))
  fi
}
add_ignored "$(count_ids "${TOTAL_INSTANCES}")" "${PROJECT_INSTANCE_COUNT}"
add_ignored "$(count_ids "${TOTAL_VOLUMES}")" "${PROJECT_VOLUME_COUNT}"
add_ignored "$(count_ids "${TOTAL_SNAPSHOTS}")" "${PROJECT_SNAPSHOT_COUNT}"
add_ignored "$(count_ids "${TOTAL_EIPS}")" "${PROJECT_EIP_COUNT}"
add_ignored "$(count_ids "${TOTAL_ENIS}")" "${PROJECT_ENI_COUNT}"
add_ignored "$(count_ids "${TOTAL_VPCS}")" "${PROJECT_VPC_COUNT}"
add_ignored "$(count_ids "${TOTAL_VPCE}")" "${PROJECT_VPCE_COUNT}"
add_ignored "$(count_ids "${ALL_BUCKETS}")" "${PROJECT_BUCKET_COUNT}"

if [[ "${ALLOW_RUNNING}" == "true" ]]; then
  ORPHAN_COUNT=$((T5_VOLUME_COUNT + T5_SNAPSHOT_COUNT + PROJECT_EIP_COUNT))
else
  ORPHAN_COUNT=$((PROJECT_INSTANCE_COUNT + PROJECT_VOLUME_COUNT + PROJECT_SNAPSHOT_COUNT \
    + PROJECT_EIP_COUNT + PROJECT_ENI_COUNT + PROJECT_VPC_COUNT + PROJECT_VPCE_COUNT \
    + PROJECT_BUCKET_COUNT))
fi

REPORT="$(
  printf 'Orphan audit — Project=%s, region=%s, mode=%s\n\n' "${PROJECT_TAG}" "${AWS_REGION}" "${MODE}"
  render_row "Resource" "Count" "IDs (redacted)"
  render_row "EC2 instances" "${PROJECT_INSTANCE_COUNT}" "$(format_ids "${PROJECT_INSTANCES}")"
  render_row "EBS volumes" "${PROJECT_VOLUME_COUNT}" "$(format_ids "${PROJECT_VOLUMES}")"
  render_row "EBS snapshots (self)" "${PROJECT_SNAPSHOT_COUNT}" "$(format_ids "${PROJECT_SNAPSHOTS}")"
  render_row "Elastic IPs" "${PROJECT_EIP_COUNT}" "$(format_ids "${PROJECT_EIPS}")"
  render_row "Network interfaces" "${PROJECT_ENI_COUNT}" "$(format_ids "${PROJECT_ENIS}")"
  render_row "VPC" "${PROJECT_VPC_COUNT}" "$(format_ids "${PROJECT_VPCS}")"
  render_row "S3 buckets" "${PROJECT_BUCKET_COUNT}" "$(format_ids "${PROJECT_BUCKETS}")"
  render_row "VPC endpoints" "${PROJECT_VPCE_COUNT}" "$(format_ids "${PROJECT_VPCE}")"
  render_row "T5 restore volumes" "${T5_VOLUME_COUNT}" "$(format_ids "${T5_VOLUMES}")"
  render_row "T5 snapshots" "${T5_SNAPSHOT_COUNT}" "$(format_ids "${T5_SNAPSHOTS}")"
)"

printf '%s\n' "${REPORT}" | redact_stream
printf '\nIgnored %s non-%s resource(s) in %s (count only; no names or IDs printed).\n' \
  "${ignored_count}" "${PROJECT_TAG}" "${AWS_REGION}"

if [[ "${ALLOW_RUNNING}" == "true" ]]; then
  printf 'Allow-running mode: live instances, data volume, bucket and VPC are expected; only T5 leftovers and Elastic IPs count as orphans.\n'
fi

if [[ "${ORPHAN_COUNT}" -gt 0 ]]; then
  printf 'RESULT: FAIL — %s orphaned %s resource(s) remain.\n' "${ORPHAN_COUNT}" "${PROJECT_TAG}"
  exit 1
fi

printf 'RESULT: PASS — no orphaned %s resources remain in %s.\n' "${PROJECT_TAG}" "${AWS_REGION}"
exit 0
