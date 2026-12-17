#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — Reverse-Dependency VPC & EC2 Teardown Script (R8 / T7)
# Role 2: AWS Compute & Networking (@Omaral-Mukhtar)
# Deletes: EC2 -> S3 bucket (all versions + delete markers) -> EBS data volume ->
#          VPC Endpoint -> Security Groups -> Route Tables -> Subnets ->
#          Internet Gateway -> Custom VPC, then verifies zero orphaned resources.
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="${SCRIPT_DIR}"
CONFIG_FILE="${INFRA_DIR}/config.env"
STATE_FILE="${INFRA_DIR}/state.env"

AUTO_CONFIRM="false"
if [[ "${1:-}" == "--yes" ]]; then
  AUTO_CONFIRM="true"
elif [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  cat <<'EOF'
Usage:
  infra/teardown.sh [--yes]

Deletes UniCircle EC2 instances, persistent storage (versioned S3 bucket and
EBS data volume), and custom VPC networking in reverse dependency order
(EC2 -> S3/EBS -> VPCE -> SGs -> Route Tables -> Subnets -> IGW -> VPC) and
runs a post-cleanup hygiene audit. Pass --yes to skip the interactive confirmation.
EOF
  exit 0
elif [[ $# -gt 0 ]]; then
  printf 'ERROR: Unknown argument: %s\n' "$1" >&2
  exit 1
fi

log() {
  printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

# --- 1. Load Config & Validate ---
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

if ! command -v aws >/dev/null 2>&1 || [[ "$(aws --version 2>&1)" != aws-cli/2.* ]]; then
  die "AWS CLI v2 is required."
fi
if [[ "${AWS_REGION}" != "us-east-1" && "${AWS_REGION}" != "us-west-2" ]]; then
  die "AWS_REGION must be us-east-1 or us-west-2 (got: ${AWS_REGION})."
fi

aws sts get-caller-identity --region "${AWS_REGION}" --query Account --output text >/dev/null \
  || die "AWS STS credentials are invalid or expired."

# Safety guard (ADR-003 / #36): never tear down a Terraform-managed stack with
# the CLI script — it would desync terraform.tfstate. Use `terraform destroy`.
TF_MANAGED="$(aws ec2 describe-vpcs \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:ManagedBy,Values=terraform" \
  --query 'Vpcs[].VpcId' --output text)"
if [[ -n "${TF_MANAGED}" && "${TF_MANAGED}" != "None" ]]; then
  die "Found Terraform-managed VPC(s) (${TF_MANAGED}) tagged ManagedBy=terraform. Run 'terraform destroy' in infra/terraform instead of infra/teardown.sh."
fi

if [[ "${AUTO_CONFIRM}" != "true" ]]; then
  printf 'This will TERMINATE all EC2 instances, DELETE persistent storage (the S3 bucket with ALL object versions and the EBS data volume), and DELETE unicircle-vpc resources tagged Project=%s in %s.\n' \
    "${PROJECT_TAG}" "${AWS_REGION}"
  read -r -p "Type 'teardown' to continue: " confirm
  if [[ "${confirm}" != "teardown" ]]; then
    log "Teardown aborted by user."
    exit 0
  fi
fi

# Discover VPC ID if not in state.env
if [[ -z "${VPC_ID:-}" ]]; then
  VPC_ID="$(aws ec2 describe-vpcs \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=unicircle-vpc" \
    --query 'Vpcs[0].VpcId' --output text)"
  if [[ "${VPC_ID}" == "None" ]]; then
    VPC_ID=""
  fi
fi

# --- 2. Terminate EC2 Instances ---
INSTANCE_IDS="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)"

if [[ -n "${INSTANCE_IDS}" && "${INSTANCE_IDS}" != "None" ]]; then
  read -r -a INSTANCE_ARR <<< "${INSTANCE_IDS}"
  log "Terminating EC2 instance(s): ${INSTANCE_ARR[*]}"
  aws ec2 terminate-instances --region "${AWS_REGION}" --instance-ids "${INSTANCE_ARR[@]}" >/dev/null
  log "Waiting for instance-terminated..."
  aws ec2 wait instance-terminated --region "${AWS_REGION}" --instance-ids "${INSTANCE_ARR[@]}"
  log "All Project=${PROJECT_TAG} EC2 instances terminated."
else
  log "No active Project=${PROJECT_TAG} EC2 instances found."
fi

# --- 2b. Delete Persistent Storage (S3 versions + bucket, EBS data volume) ---
log "Deleting persistent storage resources (S3 bucket + EBS data volume)..."
bash "${SCRIPT_DIR}/storage/teardown_storage.sh" \
  || die "Storage teardown failed. Inspect the output above before continuing."

if [[ -z "${VPC_ID}" ]]; then
  log "No unicircle-vpc found in ${AWS_REGION}. Skipping VPC teardown steps."
else
  # --- 3. Delete VPC Endpoints ---
  # shellcheck disable=SC2016
  VPCE_IDS="$(aws ec2 describe-vpc-endpoints \
    --region "${AWS_REGION}" \
    --filters "Name=vpc-id,Values=${VPC_ID}" \
    --query 'VpcEndpoints[?State!=`deleted`].VpcEndpointId' --output text)"

  if [[ -n "${VPCE_IDS}" && "${VPCE_IDS}" != "None" ]]; then
    read -r -a VPCE_ARR <<< "${VPCE_IDS}"
    log "Deleting VPC Endpoint(s): ${VPCE_ARR[*]}"
    aws ec2 delete-vpc-endpoints --region "${AWS_REGION}" --vpc-endpoint-ids "${VPCE_ARR[@]}" >/dev/null
  fi

  # --- 4. Revoke Cross-SG Rules & Delete Non-Default Security Groups ---
  # shellcheck disable=SC2016
  SG_IDS="$(aws ec2 describe-security-groups \
    --region "${AWS_REGION}" \
    --filters "Name=vpc-id,Values=${VPC_ID}" \
    --query 'SecurityGroups[?GroupName!=`default`].GroupId' --output text)"

  if [[ -n "${SG_IDS}" && "${SG_IDS}" != "None" ]]; then
    read -r -a SG_ARR <<< "${SG_IDS}"
    # Pass 1: revoke all ingress/egress rules first to break sg-app <-> sg-db dependency cycles
    for sg_id in "${SG_ARR[@]}"; do
      log "Revoking ingress/egress rules on Security Group ${sg_id}..."
      INGRESS_JSON="$(aws ec2 describe-security-groups --region "${AWS_REGION}" --group-ids "${sg_id}" \
        --query 'SecurityGroups[0].IpPermissions' --output json)"
      if [[ "${INGRESS_JSON}" != "[]" && "${INGRESS_JSON}" != "null" ]]; then
        aws ec2 revoke-security-group-ingress --region "${AWS_REGION}" \
          --group-id "${sg_id}" --ip-permissions "${INGRESS_JSON}" >/dev/null 2>&1 || true
      fi

      EGRESS_JSON="$(aws ec2 describe-security-groups --region "${AWS_REGION}" --group-ids "${sg_id}" \
        --query 'SecurityGroups[0].IpPermissionsEgress' --output json)"
      if [[ "${EGRESS_JSON}" != "[]" && "${EGRESS_JSON}" != "null" ]]; then
        aws ec2 revoke-security-group-egress --region "${AWS_REGION}" \
          --group-id "${sg_id}" --ip-permissions "${EGRESS_JSON}" >/dev/null 2>&1 || true
      fi
    done

    # Pass 2: delete the Security Groups cleanly
    for sg_id in "${SG_ARR[@]}"; do
      log "Deleting Security Group ${sg_id}..."
      aws ec2 delete-security-group --region "${AWS_REGION}" --group-id "${sg_id}"
    done
  fi

  # --- 5. Disassociate & Delete Custom Route Tables ---
  # shellcheck disable=SC2016
  RTB_IDS="$(aws ec2 describe-route-tables \
    --region "${AWS_REGION}" \
    --filters "Name=vpc-id,Values=${VPC_ID}" \
    --query 'RouteTables[?length(Associations[?Main==`true`])==`0`].RouteTableId' --output text)"

  if [[ -n "${RTB_IDS}" && "${RTB_IDS}" != "None" ]]; then
    read -r -a RTB_ARR <<< "${RTB_IDS}"
    for rtb_id in "${RTB_ARR[@]}"; do
      # shellcheck disable=SC2016
      ASSOC_IDS="$(aws ec2 describe-route-tables --region "${AWS_REGION}" --route-table-ids "${rtb_id}" \
        --query 'RouteTables[0].Associations[?Main!=`true`].RouteTableAssociationId' --output text)"
      if [[ -n "${ASSOC_IDS}" && "${ASSOC_IDS}" != "None" ]]; then
        read -r -a ASSOC_ARR <<< "${ASSOC_IDS}"
        for assoc_id in "${ASSOC_ARR[@]}"; do
          log "Disassociating route table association ${assoc_id}..."
          aws ec2 disassociate-route-table --region "${AWS_REGION}" --association-id "${assoc_id}"
        done
      fi
      log "Deleting route table ${rtb_id}..."
      aws ec2 delete-route-table --region "${AWS_REGION}" --route-table-id "${rtb_id}"
    done
  fi

  # --- 6. Delete Subnets ---
  SUBNET_IDS="$(aws ec2 describe-subnets \
    --region "${AWS_REGION}" \
    --filters "Name=vpc-id,Values=${VPC_ID}" \
    --query 'Subnets[].SubnetId' --output text)"

  if [[ -n "${SUBNET_IDS}" && "${SUBNET_IDS}" != "None" ]]; then
    read -r -a SUBNET_ARR <<< "${SUBNET_IDS}"
    for subnet_id in "${SUBNET_ARR[@]}"; do
      log "Deleting subnet ${subnet_id}..."
      aws ec2 delete-subnet --region "${AWS_REGION}" --subnet-id "${subnet_id}"
    done
  fi

  # --- 7. Detach & Delete Internet Gateways ---
  IGW_IDS="$(aws ec2 describe-internet-gateways \
    --region "${AWS_REGION}" \
    --filters "Name=attachment.vpc-id,Values=${VPC_ID}" \
    --query 'InternetGateways[].InternetGatewayId' --output text)"

  if [[ -n "${IGW_IDS}" && "${IGW_IDS}" != "None" ]]; then
    read -r -a IGW_ARR <<< "${IGW_IDS}"
    for igw_id in "${IGW_ARR[@]}"; do
      log "Detaching and deleting Internet Gateway ${igw_id}..."
      aws ec2 detach-internet-gateway --region "${AWS_REGION}" --internet-gateway-id "${igw_id}" --vpc-id "${VPC_ID}"
      aws ec2 delete-internet-gateway --region "${AWS_REGION}" --internet-gateway-id "${igw_id}"
    done
  fi

  # --- 8. Delete Custom VPC ---
  log "Deleting VPC ${VPC_ID}..."
  aws ec2 delete-vpc --region "${AWS_REGION}" --vpc-id "${VPC_ID}"
fi

# --- 9. Post-Cleanup Hygiene Audit (T7 / R8) ---
log "Running post-cleanup audit in ${AWS_REGION} (Project=${PROJECT_TAG})..."
REM_INSTANCES="$(aws ec2 describe-instances --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)"
REM_VPCS="$(aws ec2 describe-vpcs --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
  --query 'Vpcs[].VpcId' --output text)"
REM_VOLS="$(aws ec2 describe-volumes --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=status,Values=available" \
  --query 'Volumes[].VolumeId' --output text)"
REM_NATS="$(aws ec2 describe-nat-gateways --region "${AWS_REGION}" \
  --filter "Name=state,Values=pending,available,deleting" \
  --query 'NatGateways[].NatGatewayId' --output text)"
REM_EIPS="$(aws ec2 describe-addresses --region "${AWS_REGION}" \
  --query 'Addresses[].AllocationId' --output text)"
REM_BUCKETS="$(aws s3api list-buckets --region "${AWS_REGION}" \
  --query 'Buckets[].Name' --output text 2>/dev/null | tr '\t' '\n' | grep -E '^unicircle-cse363-' || true)"
if [[ -z "${REM_BUCKETS}" && -n "${S3_BUCKET_NAME:-}" ]] \
  && aws s3api head-bucket --bucket "${S3_BUCKET_NAME}" --region "${AWS_REGION}" >/dev/null 2>&1; then
  REM_BUCKETS="${S3_BUCKET_NAME}"
fi

cat <<EOF
Post-cleanup audit (${AWS_REGION}):
  Remaining EC2 instances (Project=${PROJECT_TAG}) : ${REM_INSTANCES:-<none>}
  Remaining VPCs (Project=${PROJECT_TAG})          : ${REM_VPCS:-<none>}
  Unattached EBS volumes (Project=${PROJECT_TAG})  : ${REM_VOLS:-<none>}
  Remaining project S3 buckets                     : ${REM_BUCKETS:-<none>}
  Active NAT Gateways                              : ${REM_NATS:-<none>}
  Allocated Elastic IPs                            : ${REM_EIPS:-<none>}
EOF

if [[ -n "${REM_VOLS}" && "${REM_VOLS}" != "None" ]]; then
  printf 'NOTE: Unattached EBS data volumes remain (%s). Inspect teardown errors above.\n' "${REM_VOLS}"
fi
if [[ -n "${REM_BUCKETS}" ]]; then
  printf 'NOTE: Project S3 bucket(s) remain (%s). Inspect teardown errors above.\n' "${REM_BUCKETS}"
fi

if [[ -f "${STATE_FILE}" ]]; then
  rm -f "${STATE_FILE}"
  log "Removed local state file ${STATE_FILE}."
fi

log "Teardown complete."
