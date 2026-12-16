#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — S3 bucket create/delete helper for Terraform (Issue #36)
#
# Why this exists: the AWS Academy Learner Lab service control policy denies
# s3:GetBucketObjectLockConfiguration. The hashicorp/aws `aws_s3_bucket`
# resource always reads that API and fails with AccessDenied, so only the bucket
# itself is created/deleted here via AWS CLI v2. Its security settings
# (versioning, SSE, Block Public Access, ownership, TLS-only policy) remain
# declarative Terraform resources in modules/storage/main.tf.
#
# Usage: s3_bucket.sh create|destroy <bucket-name> <region> [force-destroy]
# ==============================================================================

ACTION="${1:-}"
BUCKET="${2:-}"
REGION="${3:-}"
FORCE_DESTROY="${4:-true}"

log() {
  printf '[%s] s3_bucket.sh: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"
}

die() {
  printf 'ERROR: s3_bucket.sh: %s\n' "$*" >&2
  exit 1
}

[[ -n "${ACTION}" && -n "${BUCKET}" && -n "${REGION}" ]] \
  || die "usage: s3_bucket.sh create|destroy <bucket-name> <region> [force-destroy]"
if [[ "${REGION}" != "us-east-1" && "${REGION}" != "us-west-2" ]]; then
  die "region must be us-east-1 or us-west-2 (got: ${REGION})."
fi
command -v aws >/dev/null 2>&1 || die "AWS CLI v2 is required on the Terraform operator machine."

bucket_exists() {
  aws s3api head-bucket --bucket "${BUCKET}" --region "${REGION}" >/dev/null 2>&1
}

# Deletes every object version (or every delete marker) until none remain.
delete_all() {
  local field="$1"
  local delete_file
  while true; do
    delete_file="$(mktemp)"
    aws s3api list-object-versions \
      --bucket "${BUCKET}" \
      --region "${REGION}" \
      --max-items 1000 \
      --query "{Objects: ${field}[].{Key:Key,VersionId:VersionId}}" \
      --output json > "${delete_file}"
    if grep -q '"Key"' "${delete_file}"; then
      aws s3api delete-objects \
        --bucket "${BUCKET}" \
        --region "${REGION}" \
        --delete "file://${delete_file}" >/dev/null
      rm -f "${delete_file}"
    else
      rm -f "${delete_file}"
      break
    fi
  done
}

case "${ACTION}" in
  create)
    if bucket_exists; then
      log "Reusing existing bucket ${BUCKET} (owned by this account)."
    else
      log "Creating private bucket ${BUCKET} in ${REGION}..."
      if [[ "${REGION}" == "us-east-1" ]]; then
        aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}" >/dev/null
      else
        aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}" \
          --create-bucket-configuration "LocationConstraint=${REGION}" >/dev/null
      fi
      aws s3api wait bucket-exists --bucket "${BUCKET}" --region "${REGION}"
    fi
    # Same tags provider default_tags would apply (bucket is not a provider resource).
    aws s3api put-bucket-tagging --bucket "${BUCKET}" --region "${REGION}" \
      --tagging "TagSet=[{Key=Name,Value=${BUCKET}},{Key=Project,Value=CSE363},{Key=ManagedBy,Value=terraform},{Key=Role,Value=storage}]"
    log "Bucket ${BUCKET} ready."
    ;;
  destroy)
    if ! bucket_exists; then
      log "Bucket ${BUCKET} not found; nothing to delete."
      exit 0
    fi
    if [[ "${FORCE_DESTROY}" == "true" ]]; then
      log "Deleting all object versions and delete markers in ${BUCKET}..."
      delete_all "Versions"
      delete_all "DeleteMarkers"
    fi
    log "Deleting bucket ${BUCKET}..."
    aws s3api delete-bucket --bucket "${BUCKET}" --region "${REGION}"
    aws s3api wait bucket-not-exists --bucket "${BUCKET}" --region "${REGION}"
    log "Deleted bucket ${BUCKET}."
    ;;
  *)
    die "unknown action '${ACTION}' (expected create or destroy)."
    ;;
esac
