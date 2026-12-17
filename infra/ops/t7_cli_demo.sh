#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — T7 AWS CLI v2 Automation Demo (R7)
# Issue: #60
#
# Performs at least three meaningful, mostly read-only operations across at
# least two AWS services, then prints redacted evidence suitable for the T7
# record:
#   EC2 : describe-instances (state, type, AZ of Project=CSE363)
#   EBS : describe-volumes + create-tags LastVerified=<UTC date> on the data volume
#   S3  : get-bucket-versioning, get-public-access-block,
#         list-object-versions --max-items 5
#   EC2 : describe-instance-status (optional --health)
#
# The only mutation is adding the LastVerified tag to the project data volume.
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${INFRA_DIR}/config.env"
STATE_FILE="${INFRA_DIR}/state.env"

DATA_VOLUME_NAME="unicircle-db-data"
DRY_RUN="false"
CHECK_HEALTH="false"

usage() {
  cat <<'EOF'
Usage:
  infra/ops/t7_cli_demo.sh [--dry-run] [--health]

Options:
  --dry-run  Print the planned AWS CLI calls without contacting AWS.
  --health   Also run `ec2 describe-instance-status` (EC2 + system checks).
  -h, --help Show this help text (works without AWS credentials).

Exit codes:
  0  all operations completed (or --dry-run/--help)
  1  invalid usage, missing AWS CLI v2, bad region, or expired credentials
  2  no Project=CSE363 EC2 instances found
  3  no Project=CSE363 EBS data volume found
  4  the configured S3 bucket does not exist or is not accessible
EOF
}

log() {
  printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"
}

die() {
  local code="$1"
  shift
  printf 'ERROR: %s\n' "$*" >&2
  exit "${code}"
}

redact_stream() {
  sed -E \
    -e 's/[0-9]{12}/<AWS_ACCOUNT_ID>/g' \
    -e 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<REDACTED_IP>/g'
}

print_plan() {
  local region="${AWS_REGION:-us-east-1}"
  cat <<EOF
T7 CLI demo plan (region=${region}, Project=${PROJECT_TAG:-CSE363}) — no AWS calls made.

  [EC2] aws ec2 describe-instances --region "${region}" \\
          --filters Name=tag:Project,Values=${PROJECT_TAG:-CSE363} \\
                    Name=instance-state-name,Values=pending,running,stopping,stopped \\
          --query 'Reservations[].Instances[].{Name:Tags[?Key==\`Name\`]|[0].Value,InstanceId:InstanceId,State:State.Name,Type:InstanceType,AZ:Placement.AvailabilityZone}' \\
          --output table

  [EBS] aws ec2 describe-volumes --region "${region}" \\
          --filters Name=tag:Project,Values=${PROJECT_TAG:-CSE363} \\
          --query 'Volumes[].{VolumeId:VolumeId,Size:Size,Type:VolumeType,State:State,AZ:AvailabilityZone,Instance:Attachments[0].InstanceId}' \\
          --output table

  [EBS] aws ec2 create-tags --region "${region}" \\
          --resources <data-volume-id> \\
          --tags Key=LastVerified,Value=<UTC-date>

  [S3]  aws s3api get-bucket-versioning --region "${region}" --bucket <app-bucket>
  [S3]  aws s3api get-public-access-block --region "${region}" --bucket <app-bucket>
  [S3]  aws s3api list-object-versions --region "${region}" --bucket <app-bucket> --max-items 5

  [EC2] aws ec2 describe-instance-status --region "${region}" --include-all-instances \\
          --instance-ids <project-instance-ids>   # only with --health

Planned coverage: 6 operations across EC2, EBS and S3 (7 with --health).
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      DRY_RUN="true"
      shift
      ;;
    --health)
      CHECK_HEALTH="true"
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

if [[ "${DRY_RUN}" == "true" ]]; then
  print_plan
  exit 0
fi

if [[ ! -f "${CONFIG_FILE}" ]]; then
  die 1 "Missing ${CONFIG_FILE}. Run: cp infra/config.env.example infra/config.env"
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
  die 1 "AWS CLI v2 is not installed or not in PATH."
fi
AWS_CLI_VERSION="$(aws --version 2>&1)"
if ! grep -q '^aws-cli/2\.' <<< "${AWS_CLI_VERSION}"; then
  die 1 "AWS CLI v2 is required (found: ${AWS_CLI_VERSION})."
fi
if [[ "${AWS_REGION}" != "us-east-1" && "${AWS_REGION}" != "us-west-2" ]]; then
  die 1 "AWS_REGION must be us-east-1 or us-west-2 (got: ${AWS_REGION})."
fi

ACCOUNT_ID="$(aws sts get-caller-identity --region "${AWS_REGION}" --query Account --output text 2>/dev/null)" \
  || die 1 "AWS STS credentials are invalid or expired. Refresh the Learner Lab session and retry."

# --- Operation 1: EC2 describe-instances --------------------------------------
INSTANCE_IDS="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)"
if [[ -z "${INSTANCE_IDS}" || "${INSTANCE_IDS}" == "None" ]]; then
  die 2 "No Project=${PROJECT_TAG} EC2 instances found in ${AWS_REGION}. Run infra/ec2/provision_ec2.sh first."
fi

log "Operation 1/6 [EC2 describe-instances] Project=${PROJECT_TAG} instances:"
# shellcheck disable=SC2016
aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].{Name:Tags[?Key==`Name`]|[0].Value,InstanceId:InstanceId,State:State.Name,Type:InstanceType,AZ:Placement.AvailabilityZone}' \
  --output table | redact_stream

# --- Operation 2: EBS describe-volumes ----------------------------------------
log "Operation 2/6 [EBS describe-volumes] Project=${PROJECT_TAG} volumes:"
aws ec2 describe-volumes \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
  --query 'Volumes[].{VolumeId:VolumeId,Size:Size,Type:VolumeType,State:State,AZ:AvailabilityZone,Instance:Attachments[0].InstanceId}' \
  --output table | redact_stream

DATA_VOLUME_ID=""
if [[ -n "${EBS_DATA_VOLUME_ID:-}" && "${EBS_DATA_VOLUME_ID}" != "None" ]]; then
  DATA_VOLUME_ID="${EBS_DATA_VOLUME_ID}"
else
  DATA_VOLUME_ID="$(aws ec2 describe-volumes \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=${DATA_VOLUME_NAME}" \
    --query 'Volumes[0].VolumeId' --output text)"
fi
if [[ -z "${DATA_VOLUME_ID}" || "${DATA_VOLUME_ID}" == "None" ]]; then
  die 3 "No Project=${PROJECT_TAG} EBS data volume (Name=${DATA_VOLUME_NAME}) found in ${AWS_REGION}. Run infra/storage/provision_storage.sh first."
fi
# shellcheck disable=SC2016
VOLUME_PROJECT_TAG="$(aws ec2 describe-volumes \
  --region "${AWS_REGION}" \
  --volume-ids "${DATA_VOLUME_ID}" \
  --query 'Volumes[0].Tags[?Key==`Project`]|[0].Value' --output text)"
if [[ "${VOLUME_PROJECT_TAG}" != "${PROJECT_TAG}" ]]; then
  die 3 "Refusing to tag volume ${DATA_VOLUME_ID}: Project tag is '${VOLUME_PROJECT_TAG}', expected '${PROJECT_TAG}'."
fi

# --- Operation 3: EBS create-tags (only mutation) -----------------------------
LAST_VERIFIED="$(date -u +%Y-%m-%d)"
log "Operation 3/6 [EBS create-tags] LastVerified=${LAST_VERIFIED} on ${DATA_VOLUME_ID}..."
aws ec2 create-tags \
  --region "${AWS_REGION}" \
  --resources "${DATA_VOLUME_ID}" \
  --tags "Key=LastVerified,Value=${LAST_VERIFIED}"
log "Tagged ${DATA_VOLUME_ID} with LastVerified=${LAST_VERIFIED}."

# --- S3 bucket resolution -----------------------------------------------------
S3_BUCKET="${S3_BUCKET_NAME:-}"
if [[ -z "${S3_BUCKET}" ]]; then
  S3_BUCKET="unicircle-cse363-${ACCOUNT_ID}-${AWS_REGION}"
fi
if ! aws s3api head-bucket --bucket "${S3_BUCKET}" --region "${AWS_REGION}" >/dev/null 2>&1; then
  die 4 "S3 bucket ${S3_BUCKET} not found or not accessible in ${AWS_REGION}. Run infra/storage/provision_storage.sh first."
fi
log "Using S3 bucket $(printf '%s' "${S3_BUCKET}" | redact_stream)."

# --- Operation 4: S3 get-bucket-versioning ------------------------------------
log "Operation 4/6 [S3 get-bucket-versioning]:"
aws s3api get-bucket-versioning \
  --bucket "${S3_BUCKET}" \
  --region "${AWS_REGION}" \
  --query '{Status:Status,MFADelete:MFADelete}' \
  --output json | redact_stream

# --- Operation 5: S3 get-public-access-block ----------------------------------
log "Operation 5/6 [S3 get-public-access-block]:"
aws s3api get-public-access-block \
  --bucket "${S3_BUCKET}" \
  --region "${AWS_REGION}" \
  --query 'PublicAccessBlockConfiguration' \
  --output json | redact_stream

# --- Operation 6: S3 list-object-versions (max 5) -----------------------------
log "Operation 6/6 [S3 list-object-versions --max-items 5]:"
aws s3api list-object-versions \
  --bucket "${S3_BUCKET}" \
  --region "${AWS_REGION}" \
  --max-items 5 \
  --query '{Versions: Versions[].{Key:Key,VersionId:VersionId,IsLatest:IsLatest,Size:Size},DeleteMarkers: DeleteMarkers[].{Key:Key,VersionId:VersionId}}' \
  --output json | redact_stream

OPERATION_COUNT=6
SERVICE_LIST="EC2, EBS, S3"

# --- Optional: EC2 describe-instance-status -----------------------------------
if [[ "${CHECK_HEALTH}" == "true" ]]; then
  log "Operation 7/7 [EC2 describe-instance-status --include-all-instances]:"
  read -r -a INSTANCE_IDS_ARR <<< "${INSTANCE_IDS}"
  aws ec2 describe-instance-status \
    --region "${AWS_REGION}" \
    --include-all-instances \
    --instance-ids "${INSTANCE_IDS_ARR[@]}" \
    --query 'InstanceStatuses[].{InstanceId:InstanceId,State:InstanceState.Name,InstanceStatus:InstanceStatus.Status,SystemStatus:SystemStatus.Status,AZ:AvailabilityZone}' \
    --output table | redact_stream
  OPERATION_COUNT=7
fi

log "[measured] Executed ${OPERATION_COUNT} AWS CLI operations across ${SERVICE_LIST} (Project=${PROJECT_TAG}, region=${AWS_REGION})."
log "T7 demo complete. Copy the redacted output above into the T7 verification record."
