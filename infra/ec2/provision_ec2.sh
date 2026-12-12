#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — EC2 Provisioning Script (2-EC2 Bonus Primary & Single-EC2 Fallback)
# Role 2: AWS Compute & Networking (@Omaral-Mukhtar)
# Aligned with docs/03-architecture/VPC_NETWORKING.md & ADR-001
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

# --- 1. Load Config & VPC State ---
if [[ ! -f "${CONFIG_FILE}" ]]; then
  die "Missing ${CONFIG_FILE}. Run: cp infra/config.env.example infra/config.env and fill in your values."
fi
if [[ ! -f "${STATE_FILE}" ]]; then
  die "Missing ${STATE_FILE}. Run infra/vpc/provision_vpc.sh first."
fi

# shellcheck source=/dev/null
source "${CONFIG_FILE}"
# shellcheck source=/dev/null
source "${STATE_FILE}"

AWS_REGION="${AWS_REGION:-us-east-1}"
PROJECT_TAG="${PROJECT_TAG:-CSE363}"
MANAGED_BY_TAG="${MANAGED_BY_TAG:-cli}"
DEPLOY_MODE="${DEPLOY_MODE:-2-ec2}"
APP_INSTANCE_TYPE="${APP_INSTANCE_TYPE:-t3.small}"
DB_INSTANCE_TYPE="${DB_INSTANCE_TYPE:-t3.micro}"
ROOT_VOLUME_SIZE_GB="${ROOT_VOLUME_SIZE_GB:-8}"
IAM_INSTANCE_PROFILE="${IAM_INSTANCE_PROFILE:-LabInstanceProfile}"
ENABLE_S3_VPCE="${ENABLE_S3_VPCE:-true}"
DB_CUSTOM_AMI_ID="${DB_CUSTOM_AMI_ID:-}"
KEY_NAME="${KEY_NAME:-}"

if ! command -v aws >/dev/null 2>&1; then
  die "AWS CLI v2 is not installed or not in PATH."
fi
if ! aws --version 2>&1 | grep -q '^aws-cli/2\.'; then
  die "AWS CLI v2 is required (found: $(aws --version 2>&1))."
fi
if [[ "${AWS_REGION}" != "us-east-1" && "${AWS_REGION}" != "us-west-2" ]]; then
  die "AWS_REGION must be us-east-1 or us-west-2 (got: ${AWS_REGION})."
fi
if [[ "${DEPLOY_MODE}" != "2-ec2" && "${DEPLOY_MODE}" != "single-ec2" ]]; then
  die "DEPLOY_MODE must be '2-ec2' or 'single-ec2' (got: ${DEPLOY_MODE})."
fi
if [[ -z "${KEY_NAME}" || "${KEY_NAME}" == *"<YOUR_EC2_KEY_PAIR_NAME>"* ]]; then
  die "Set KEY_NAME to an existing EC2 key pair in ${CONFIG_FILE}."
fi
if [[ -z "${PUBLIC_SUBNET_ID:-}" || -z "${SG_APP_ID:-}" ]]; then
  die "PUBLIC_SUBNET_ID or SG_APP_ID missing in ${STATE_FILE}. Re-run infra/vpc/provision_vpc.sh."
fi
if [[ "${DEPLOY_MODE}" == "2-ec2" && ( -z "${PRIVATE_SUBNET_ID:-}" || -z "${SG_DB_ID:-}" ) ]]; then
  die "PRIVATE_SUBNET_ID or SG_DB_ID missing in ${STATE_FILE}. Re-run infra/vpc/provision_vpc.sh."
fi

log "Validating AWS STS credentials and EC2 key pair (${KEY_NAME}) in ${AWS_REGION}..."
aws sts get-caller-identity --region "${AWS_REGION}" --query Account --output text >/dev/null \
  || die "AWS STS credentials are invalid or expired."
aws ec2 describe-key-pairs --region "${AWS_REGION}" --key-names "${KEY_NAME}" --output text >/dev/null \
  || die "EC2 key pair '${KEY_NAME}' not found in ${AWS_REGION}. Create or import it in AWS Console first."

# --- 2. Resolve Latest Amazon Linux 2023 x86_64 AMI via SSM Parameter Store ---
log "Resolving latest Amazon Linux 2023 x86_64 AMI from SSM Parameter Store..."
AL2023_AMI_ID="$(aws ssm get-parameter \
  --region "${AWS_REGION}" \
  --name "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64" \
  --query "Parameter.Value" --output text)"

if [[ -z "${AL2023_AMI_ID}" || "${AL2023_AMI_ID}" == "None" ]]; then
  die "Failed to resolve Amazon Linux 2023 AMI ID from SSM Parameter Store."
fi
log "Resolved AL2023_AMI_ID = ${AL2023_AMI_ID}"
save_state_var "AL2023_AMI_ID" "${AL2023_AMI_ID}"
save_state_var "DEPLOY_MODE" "${DEPLOY_MODE}"

# --- 3. Launch or Reuse Public App EC2 (unicircle-app-ec2) ---
APP_INSTANCE_ID="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
            "Name=tag:Name,Values=unicircle-app-ec2" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)"

APP_LAUNCHED="false"
if [[ -z "${APP_INSTANCE_ID}" || "${APP_INSTANCE_ID}" == "None" ]]; then
  log "Launching unicircle-app-ec2 (${APP_INSTANCE_TYPE}, CpuCredits=standard, IMDSv2, ${IAM_INSTANCE_PROFILE})..."
  APP_START_EPOCH="$(date +%s)"
  APP_INSTANCE_ID="$(aws ec2 run-instances \
    --region "${AWS_REGION}" \
    --image-id "${AL2023_AMI_ID}" \
    --instance-type "${APP_INSTANCE_TYPE}" \
    --key-name "${KEY_NAME}" \
    --subnet-id "${PUBLIC_SUBNET_ID}" \
    --security-group-ids "${SG_APP_ID}" \
    --associate-public-ip-address \
    --iam-instance-profile "Name=${IAM_INSTANCE_PROFILE}" \
    --credit-specification "CpuCredits=standard" \
    --metadata-options "HttpTokens=required,HttpPutResponseHopLimit=2,HttpEndpoint=enabled" \
    --block-device-mappings "[{\"DeviceName\":\"/dev/xvda\",\"Ebs\":{\"VolumeSize\":${ROOT_VOLUME_SIZE_GB},\"VolumeType\":\"gp3\",\"DeleteOnTermination\":true}}]" \
    --tag-specifications \
      "ResourceType=instance,Tags=[{Key=Name,Value=unicircle-app-ec2},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=app}]" \
      "ResourceType=volume,Tags=[{Key=Name,Value=unicircle-app-root},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=app}]" \
    --query 'Instances[0].InstanceId' --output text)"
  APP_LAUNCHED="true"
  log "Launched unicircle-app-ec2: ${APP_INSTANCE_ID}"
else
  log "Reusing existing unicircle-app-ec2: ${APP_INSTANCE_ID}"
fi
save_state_var "APP_INSTANCE_ID" "${APP_INSTANCE_ID}"

# --- 4. Launch or Reuse Private DB EC2 (unicircle-db-ec2, 2-EC2 mode only) ---
DB_INSTANCE_ID=""
DB_LAUNCHED="false"
if [[ "${DEPLOY_MODE}" == "2-ec2" ]]; then
  DB_AMI_ID="${DB_CUSTOM_AMI_ID:-${AL2023_AMI_ID}}"
  DB_INSTANCE_ID="$(aws ec2 describe-instances \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
              "Name=tag:Name,Values=unicircle-db-ec2" \
              "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query 'Reservations[0].Instances[0].InstanceId' --output text)"

  if [[ -z "${DB_INSTANCE_ID}" || "${DB_INSTANCE_ID}" == "None" ]]; then
    log "Launching unicircle-db-ec2 (${DB_INSTANCE_TYPE}, private subnet, NO public IP, IMDSv2, AMI=${DB_AMI_ID})..."
    DB_START_EPOCH="$(date +%s)"
    DB_PROFILE_ARGS=()
    if [[ "${ENABLE_S3_VPCE}" == "true" ]]; then
      DB_PROFILE_ARGS=(--iam-instance-profile "Name=${IAM_INSTANCE_PROFILE}")
    fi

    DB_INSTANCE_ID="$(aws ec2 run-instances \
      --region "${AWS_REGION}" \
      --image-id "${DB_AMI_ID}" \
      --instance-type "${DB_INSTANCE_TYPE}" \
      --key-name "${KEY_NAME}" \
      --subnet-id "${PRIVATE_SUBNET_ID}" \
      --security-group-ids "${SG_DB_ID}" \
      --no-associate-public-ip-address \
      "${DB_PROFILE_ARGS[@]}" \
      --credit-specification "CpuCredits=standard" \
      --metadata-options "HttpTokens=required,HttpPutResponseHopLimit=2,HttpEndpoint=enabled" \
      --block-device-mappings "[{\"DeviceName\":\"/dev/xvda\",\"Ebs\":{\"VolumeSize\":${ROOT_VOLUME_SIZE_GB},\"VolumeType\":\"gp3\",\"DeleteOnTermination\":true}}]" \
      --tag-specifications \
        "ResourceType=instance,Tags=[{Key=Name,Value=unicircle-db-ec2},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=db}]" \
        "ResourceType=volume,Tags=[{Key=Name,Value=unicircle-db-root},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=db}]" \
      --query 'Instances[0].InstanceId' --output text)"
    DB_LAUNCHED="true"
    log "Launched unicircle-db-ec2: ${DB_INSTANCE_ID}"
  else
    log "Reusing existing unicircle-db-ec2: ${DB_INSTANCE_ID}"
  fi
  save_state_var "DB_INSTANCE_ID" "${DB_INSTANCE_ID}"
else
  log "DEPLOY_MODE=single-ec2: Skipping Private DB EC2 launch (private subnet ${PRIVATE_SUBNET_ID} reserved as internal tier)."
  save_state_var "DB_INSTANCE_ID" ""
  save_state_var "DB_PRIVATE_IP" ""
fi

# --- 5. Wait for instance-running & instance-status-ok and Print Measured Boot Times ---
WAIT_IDS=("${APP_INSTANCE_ID}")
if [[ -n "${DB_INSTANCE_ID}" ]]; then
  WAIT_IDS+=("${DB_INSTANCE_ID}")
fi

log "Waiting for instance-running on: ${WAIT_IDS[*]}..."
aws ec2 wait instance-running --region "${AWS_REGION}" --instance-ids "${WAIT_IDS[@]}"
RUNNING_EPOCH="$(date +%s)"

if [[ "${APP_LAUNCHED}" == "true" ]]; then
  log "[measured] unicircle-app-ec2 reached instance-running in $((RUNNING_EPOCH - APP_START_EPOCH))s"
fi
if [[ "${DB_LAUNCHED}" == "true" ]]; then
  log "[measured] unicircle-db-ec2 reached instance-running in $((RUNNING_EPOCH - DB_START_EPOCH))s"
fi

log "Waiting for instance-status-ok (2/2 status checks) on: ${WAIT_IDS[*]}..."
aws ec2 wait instance-status-ok --region "${AWS_REGION}" --instance-ids "${WAIT_IDS[@]}"
STATUS_OK_EPOCH="$(date +%s)"

if [[ "${APP_LAUNCHED}" == "true" ]]; then
  log "[measured] unicircle-app-ec2 reached instance-status-ok in $((STATUS_OK_EPOCH - APP_START_EPOCH))s"
fi
if [[ "${DB_LAUNCHED}" == "true" ]]; then
  log "[measured] unicircle-db-ec2 reached instance-status-ok in $((STATUS_OK_EPOCH - DB_START_EPOCH))s"
fi

# --- 6. Record Resulting IPs to infra/state.env ---
APP_PUBLIC_IP="$(aws ec2 describe-instances --region "${AWS_REGION}" --instance-ids "${APP_INSTANCE_ID}" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
APP_PRIVATE_IP="$(aws ec2 describe-instances --region "${AWS_REGION}" --instance-ids "${APP_INSTANCE_ID}" \
  --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)"
save_state_var "APP_PUBLIC_IP" "${APP_PUBLIC_IP}"
save_state_var "APP_PRIVATE_IP" "${APP_PRIVATE_IP}"

DB_PRIVATE_IP=""
if [[ -n "${DB_INSTANCE_ID}" ]]; then
  DB_PRIVATE_IP="$(aws ec2 describe-instances --region "${AWS_REGION}" --instance-ids "${DB_INSTANCE_ID}" \
    --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)"
  save_state_var "DB_PRIVATE_IP" "${DB_PRIVATE_IP}"
fi

log "EC2 provisioning complete. State saved to ${STATE_FILE}:"
cat <<EOF
  DEPLOY_MODE     = ${DEPLOY_MODE}
  AL2023_AMI_ID   = ${AL2023_AMI_ID}
  APP_INSTANCE_ID = ${APP_INSTANCE_ID} (${APP_INSTANCE_TYPE})
  APP_PUBLIC_IP   = ${APP_PUBLIC_IP}
  APP_PRIVATE_IP  = ${APP_PRIVATE_IP}
  DB_INSTANCE_ID  = ${DB_INSTANCE_ID:-<none (single-ec2)>}
  DB_PRIVATE_IP   = ${DB_PRIVATE_IP:-<none (single-ec2)>}
EOF
