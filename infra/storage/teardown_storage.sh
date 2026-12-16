#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — Persistent Storage Teardown (R8 / R4-EBS + R5-S3)
# Role 3: Identity & Storage (@Slim-Hady)
#
# Deletes:
#   1. ALL object versions and delete markers in the project S3 bucket, then
#      deletes the bucket (versioned buckets cannot be deleted while versions exist).
#   2. The dedicated EBS data volume (detaching it first if still attached).
#
# Called by infra/teardown.sh after EC2 instances are terminated. It can also
# be run alone with explicit S3_BUCKET_NAME and EBS_DATA_VOLUME_ID overrides.
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${INFRA_DIR}/config.env"
STATE_FILE="${INFRA_DIR}/state.env"

log() {
  printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

DELETE_FILE=""
cleanup_temp() {
  if [[ -n "${DELETE_FILE}" && -f "${DELETE_FILE}" ]]; then
    rm -f "${DELETE_FILE}"
  fi
}
trap cleanup_temp EXIT

# Keep explicit environment overrides (used for isolated tests) across sourcing.
EXPLICIT_BUCKET="${S3_BUCKET_NAME-}"
EXPLICIT_VOLUME="${EBS_DATA_VOLUME_ID-}"

if [[ -f "${CONFIG_FILE}" ]]; then
  # shellcheck source=/dev/null
  source "${CONFIG_FILE}"
fi
if [[ -f "${STATE_FILE}" ]]; then
  # shellcheck source=/dev/null
  source "${STATE_FILE}"
fi

AWS_REGION="${AWS_REGION:-us-east-1}"
PROJECT_TAG="${PROJECT_TAG:-CSE363}"
S3_BUCKET_NAME="${EXPLICIT_BUCKET:-${S3_BUCKET_NAME:-}}"
EBS_DATA_VOLUME_ID="${EXPLICIT_VOLUME:-${EBS_DATA_VOLUME_ID:-}}"

if ! command -v aws >/dev/null 2>&1; then
  die "AWS CLI v2 is not installed or not in PATH."
fi
if ! aws --version 2>&1 | grep -q '^aws-cli/2\.'; then
  die "AWS CLI v2 is required (found: $(aws --version 2>&1))."
fi
if [[ "${AWS_REGION}" != "us-east-1" && "${AWS_REGION}" != "us-west-2" ]]; then
  die "AWS_REGION must be us-east-1 or us-west-2 (got: ${AWS_REGION})."
fi

ACCOUNT_ID="$(aws sts get-caller-identity --region "${AWS_REGION}" --query Account --output text)" \
  || die "AWS STS credentials are invalid or expired."

if [[ -z "${S3_BUCKET_NAME}" ]]; then
  S3_BUCKET_NAME="unicircle-cse363-${ACCOUNT_ID}-${AWS_REGION}"
fi

# --- 1. Delete Versioned S3 Bucket (versions + delete markers, then bucket) ---
if aws s3api head-bucket --bucket "${S3_BUCKET_NAME}" --region "${AWS_REGION}" >/dev/null 2>&1; then
  log "Deleting all object versions in s3://${S3_BUCKET_NAME}..."
  while true; do
    DELETE_FILE="$(mktemp)"
    aws s3api list-object-versions \
      --bucket "${S3_BUCKET_NAME}" \
      --region "${AWS_REGION}" \
      --query '{Objects: Versions[].{Key:Key,VersionId:VersionId}}' \
      --output json > "${DELETE_FILE}"
    if grep -q '"Key"' "${DELETE_FILE}"; then
      aws s3api delete-objects \
        --bucket "${S3_BUCKET_NAME}" \
        --region "${AWS_REGION}" \
        --delete "file://${DELETE_FILE}" >/dev/null
      rm -f "${DELETE_FILE}"
    else
      rm -f "${DELETE_FILE}"
      break
    fi
  done

  log "Deleting all delete markers in s3://${S3_BUCKET_NAME}..."
  while true; do
    DELETE_FILE="$(mktemp)"
    aws s3api list-object-versions \
      --bucket "${S3_BUCKET_NAME}" \
      --region "${AWS_REGION}" \
      --query '{Objects: DeleteMarkers[].{Key:Key,VersionId:VersionId}}' \
      --output json > "${DELETE_FILE}"
    if grep -q '"Key"' "${DELETE_FILE}"; then
      aws s3api delete-objects \
        --bucket "${S3_BUCKET_NAME}" \
        --region "${AWS_REGION}" \
        --delete "file://${DELETE_FILE}" >/dev/null
      rm -f "${DELETE_FILE}"
    else
      rm -f "${DELETE_FILE}"
      break
    fi
  done

  log "Deleting empty S3 bucket ${S3_BUCKET_NAME}..."
  aws s3api delete-bucket --bucket "${S3_BUCKET_NAME}" --region "${AWS_REGION}"
  log "Deleted S3 bucket ${S3_BUCKET_NAME}."
else
  log "S3 bucket ${S3_BUCKET_NAME} not found; skipping bucket deletion."
fi

# --- 2. Delete Dedicated EBS Data Volume ---
if [[ -z "${EBS_DATA_VOLUME_ID}" ]]; then
  EBS_DATA_VOLUME_ID="$(aws ec2 describe-volumes \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=unicircle-db-data" \
    --query 'Volumes[].VolumeId' --output text 2>/dev/null || true)"
fi

if [[ -z "${EBS_DATA_VOLUME_ID}" || "${EBS_DATA_VOLUME_ID}" == "None" ]]; then
  log "No dedicated EBS data volume found; skipping volume deletion."
else
  read -r -a VOLUME_ARR <<< "${EBS_DATA_VOLUME_ID}"
  for volume_id in "${VOLUME_ARR[@]}"; do
    VOLUME_STATE="$(aws ec2 describe-volumes \
      --region "${AWS_REGION}" \
      --volume-ids "${volume_id}" \
      --query 'Volumes[0].State' --output text 2>/dev/null || true)"
    if [[ -z "${VOLUME_STATE}" || "${VOLUME_STATE}" == "None" ]]; then
      log "EBS volume ${volume_id} not found; skipping."
      continue
    fi

    ATTACHED_TO="$(aws ec2 describe-volumes \
      --region "${AWS_REGION}" \
      --volume-ids "${volume_id}" \
      --query 'Volumes[0].Attachments[0].InstanceId' --output text)"
    if [[ -n "${ATTACHED_TO}" && "${ATTACHED_TO}" != "None" ]]; then
      log "Detaching EBS volume ${volume_id} from ${ATTACHED_TO}..."
      aws ec2 detach-volume --region "${AWS_REGION}" --volume-id "${volume_id}" >/dev/null
    fi
    if [[ "${VOLUME_STATE}" == "available" || "${VOLUME_STATE}" == "in-use" || "${VOLUME_STATE}" == "creating" ]]; then
      log "Waiting for EBS volume ${volume_id} to become available..."
      aws ec2 wait volume-available --region "${AWS_REGION}" --volume-ids "${volume_id}"
    fi

    log "Deleting EBS volume ${volume_id}..."
    aws ec2 delete-volume --region "${AWS_REGION}" --volume-id "${volume_id}"
    log "Deleted EBS volume ${volume_id}."
  done
fi

log "Storage teardown complete."
