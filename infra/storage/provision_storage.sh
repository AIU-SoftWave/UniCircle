#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — Persistent Storage Provisioning (R4 EBS + R5 S3)
# Role 3: Identity & Storage (@Slim-Hady)
# Aligned with docs/04-adr/ADR-002-storage-ebs-vs-s3.md & docs/03-architecture/IAM_MATRIX.md
#
# Creates and attaches the dedicated 10 GiB encrypted gp3 EBS data volume in the
# same Availability Zone as the DB-bearing EC2 host (unicircle-db-ec2 in 2-ec2
# mode, unicircle-app-ec2 in single-ec2 mode), then creates/configures the
# private, versioned, SSE-S3-encrypted S3 bucket with Block Public Access ON
# and an origin-restricted CORS rule for https://${APP_DOMAIN} (SRS §4.2, #90).
# Idempotent: safe to re-run; reuses tagged resources and re-applies S3 settings.
#
# Usage:
#   ./infra/storage/provision_storage.sh               # Full EBS + S3 provisioning
#   ./infra/storage/provision_storage.sh --cors-only   # Refresh S3 CORS rule only
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${INFRA_DIR}/config.env"
STATE_FILE="${INFRA_DIR}/state.env"
CORS_ONLY="false"

usage() {
  cat <<'EOF'
Usage:
  infra/storage/provision_storage.sh [--cors-only]

Options:
  --cors-only   Skip EC2/EBS checks and only apply/refresh the S3 bucket CORS
                rule for https://${APP_DOMAIN} (useful after a 4-hour Learner
                Lab restart if the application domain changed).
  -h, --help    Show this help text.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --cors-only)
      CORS_ONLY="true"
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

validate_app_domain() {
  local domain="$1"
  local lower_domain
  lower_domain="$(printf '%s' "${domain}" | tr '[:upper:]' '[:lower:]')"

  if [[ -z "${domain}" || "${domain}" == *"<APP_DOMAIN>"* ]]; then
    die "Set APP_DOMAIN to your public HTTPS DNS hostname in ${CONFIG_FILE} (or via APP_DOMAIN env var)."
  fi
  if [[ "${#domain}" -gt 253 ]]; then
    die "APP_DOMAIN exceeds 253 characters (got: ${#domain})."
  fi
  if [[ "${domain}" == *"*"* ]]; then
    die "APP_DOMAIN must not contain wildcards '*' (got: ${domain})."
  fi
  if [[ "${lower_domain}" == http://* || "${lower_domain}" == https://* ]]; then
    die "APP_DOMAIN must be a bare DNS hostname without http:// or https:// scheme (got: ${domain})."
  fi
  if [[ "${domain}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    die "APP_DOMAIN must be a DNS hostname, not a bare IPv4 address (got: ${domain})."
  fi
  if [[ ! "${domain}" =~ ^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$ ]]; then
    die "APP_DOMAIN must be a valid DNS hostname such as unicircle.example.test (got: ${domain})."
  fi
}

apply_bucket_cors() {
  local bucket="$1"
  local region="$2"
  local domain="$3"
  local origin="https://${domain}"
  local cors_json

  cors_json="$(cat <<EOF
{
  "CORSRules": [
    {
      "ID": "unicircle-browser-presigned-uploads",
      "AllowedOrigins": ["${origin}"],
      "AllowedMethods": ["GET", "POST"],
      "AllowedHeaders": [
        "Content-Type",
        "Content-Length",
        "Content-MD5",
        "x-amz-date",
        "x-amz-security-token",
        "x-amz-content-sha256"
      ],
      "ExposeHeaders": ["ETag", "x-amz-version-id"],
      "MaxAgeSeconds": 3600
    }
  ]
}
EOF
)"
  log "Configuring S3 bucket CORS for origin ${origin} (GET, POST; no wildcard)..."
  aws s3api put-bucket-cors \
    --bucket "${bucket}" \
    --region "${region}" \
    --cors-configuration "${cors_json}"
}

# Preserve explicit environment overrides before sourcing config/state files.
ENV_APP_DOMAIN="${APP_DOMAIN:-}"
ENV_S3_BUCKET_NAME="${S3_BUCKET_NAME:-}"

# --- 1. Load Config & State ---
if [[ ! -f "${CONFIG_FILE}" ]]; then
  die "Missing ${CONFIG_FILE}. Run: cp infra/config.env.example infra/config.env and fill in your values."
fi
if [[ "${CORS_ONLY}" != "true" && ! -f "${STATE_FILE}" ]]; then
  die "Missing ${STATE_FILE}. Run infra/vpc/provision_vpc.sh and infra/ec2/provision_ec2.sh first."
fi

# shellcheck source=/dev/null
source "${CONFIG_FILE}"
if [[ -f "${STATE_FILE}" ]]; then
  # shellcheck source=/dev/null
  source "${STATE_FILE}"
fi

AWS_REGION="${AWS_REGION:-us-east-1}"
PROJECT_TAG="${PROJECT_TAG:-CSE363}"
MANAGED_BY_TAG="${MANAGED_BY_TAG:-cli}"
DEPLOY_MODE="${DEPLOY_MODE:-2-ec2}"
EBS_DATA_SIZE_GB="${EBS_DATA_SIZE_GB:-10}"
EBS_DATA_TYPE="${EBS_DATA_TYPE:-gp3}"
EBS_DATA_DEVICE="${EBS_DATA_DEVICE:-/dev/sdf}"
S3_BUCKET_NAME="${ENV_S3_BUCKET_NAME:-${S3_BUCKET_NAME:-}}"
APP_DOMAIN="${ENV_APP_DOMAIN:-${APP_DOMAIN:-}}"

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
validate_app_domain "${APP_DOMAIN}"

if [[ "${CORS_ONLY}" != "true" ]]; then
  case "${EBS_DATA_SIZE_GB}" in
    ''|*[!0-9]*) die "EBS_DATA_SIZE_GB must be a whole number (got: ${EBS_DATA_SIZE_GB})." ;;
  esac
  if [[ "${EBS_DATA_SIZE_GB}" -lt 1 || "${EBS_DATA_SIZE_GB}" -gt 100 ]]; then
    die "EBS_DATA_SIZE_GB out of safe Learner Lab range 1-100 (got: ${EBS_DATA_SIZE_GB})."
  fi
  if [[ "${EBS_DATA_TYPE}" != "gp3" ]]; then
    die "EBS_DATA_TYPE must be gp3 (got: ${EBS_DATA_TYPE})."
  fi
fi

log "Validating active AWS Academy Learner Lab credentials in ${AWS_REGION}..."
ACCOUNT_ID="$(aws sts get-caller-identity --region "${AWS_REGION}" --query Account --output text)" \
  || die "AWS STS credentials are invalid or expired."

if [[ "${CORS_ONLY}" == "true" ]]; then
  if [[ -z "${S3_BUCKET_NAME}" ]]; then
    S3_BUCKET_NAME="unicircle-cse363-${ACCOUNT_ID}-${AWS_REGION}"
  fi
  if ! aws s3api head-bucket --bucket "${S3_BUCKET_NAME}" --region "${AWS_REGION}" >/dev/null 2>&1; then
    die "S3 bucket ${S3_BUCKET_NAME} not found or not accessible in ${AWS_REGION}. Run without --cors-only first."
  fi
  apply_bucket_cors "${S3_BUCKET_NAME}" "${AWS_REGION}" "${APP_DOMAIN}"
  save_state_var "S3_BUCKET_NAME" "${S3_BUCKET_NAME}"
  save_state_var "S3_BUCKET_REGION" "${AWS_REGION}"
  save_state_var "S3_CORS_ALLOWED_ORIGIN" "https://${APP_DOMAIN}"
  log "S3 CORS refresh complete:"
  cat <<EOF
  S3_BUCKET_NAME         = ${S3_BUCKET_NAME}
  S3_BUCKET_REGION       = ${AWS_REGION}
  S3_CORS_ALLOWED_ORIGIN = https://${APP_DOMAIN}
EOF
  exit 0
fi

# --- 2. Resolve Target DB-Bearing Host & Its Availability Zone ---
if [[ "${DEPLOY_MODE}" == "2-ec2" ]]; then
  TARGET_INSTANCE_ID="${DB_INSTANCE_ID:-}"
  TARGET_INSTANCE_NAME="unicircle-db-ec2"
else
  TARGET_INSTANCE_ID="${APP_INSTANCE_ID:-}"
  TARGET_INSTANCE_NAME="unicircle-app-ec2"
fi
if [[ -z "${TARGET_INSTANCE_ID}" || "${TARGET_INSTANCE_ID}" == "None" ]]; then
  die "Target instance ID missing in ${STATE_FILE}. Re-run infra/ec2/provision_ec2.sh."
fi

TARGET_STATE="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --instance-ids "${TARGET_INSTANCE_ID}" \
  --query 'Reservations[0].Instances[0].State.Name' --output text)"
if [[ "${TARGET_STATE}" != "running" ]]; then
  die "Target instance ${TARGET_INSTANCE_NAME} (${TARGET_INSTANCE_ID}) is '${TARGET_STATE}', not running. Start it first: ./infra/ec2/manage_instances.sh start"
fi

TARGET_AZ="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --instance-ids "${TARGET_INSTANCE_ID}" \
  --query 'Reservations[0].Instances[0].Placement.AvailabilityZone' --output text)"
if [[ -z "${TARGET_AZ}" || "${TARGET_AZ}" == "None" ]]; then
  die "Could not resolve Availability Zone for ${TARGET_INSTANCE_ID}."
fi
log "Target DB-bearing host: ${TARGET_INSTANCE_NAME} (${TARGET_INSTANCE_ID}) in ${TARGET_AZ}"

# --- 3. Create or Reuse the Dedicated 10 GiB gp3 EBS Data Volume ---
EBS_DATA_VOLUME_ID="$(aws ec2 describe-volumes \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
            "Name=tag:Name,Values=unicircle-db-data" \
  --query 'Volumes[0].VolumeId' --output text)"
if [[ "${EBS_DATA_VOLUME_ID}" == "None" ]]; then
  EBS_DATA_VOLUME_ID=""
fi

if [[ -n "${EBS_DATA_VOLUME_ID}" ]]; then
  read -r EXISTING_AZ EXISTING_TYPE EXISTING_ENCRYPTED EXISTING_SIZE <<< "$(aws ec2 describe-volumes \
    --region "${AWS_REGION}" \
    --volume-ids "${EBS_DATA_VOLUME_ID}" \
    --query 'Volumes[0].[AvailabilityZone,VolumeType,Encrypted,Size]' --output text)"
  if [[ "${EXISTING_AZ}" != "${TARGET_AZ}" ]]; then
    die "Existing volume ${EBS_DATA_VOLUME_ID} is in ${EXISTING_AZ}, but ${TARGET_INSTANCE_NAME} is in ${TARGET_AZ}. An EBS volume can only attach to an instance in the same AZ. Delete the old volume first."
  fi
  if [[ "${EXISTING_ENCRYPTED}" != "True" ]]; then
    die "Existing volume ${EBS_DATA_VOLUME_ID} is not encrypted (Encrypted=${EXISTING_ENCRYPTED}). Refusing to reuse it; delete it or create a replacement encrypted volume."
  fi
  if [[ "${EXISTING_TYPE}" != "${EBS_DATA_TYPE}" ]]; then
    die "Existing volume ${EBS_DATA_VOLUME_ID} is type '${EXISTING_TYPE}', expected '${EBS_DATA_TYPE}'. Refusing to reuse it."
  fi
  if [[ "${EXISTING_SIZE}" != "${EBS_DATA_SIZE_GB}" ]]; then
    log "WARNING: existing volume ${EBS_DATA_VOLUME_ID} is ${EXISTING_SIZE} GiB, not ${EBS_DATA_SIZE_GB} GiB; reusing as-is."
  fi
  log "Reusing existing EBS data volume: ${EBS_DATA_VOLUME_ID} (${EXISTING_AZ}, ${EXISTING_TYPE}, encrypted, ${EXISTING_SIZE} GiB)"
else
  log "Creating ${EBS_DATA_SIZE_GB} GiB ${EBS_DATA_TYPE} encrypted EBS data volume in ${TARGET_AZ}..."
  EBS_DATA_VOLUME_ID="$(aws ec2 create-volume \
    --region "${AWS_REGION}" \
    --size "${EBS_DATA_SIZE_GB}" \
    --volume-type "${EBS_DATA_TYPE}" \
    --encrypted \
    --availability-zone "${TARGET_AZ}" \
    --tag-specifications "ResourceType=volume,Tags=[{Key=Name,Value=unicircle-db-data},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=storage}]" \
    --query 'VolumeId' --output text)"
  log "Created EBS data volume: ${EBS_DATA_VOLUME_ID}"
fi
save_state_var "EBS_DATA_VOLUME_ID" "${EBS_DATA_VOLUME_ID}"
save_state_var "EBS_DATA_AZ" "${TARGET_AZ}"
save_state_var "EBS_DATA_HOST_ID" "${TARGET_INSTANCE_ID}"
save_state_var "EBS_DATA_HOST_NAME" "${TARGET_INSTANCE_NAME}"

VOLUME_STATE="$(aws ec2 describe-volumes \
  --region "${AWS_REGION}" \
  --volume-ids "${EBS_DATA_VOLUME_ID}" \
  --query 'Volumes[0].State' --output text)"
ATTACHED_TO="$(aws ec2 describe-volumes \
  --region "${AWS_REGION}" \
  --volume-ids "${EBS_DATA_VOLUME_ID}" \
  --query 'Volumes[0].Attachments[0].InstanceId' --output text)"

if [[ "${ATTACHED_TO}" == "${TARGET_INSTANCE_ID}" ]]; then
  log "Volume ${EBS_DATA_VOLUME_ID} is already attached to ${TARGET_INSTANCE_ID}."
else
  if [[ -n "${ATTACHED_TO}" && "${ATTACHED_TO}" != "None" ]]; then
    die "Volume ${EBS_DATA_VOLUME_ID} is attached to a different instance (${ATTACHED_TO}). Detach it first."
  fi
  if [[ "${VOLUME_STATE}" == "creating" || "${VOLUME_STATE}" == "available" ]]; then
    log "Waiting for volume ${EBS_DATA_VOLUME_ID} to become available..."
    aws ec2 wait volume-available --region "${AWS_REGION}" --volume-ids "${EBS_DATA_VOLUME_ID}"
  elif [[ "${VOLUME_STATE}" != "available" ]]; then
    die "Volume ${EBS_DATA_VOLUME_ID} is in state '${VOLUME_STATE}' and cannot be attached."
  fi
  log "Attaching ${EBS_DATA_VOLUME_ID} to ${TARGET_INSTANCE_NAME} (${TARGET_INSTANCE_ID}) as ${EBS_DATA_DEVICE}..."
  aws ec2 attach-volume \
    --region "${AWS_REGION}" \
    --volume-id "${EBS_DATA_VOLUME_ID}" \
    --instance-id "${TARGET_INSTANCE_ID}" \
    --device "${EBS_DATA_DEVICE}" >/dev/null
fi

log "Waiting for volume ${EBS_DATA_VOLUME_ID} to reach state 'in-use'..."
aws ec2 wait volume-in-use --region "${AWS_REGION}" --volume-ids "${EBS_DATA_VOLUME_ID}"

# --- 4. Create or Reuse the Private Versioned S3 Bucket ---
if [[ -z "${S3_BUCKET_NAME}" ]]; then
  S3_BUCKET_NAME="unicircle-cse363-${ACCOUNT_ID}-${AWS_REGION}"
fi

if aws s3api head-bucket --bucket "${S3_BUCKET_NAME}" --region "${AWS_REGION}" >/dev/null 2>&1; then
  log "Reusing existing S3 bucket: ${S3_BUCKET_NAME}"
else
  log "Creating private S3 bucket ${S3_BUCKET_NAME} in ${AWS_REGION}..."
  if [[ "${AWS_REGION}" == "us-east-1" ]]; then
    aws s3api create-bucket \
      --bucket "${S3_BUCKET_NAME}" \
      --region "${AWS_REGION}" >/dev/null
  else
    aws s3api create-bucket \
      --bucket "${S3_BUCKET_NAME}" \
      --region "${AWS_REGION}" \
      --create-bucket-configuration "LocationConstraint=${AWS_REGION}" >/dev/null
  fi
fi

log "Enforcing Block Public Access (all four settings ON)..."
aws s3api put-public-access-block \
  --bucket "${S3_BUCKET_NAME}" \
  --region "${AWS_REGION}" \
  --public-access-block-configuration \
  "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

log "Enabling S3 Bucket Versioning..."
aws s3api put-bucket-versioning \
  --bucket "${S3_BUCKET_NAME}" \
  --region "${AWS_REGION}" \
  --versioning-configuration "Status=Enabled"

log "Configuring default SSE-S3 (AES256) server-side encryption..."
aws s3api put-bucket-encryption \
  --bucket "${S3_BUCKET_NAME}" \
  --region "${AWS_REGION}" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'

log "Enforcing bucket-owner ownership (disabling ACLs)..."
aws s3api put-bucket-ownership-controls \
  --bucket "${S3_BUCKET_NAME}" \
  --region "${AWS_REGION}" \
  --ownership-controls '{"Rules":[{"ObjectOwnership":"BucketOwnerEnforced"}]}'

log "Tagging S3 bucket with Project=${PROJECT_TAG}, ManagedBy=${MANAGED_BY_TAG}..."
aws s3api put-bucket-tagging \
  --bucket "${S3_BUCKET_NAME}" \
  --region "${AWS_REGION}" \
  --tagging "TagSet=[{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=storage}]"

apply_bucket_cors "${S3_BUCKET_NAME}" "${AWS_REGION}" "${APP_DOMAIN}"

save_state_var "S3_BUCKET_NAME" "${S3_BUCKET_NAME}"
save_state_var "S3_BUCKET_REGION" "${AWS_REGION}"
save_state_var "S3_BUCKET_ARN" "arn:aws:s3:::${S3_BUCKET_NAME}"
save_state_var "S3_CORS_ALLOWED_ORIGIN" "https://${APP_DOMAIN}"

log "Storage provisioning complete. State saved to ${STATE_FILE}:"
cat <<EOF
  EBS_DATA_VOLUME_ID     = ${EBS_DATA_VOLUME_ID} (${EBS_DATA_SIZE_GB} GiB ${EBS_DATA_TYPE}, encrypted, ${TARGET_AZ})
  EBS_DATA_HOST_NAME     = ${TARGET_INSTANCE_NAME} (${TARGET_INSTANCE_ID})
  EBS_DATA_DEVICE        = ${EBS_DATA_DEVICE} (guest device is usually /dev/nvme1n1; resolve by volume ID)
  S3_BUCKET_NAME         = ${S3_BUCKET_NAME}
  S3_BUCKET_REGION       = ${AWS_REGION}
  S3_CORS_ALLOWED_ORIGIN = https://${APP_DOMAIN}
EOF
