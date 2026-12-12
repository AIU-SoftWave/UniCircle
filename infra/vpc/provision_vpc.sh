#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — Custom VPC, Subnets, Route Tables, S3 Endpoint & Security Groups
# Role 2: AWS Compute & Networking (@Omaral-Mukhtar)
# Aligned with docs/03-architecture/VPC_NETWORKING.md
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

ensure_sg_rule() {
  local action="$1"
  shift
  local err_out
  if ! err_out="$(aws ec2 "${action}" --region "${AWS_REGION}" "$@" 2>&1)"; then
    if [[ "${err_out}" == *"InvalidPermission.Duplicate"* ]]; then
      return 0
    fi
    die "aws ec2 ${action} failed: ${err_out}"
  fi
}

revoke_default_egress() {
  local sg_id="$1"
  local err_out
  if ! err_out="$(aws ec2 revoke-security-group-egress \
    --region "${AWS_REGION}" \
    --group-id "${sg_id}" \
    --ip-permissions '[{"IpProtocol":"-1","IpRanges":[{"CidrIp":"0.0.0.0/0"}]}]' 2>&1)"; then
    if [[ "${err_out}" == *"InvalidPermission.NotFound"* ]]; then
      return 0
    fi
    die "Failed to revoke default all-egress on ${sg_id}: ${err_out}"
  fi
}

# --- 1. Load Configuration & Validate Prerequisites ---
if [[ ! -f "${CONFIG_FILE}" ]]; then
  die "Missing ${CONFIG_FILE}. Run: cp infra/config.env.example infra/config.env and fill in your values."
fi

# shellcheck source=/dev/null
source "${CONFIG_FILE}"

AWS_REGION="${AWS_REGION:-us-east-1}"
AVAILABILITY_ZONE="${AVAILABILITY_ZONE:-${AWS_REGION}a}"
PROJECT_TAG="${PROJECT_TAG:-CSE363}"
MANAGED_BY_TAG="${MANAGED_BY_TAG:-cli}"
VPC_CIDR="${VPC_CIDR:-10.0.0.0/16}"
PUBLIC_SUBNET_CIDR="${PUBLIC_SUBNET_CIDR:-10.0.1.0/24}"
PRIVATE_SUBNET_CIDR="${PRIVATE_SUBNET_CIDR:-10.0.2.0/24}"
VPC_DNS_IP="${VPC_DNS_IP:-10.0.0.2/32}"
ENABLE_S3_VPCE="${ENABLE_S3_VPCE:-true}"
DB_PORT="${DB_PORT:-5432}"
OPERATOR_CIDR="${OPERATOR_CIDR:-}"

if ! command -v aws >/dev/null 2>&1; then
  die "AWS CLI v2 is not installed or not in PATH."
fi
if ! aws --version 2>&1 | grep -q '^aws-cli/2\.'; then
  die "AWS CLI v2 is required (found: $(aws --version 2>&1))."
fi
if [[ "${AWS_REGION}" != "us-east-1" && "${AWS_REGION}" != "us-west-2" ]]; then
  die "AWS_REGION must be us-east-1 or us-west-2 per AWS Academy Learner Lab guardrails (got: ${AWS_REGION})."
fi
if [[ "${AVAILABILITY_ZONE}" != "${AWS_REGION}"* ]]; then
  die "AVAILABILITY_ZONE (${AVAILABILITY_ZONE}) must belong to AWS_REGION (${AWS_REGION})."
fi
if [[ -z "${OPERATOR_CIDR}" || "${OPERATOR_CIDR}" == *"<OPERATOR_IP>"* ]]; then
  die "Set OPERATOR_CIDR to your current IP/32 in ${CONFIG_FILE} (never 0.0.0.0/0)."
fi
if [[ ! "${OPERATOR_CIDR}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then
  die "OPERATOR_CIDR must be a single-host /32 CIDR for least-privilege SSH (got: ${OPERATOR_CIDR})."
fi
if [[ ! "${DB_PORT}" =~ ^[0-9]+$ ]]; then
  die "DB_PORT must be numeric (got: ${DB_PORT})."
fi

log "Validating active AWS Academy Learner Lab credentials in ${AWS_REGION}..."
aws sts get-caller-identity --region "${AWS_REGION}" --query Account --output text >/dev/null \
  || die "AWS STS credentials are invalid or expired. Refresh Learner Lab credentials and retry."

# --- 2. VPC (unicircle-vpc) ---
VPC_ID="$(aws ec2 describe-vpcs \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=unicircle-vpc" "Name=cidr-block-association.cidr-block,Values=${VPC_CIDR}" \
  --query 'Vpcs[0].VpcId' --output text)"

if [[ -z "${VPC_ID}" || "${VPC_ID}" == "None" ]]; then
  log "Creating custom VPC unicircle-vpc (${VPC_CIDR})..."
  VPC_ID="$(aws ec2 create-vpc \
    --region "${AWS_REGION}" \
    --cidr-block "${VPC_CIDR}" \
    --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=unicircle-vpc},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=vpc}]" \
    --query 'Vpc.VpcId' --output text)"
else
  log "Reusing existing VPC unicircle-vpc: ${VPC_ID}"
fi

aws ec2 modify-vpc-attribute --region "${AWS_REGION}" --vpc-id "${VPC_ID}" --enable-dns-support '{"Value":true}'
aws ec2 modify-vpc-attribute --region "${AWS_REGION}" --vpc-id "${VPC_ID}" --enable-dns-hostnames '{"Value":true}'
save_state_var "VPC_ID" "${VPC_ID}"

# --- 3. Internet Gateway (unicircle-igw) ---
IGW_ID="$(aws ec2 describe-internet-gateways \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=unicircle-igw" \
  --query 'InternetGateways[0].InternetGatewayId' --output text)"

if [[ -z "${IGW_ID}" || "${IGW_ID}" == "None" ]]; then
  log "Creating Internet Gateway unicircle-igw..."
  IGW_ID="$(aws ec2 create-internet-gateway \
    --region "${AWS_REGION}" \
    --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=unicircle-igw},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=network}]" \
    --query 'InternetGateway.InternetGatewayId' --output text)"
else
  log "Reusing existing Internet Gateway unicircle-igw: ${IGW_ID}"
fi

ATTACHED_VPC="$(aws ec2 describe-internet-gateways \
  --region "${AWS_REGION}" \
  --internet-gateway-ids "${IGW_ID}" \
  --query 'InternetGateways[0].Attachments[0].VpcId' --output text)"

if [[ "${ATTACHED_VPC}" != "${VPC_ID}" ]]; then
  log "Attaching ${IGW_ID} to ${VPC_ID}..."
  aws ec2 attach-internet-gateway --region "${AWS_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}"
fi
save_state_var "IGW_ID" "${IGW_ID}"

# --- 4. Subnets (Public & Private in Single AZ) ---
PUBLIC_SUBNET_ID="$(aws ec2 describe-subnets \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=tag:Name,Values=unicircle-public-subnet" \
  --query 'Subnets[0].SubnetId' --output text)"

if [[ -z "${PUBLIC_SUBNET_ID}" || "${PUBLIC_SUBNET_ID}" == "None" ]]; then
  log "Creating public subnet unicircle-public-subnet (${PUBLIC_SUBNET_CIDR} in ${AVAILABILITY_ZONE})..."
  PUBLIC_SUBNET_ID="$(aws ec2 create-subnet \
    --region "${AWS_REGION}" \
    --vpc-id "${VPC_ID}" \
    --cidr-block "${PUBLIC_SUBNET_CIDR}" \
    --availability-zone "${AVAILABILITY_ZONE}" \
    --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=unicircle-public-subnet},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=network}]" \
    --query 'Subnet.SubnetId' --output text)"
else
  log "Reusing existing public subnet: ${PUBLIC_SUBNET_ID}"
fi
aws ec2 modify-subnet-attribute --region "${AWS_REGION}" --subnet-id "${PUBLIC_SUBNET_ID}" --map-public-ip-on-launch
save_state_var "PUBLIC_SUBNET_ID" "${PUBLIC_SUBNET_ID}"

PRIVATE_SUBNET_ID="$(aws ec2 describe-subnets \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=tag:Name,Values=unicircle-private-subnet" \
  --query 'Subnets[0].SubnetId' --output text)"

if [[ -z "${PRIVATE_SUBNET_ID}" || "${PRIVATE_SUBNET_ID}" == "None" ]]; then
  log "Creating private subnet unicircle-private-subnet (${PRIVATE_SUBNET_CIDR} in ${AVAILABILITY_ZONE})..."
  PRIVATE_SUBNET_ID="$(aws ec2 create-subnet \
    --region "${AWS_REGION}" \
    --vpc-id "${VPC_ID}" \
    --cidr-block "${PRIVATE_SUBNET_CIDR}" \
    --availability-zone "${AVAILABILITY_ZONE}" \
    --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=unicircle-private-subnet},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=network}]" \
    --query 'Subnet.SubnetId' --output text)"
else
  log "Reusing existing private subnet: ${PRIVATE_SUBNET_ID}"
fi
aws ec2 modify-subnet-attribute --region "${AWS_REGION}" --subnet-id "${PRIVATE_SUBNET_ID}" --no-map-public-ip-on-launch
save_state_var "PRIVATE_SUBNET_ID" "${PRIVATE_SUBNET_ID}"

# --- 5. Route Tables (rtb-public & rtb-private) ---
PUBLIC_RTB_ID="$(aws ec2 describe-route-tables \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=tag:Name,Values=rtb-public" \
  --query 'RouteTables[0].RouteTableId' --output text)"

if [[ -z "${PUBLIC_RTB_ID}" || "${PUBLIC_RTB_ID}" == "None" ]]; then
  log "Creating public route table rtb-public..."
  PUBLIC_RTB_ID="$(aws ec2 create-route-table \
    --region "${AWS_REGION}" \
    --vpc-id "${VPC_ID}" \
    --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=rtb-public},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=network}]" \
    --query 'RouteTable.RouteTableId' --output text)"
else
  log "Reusing existing public route table: ${PUBLIC_RTB_ID}"
fi

if ! aws ec2 replace-route --region "${AWS_REGION}" --route-table-id "${PUBLIC_RTB_ID}" \
  --destination-cidr-block "0.0.0.0/0" --gateway-id "${IGW_ID}" >/dev/null 2>&1; then
  aws ec2 create-route --region "${AWS_REGION}" --route-table-id "${PUBLIC_RTB_ID}" \
    --destination-cidr-block "0.0.0.0/0" --gateway-id "${IGW_ID}" >/dev/null
fi

PUB_ASSOC="$(aws ec2 describe-route-tables \
  --region "${AWS_REGION}" \
  --route-table-ids "${PUBLIC_RTB_ID}" \
  --query "RouteTables[0].Associations[?SubnetId=='${PUBLIC_SUBNET_ID}'].RouteTableAssociationId" --output text)"
if [[ -z "${PUB_ASSOC}" || "${PUB_ASSOC}" == "None" ]]; then
  aws ec2 associate-route-table --region "${AWS_REGION}" \
    --route-table-id "${PUBLIC_RTB_ID}" --subnet-id "${PUBLIC_SUBNET_ID}" >/dev/null
fi
save_state_var "PUBLIC_RTB_ID" "${PUBLIC_RTB_ID}"

PRIVATE_RTB_ID="$(aws ec2 describe-route-tables \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=tag:Name,Values=rtb-private" \
  --query 'RouteTables[0].RouteTableId' --output text)"

if [[ -z "${PRIVATE_RTB_ID}" || "${PRIVATE_RTB_ID}" == "None" ]]; then
  log "Creating private route table rtb-private (local-only — no IGW/NAT)..."
  PRIVATE_RTB_ID="$(aws ec2 create-route-table \
    --region "${AWS_REGION}" \
    --vpc-id "${VPC_ID}" \
    --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=rtb-private},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=network}]" \
    --query 'RouteTable.RouteTableId' --output text)"
else
  log "Reusing existing private route table: ${PRIVATE_RTB_ID}"
fi

# Explicitly strip any stale 0.0.0.0/0 default route from rtb-private to enforce local-only isolation
# shellcheck disable=SC2016
STALE_DEFAULT_ROUTE="$(aws ec2 describe-route-tables \
  --region "${AWS_REGION}" \
  --route-table-ids "${PRIVATE_RTB_ID}" \
  --query 'RouteTables[0].Routes[?DestinationCidrBlock==`0.0.0.0/0`].DestinationCidrBlock' --output text)"
if [[ -n "${STALE_DEFAULT_ROUTE}" && "${STALE_DEFAULT_ROUTE}" != "None" ]]; then
  log "Removing stale 0.0.0.0/0 route from private route table ${PRIVATE_RTB_ID}..."
  aws ec2 delete-route --region "${AWS_REGION}" \
    --route-table-id "${PRIVATE_RTB_ID}" --destination-cidr-block "0.0.0.0/0"
fi

PRIV_ASSOC="$(aws ec2 describe-route-tables \
  --region "${AWS_REGION}" \
  --route-table-ids "${PRIVATE_RTB_ID}" \
  --query "RouteTables[0].Associations[?SubnetId=='${PRIVATE_SUBNET_ID}'].RouteTableAssociationId" --output text)"
if [[ -z "${PRIV_ASSOC}" || "${PRIV_ASSOC}" == "None" ]]; then
  aws ec2 associate-route-table --region "${AWS_REGION}" \
    --route-table-id "${PRIVATE_RTB_ID}" --subnet-id "${PRIVATE_SUBNET_ID}" >/dev/null
fi
save_state_var "PRIVATE_RTB_ID" "${PRIVATE_RTB_ID}"

# --- 6. Free ($0/hr) S3 Gateway VPC Endpoint (vpce-s3) ---
S3_SERVICE_NAME="com.amazonaws.${AWS_REGION}.s3"
S3_PREFIX_LIST_ID="$(aws ec2 describe-prefix-lists \
  --region "${AWS_REGION}" \
  --filters "Name=prefix-list-name,Values=${S3_SERVICE_NAME}" \
  --query 'PrefixLists[0].PrefixListId' --output text)"

if [[ -z "${S3_PREFIX_LIST_ID}" || "${S3_PREFIX_LIST_ID}" == "None" ]]; then
  die "Unable to resolve AWS managed S3 prefix list for ${S3_SERVICE_NAME}."
fi
save_state_var "S3_PREFIX_LIST_ID" "${S3_PREFIX_LIST_ID}"

VPCE_S3_ID=""
if [[ "${ENABLE_S3_VPCE}" == "true" ]]; then
  VPCE_S3_ID="$(aws ec2 describe-vpc-endpoints \
    --region "${AWS_REGION}" \
    --filters "Name=vpc-id,Values=${VPC_ID}" "Name=service-name,Values=${S3_SERVICE_NAME}" "Name=vpc-endpoint-state,Values=available,pending" \
    --query 'VpcEndpoints[0].VpcEndpointId' --output text)"

  if [[ -z "${VPCE_S3_ID}" || "${VPCE_S3_ID}" == "None" ]]; then
    log "Creating S3 Gateway VPC Endpoint vpce-s3 (${S3_SERVICE_NAME}, \$0/hr) attached to ${PRIVATE_RTB_ID}..."
    if ! VPCE_S3_ID="$(aws ec2 create-vpc-endpoint \
      --region "${AWS_REGION}" \
      --vpc-id "${VPC_ID}" \
      --vpc-endpoint-type Gateway \
      --service-name "${S3_SERVICE_NAME}" \
      --route-table-ids "${PRIVATE_RTB_ID}" \
      --tag-specifications "ResourceType=vpc-endpoint,Tags=[{Key=Name,Value=vpce-s3},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=network}]" \
      --query 'VpcEndpoint.VpcEndpointId' --output text 2>&1)"; then
      printf 'WARNING: S3 Gateway VPC Endpoint creation failed (%s).\n' "${VPCE_S3_ID}" >&2
      printf 'WARNING: If blocked by Learner Lab SCP, set ENABLE_S3_VPCE="false" in infra/config.env and use the Golden AMI or single-ec2 fallback.\n' >&2
      VPCE_S3_ID=""
    fi
  else
    log "Reusing existing S3 Gateway VPC Endpoint: ${VPCE_S3_ID}"
  fi
else
  log "Skipping S3 Gateway VPC Endpoint (ENABLE_S3_VPCE=${ENABLE_S3_VPCE})."
fi
save_state_var "VPCE_S3_ID" "${VPCE_S3_ID}"

# --- 7. Security Groups (GroupName: unicircle-sg-app / unicircle-sg-db; Name tags: sg-app / sg-db) ---
# Note: AWS reserves the `sg-*` prefix for Security Group IDs and forbids it in --group-name.
SG_APP_ID="$(aws ec2 describe-security-groups \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=group-name,Values=unicircle-sg-app" \
  --query 'SecurityGroups[0].GroupId' --output text)"

if [[ -z "${SG_APP_ID}" || "${SG_APP_ID}" == "None" ]]; then
  log "Creating Security Group unicircle-sg-app (tag Name=sg-app)..."
  SG_APP_ID="$(aws ec2 create-security-group \
    --region "${AWS_REGION}" \
    --vpc-id "${VPC_ID}" \
    --group-name "unicircle-sg-app" \
    --description "UniCircle public App EC2 least-privilege Security Group" \
    --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=sg-app},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=app}]" \
    --query 'GroupId' --output text)"
else
  log "Reusing existing Security Group unicircle-sg-app (Name=sg-app): ${SG_APP_ID}"
fi
save_state_var "SG_APP_ID" "${SG_APP_ID}"

SG_DB_ID="$(aws ec2 describe-security-groups \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=group-name,Values=unicircle-sg-db" \
  --query 'SecurityGroups[0].GroupId' --output text)"

if [[ -z "${SG_DB_ID}" || "${SG_DB_ID}" == "None" ]]; then
  log "Creating Security Group unicircle-sg-db (tag Name=sg-db)..."
  SG_DB_ID="$(aws ec2 create-security-group \
    --region "${AWS_REGION}" \
    --vpc-id "${VPC_ID}" \
    --group-name "unicircle-sg-db" \
    --description "UniCircle private DB EC2 SG-to-SG isolated Security Group" \
    --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=sg-db},{Key=Project,Value=${PROJECT_TAG}},{Key=ManagedBy,Value=${MANAGED_BY_TAG}},{Key=Role,Value=db}]" \
    --query 'GroupId' --output text)"
else
  log "Reusing existing Security Group unicircle-sg-db (Name=sg-db): ${SG_DB_ID}"
fi
save_state_var "SG_DB_ID" "${SG_DB_ID}"

log "Configuring least-privilege rules on sg-app (${SG_APP_ID})..."
# sg-app Inbound: HTTPS 443, HTTP 80 redirect, Operator SSH /32 ONLY (zero DB ports)
ensure_sg_rule authorize-security-group-ingress --group-id "${SG_APP_ID}" \
  --ip-permissions '[{"IpProtocol":"tcp","FromPort":443,"ToPort":443,"IpRanges":[{"CidrIp":"0.0.0.0/0","Description":"HTTPS public ingress"}]}]'
ensure_sg_rule authorize-security-group-ingress --group-id "${SG_APP_ID}" \
  --ip-permissions '[{"IpProtocol":"tcp","FromPort":80,"ToPort":80,"IpRanges":[{"CidrIp":"0.0.0.0/0","Description":"HTTP redirect and ACME HTTP-01"}]}]'
ensure_sg_rule authorize-security-group-ingress --group-id "${SG_APP_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"tcp\",\"FromPort\":22,\"ToPort\":22,\"IpRanges\":[{\"CidrIp\":\"${OPERATOR_CIDR}\",\"Description\":\"Operator SSH and bastion entry\"}]}]"

# sg-app Outbound: revoke default all-egress and add explicit least-privilege rules
revoke_default_egress "${SG_APP_ID}"
ensure_sg_rule authorize-security-group-egress --group-id "${SG_APP_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"tcp\",\"FromPort\":${DB_PORT},\"ToPort\":${DB_PORT},\"UserIdGroupPairs\":[{\"GroupId\":\"${SG_DB_ID}\",\"Description\":\"App to Private DB\"}]}]"
ensure_sg_rule authorize-security-group-egress --group-id "${SG_APP_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"tcp\",\"FromPort\":22,\"ToPort\":22,\"UserIdGroupPairs\":[{\"GroupId\":\"${SG_DB_ID}\",\"Description\":\"Bastion SSH jump to Private DB\"}]}]"
ensure_sg_rule authorize-security-group-egress --group-id "${SG_APP_ID}" \
  --ip-permissions '[{"IpProtocol":"tcp","FromPort":443,"ToPort":443,"IpRanges":[{"CidrIp":"0.0.0.0/0","Description":"AWS APIs, ACME, container registries, OS updates"}]}]'
ensure_sg_rule authorize-security-group-egress --group-id "${SG_APP_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"udp\",\"FromPort\":53,\"ToPort\":53,\"IpRanges\":[{\"CidrIp\":\"${VPC_DNS_IP}\",\"Description\":\"VPC Route 53 Resolver DNS (UDP)\"}]}]"
ensure_sg_rule authorize-security-group-egress --group-id "${SG_APP_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"tcp\",\"FromPort\":53,\"ToPort\":53,\"IpRanges\":[{\"CidrIp\":\"${VPC_DNS_IP}\",\"Description\":\"VPC Route 53 Resolver DNS (TCP)\"}]}]"
ensure_sg_rule authorize-security-group-egress --group-id "${SG_APP_ID}" \
  --ip-permissions '[{"IpProtocol":"udp","FromPort":123,"ToPort":123,"IpRanges":[{"CidrIp":"169.254.169.123/32","Description":"Amazon Time Sync Service (NTP)"}]}]'

log "Configuring SG-to-SG isolated rules on sg-db (${SG_DB_ID})..."
# sg-db Inbound: SG-to-SG from sg-app ONLY (zero 0.0.0.0/0)
ensure_sg_rule authorize-security-group-ingress --group-id "${SG_DB_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"tcp\",\"FromPort\":${DB_PORT},\"ToPort\":${DB_PORT},\"UserIdGroupPairs\":[{\"GroupId\":\"${SG_APP_ID}\",\"Description\":\"DB access from sg-app only\"}]}]"
ensure_sg_rule authorize-security-group-ingress --group-id "${SG_DB_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"tcp\",\"FromPort\":22,\"ToPort\":22,\"UserIdGroupPairs\":[{\"GroupId\":\"${SG_APP_ID}\",\"Description\":\"Bastion SSH from sg-app only\"}]}]"

# sg-db Outbound: revoke default all-egress; allow S3 Gateway Prefix List + VPC DNS only
revoke_default_egress "${SG_DB_ID}"
ensure_sg_rule authorize-security-group-egress --group-id "${SG_DB_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"tcp\",\"FromPort\":443,\"ToPort\":443,\"PrefixListIds\":[{\"PrefixListId\":\"${S3_PREFIX_LIST_ID}\",\"Description\":\"S3 Gateway VPC Endpoint (offline pull/backups)\"}]}]"
ensure_sg_rule authorize-security-group-egress --group-id "${SG_DB_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"udp\",\"FromPort\":53,\"ToPort\":53,\"IpRanges\":[{\"CidrIp\":\"${VPC_DNS_IP}\",\"Description\":\"VPC Route 53 Resolver DNS (UDP) for S3 endpoint\"}]}]"
ensure_sg_rule authorize-security-group-egress --group-id "${SG_DB_ID}" \
  --ip-permissions "[{\"IpProtocol\":\"tcp\",\"FromPort\":53,\"ToPort\":53,\"IpRanges\":[{\"CidrIp\":\"${VPC_DNS_IP}\",\"Description\":\"VPC Route 53 Resolver DNS (TCP) for S3 endpoint\"}]}]"

log "VPC networking provisioning complete. State saved to ${STATE_FILE}:"
cat <<EOF
  VPC_ID            = ${VPC_ID}
  IGW_ID            = ${IGW_ID}
  PUBLIC_SUBNET_ID  = ${PUBLIC_SUBNET_ID} (${PUBLIC_SUBNET_CIDR})
  PRIVATE_SUBNET_ID = ${PRIVATE_SUBNET_ID} (${PRIVATE_SUBNET_CIDR})
  PUBLIC_RTB_ID     = ${PUBLIC_RTB_ID}
  PRIVATE_RTB_ID    = ${PRIVATE_RTB_ID}
  VPCE_S3_ID        = ${VPCE_S3_ID:-<disabled>}
  S3_PREFIX_LIST_ID = ${S3_PREFIX_LIST_ID}
  SG_APP_ID         = ${SG_APP_ID}
  SG_DB_ID          = ${SG_DB_ID}
EOF
