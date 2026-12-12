#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — Milestone B Redacted AWS CLI Verification Output Generator
# Role 2: AWS Compute & Networking (@Omaral-Mukhtar)
# Queries VPC, Subnets, Route Tables, S3 Gateway Endpoint, Security Groups,
# EC2 instances, and zero-NAT/EIP checks, automatically redacting AWS Account
# IDs (<REDACTED_ACCOUNT_ID>) and OPERATOR_CIDR (<OPERATOR_IP>/32).
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="${SCRIPT_DIR}"
CONFIG_FILE="${INFRA_DIR}/config.env"
STATE_FILE="${INFRA_DIR}/state.env"

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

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
OPERATOR_IP="${OPERATOR_CIDR%/*}"

if ! command -v aws >/dev/null 2>&1 || ! aws --version 2>&1 | grep -q '^aws-cli/2\.'; then
  die "AWS CLI v2 is required."
fi
if [[ "${AWS_REGION}" != "us-east-1" && "${AWS_REGION}" != "us-west-2" ]]; then
  die "AWS_REGION must be us-east-1 or us-west-2 (got: ${AWS_REGION})."
fi

ACCOUNT_ID="$(aws sts get-caller-identity --region "${AWS_REGION}" --query Account --output text)" \
  || die "AWS STS credentials are invalid or expired."

escape_sed_pattern() {
  # shellcheck disable=SC2016
  printf '%s' "$1" | sed -e 's/[.[\*^$()+?{|}\/]/\\&/g'
}

redact_output() {
  local sed_args=()
  if [[ -n "${ACCOUNT_ID}" ]]; then
    sed_args+=(-e "s/${ACCOUNT_ID}/<REDACTED_ACCOUNT_ID>/g")
  fi
  # Redact any other standalone 12-digit AWS account IDs in JSON/ARN output
  sed_args+=(-e 's/([":/[:space:]])[0-9]{12}(["/:[:space:],]|$)/\1<REDACTED_ACCOUNT_ID>\2/g')

  if [[ -n "${OPERATOR_CIDR}" && "${OPERATOR_CIDR}" != *"<OPERATOR_IP>"* ]]; then
    local esc_cidr esc_ip
    esc_cidr="$(escape_sed_pattern "${OPERATOR_CIDR}")"
    esc_ip="$(escape_sed_pattern "${OPERATOR_IP}")"
    sed_args+=(-e "s/${esc_cidr}/<OPERATOR_IP>\/32/g")
    sed_args+=(-e "s/${esc_ip}/<OPERATOR_IP>/g")
  fi

  sed -E "${sed_args[@]}"
}

check_cost_hygiene() {
  printf '{\n  "ActiveNatGateways": '
  aws ec2 describe-nat-gateways --region "${AWS_REGION}" \
    --filter "Name=state,Values=pending,available,deleting" \
    --query "NatGateways[].NatGatewayId" --output json
  printf ',\n  "AllocatedElasticIps": '
  aws ec2 describe-addresses --region "${AWS_REGION}" \
    --query "Addresses[].AllocationId" --output json
  printf '\n}\n'
}

emit_section() {
  local title="$1"
  local cmd_display="$2"
  shift 2

  printf '### %s\n\n' "${title}"
  # shellcheck disable=SC2016
  printf '```bash\n%s\n```\n\n' "${cmd_display}"
  # shellcheck disable=SC2016
  printf '```json\n'
  "$@" | redact_output
  # shellcheck disable=SC2016
  printf '```\n\n'
}

printf '## Redacted AWS CLI Verification Snapshot\n\n'
# shellcheck disable=SC2016
printf -- '- **Captured At (UTC):** `%s`\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
# shellcheck disable=SC2016
printf -- '- **AWS Region:** `%s`\n' "${AWS_REGION}"
# shellcheck disable=SC2016
printf -- '- **Project Tag:** `Project=%s`\n' "${PROJECT_TAG}"
# shellcheck disable=SC2016
printf -- '- **Deploy Mode:** `%s`\n\n' "${DEPLOY_MODE:-2-ec2}"

emit_section \
  "1. Custom VPC (unicircle-vpc)" \
  "aws ec2 describe-vpcs --region \"\$AWS_REGION\" --filters Name=tag:Project,Values=${PROJECT_TAG} --output json" \
  aws ec2 describe-vpcs \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
    --query 'Vpcs[].{VpcId:VpcId,CidrBlock:CidrBlock,State:State,Tags:Tags}' \
    --output json

emit_section \
  "2. Public & Private Subnets" \
  "aws ec2 describe-subnets --region \"\$AWS_REGION\" --filters Name=tag:Project,Values=${PROJECT_TAG} --output json" \
  aws ec2 describe-subnets \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
    --query 'Subnets[].{SubnetId:SubnetId,CidrBlock:CidrBlock,AZ:AvailabilityZone,MapPublicIpOnLaunch:MapPublicIpOnLaunch,Tags:Tags}' \
    --output json

emit_section \
  "3. Explicit Route Tables (rtb-public & rtb-private)" \
  "aws ec2 describe-route-tables --region \"\$AWS_REGION\" --filters Name=tag:Project,Values=${PROJECT_TAG} --output json" \
  aws ec2 describe-route-tables \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
    --query 'RouteTables[].{RouteTableId:RouteTableId,Routes:Routes,Associations:Associations[].{SubnetId:SubnetId,Main:Main},Tags:Tags}' \
    --output json

emit_section \
  "4. S3 Gateway VPC Endpoint (vpce-s3)" \
  "aws ec2 describe-vpc-endpoints --region \"\$AWS_REGION\" --filters Name=tag:Project,Values=${PROJECT_TAG} --output json" \
  aws ec2 describe-vpc-endpoints \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
    --query 'VpcEndpoints[].{VpcEndpointId:VpcEndpointId,VpcEndpointType:VpcEndpointType,ServiceName:ServiceName,State:State,RouteTableIds:RouteTableIds,Tags:Tags}' \
    --output json

emit_section \
  "5. Security Groups (unicircle-sg-app [Name=sg-app] & unicircle-sg-db [Name=sg-db])" \
  "aws ec2 describe-security-groups --region \"\$AWS_REGION\" --filters Name=tag:Project,Values=${PROJECT_TAG} --output json" \
  aws ec2 describe-security-groups \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
    --query 'SecurityGroups[].{GroupId:GroupId,GroupName:GroupName,Tags:Tags,IpPermissions:IpPermissions,IpPermissionsEgress:IpPermissionsEgress}' \
    --output json

# shellcheck disable=SC2016
emit_section \
  "6. EC2 Instances (unicircle-app-ec2 & unicircle-db-ec2)" \
  "aws ec2 describe-instances --region \"\$AWS_REGION\" --filters Name=tag:Project,Values=${PROJECT_TAG} --output json" \
  aws ec2 describe-instances \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" \
              "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query 'Reservations[].Instances[].{InstanceId:InstanceId,Name:Tags[?Key==`Name`]|[0].Value,InstanceType:InstanceType,ImageId:ImageId,State:State.Name,AZ:Placement.AvailabilityZone,SubnetId:SubnetId,PrivateIpAddress:PrivateIpAddress,PublicIpAddress:PublicIpAddress,IamInstanceProfile:IamInstanceProfile.Arn,MetadataOptions:MetadataOptions,SecurityGroups:SecurityGroups}' \
    --output json

emit_section \
  "7. Learner Lab Cost Guardrail Check (Zero NAT Gateways & Zero Elastic IPs)" \
  "aws ec2 describe-nat-gateways --region \"\$AWS_REGION\" --filter Name=state,Values=pending,available,deleting && aws ec2 describe-addresses --region \"\$AWS_REGION\"" \
  check_cost_hygiene
