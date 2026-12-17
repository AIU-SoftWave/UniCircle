#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — T5 EBS Snapshot & Restore Drill (R4 Recovery)
# Owner: Role 3 Identity & Storage (@Slim-Hady) / Role 2 Compute (@Omaral-Mukhtar)
# Issue: #58
#
# Creates a tagged snapshot of the dedicated EBS data volume, restores it to a
# new gp3 volume in the same Availability Zone, attaches it to the DB-bearing
# host as /dev/sdg, and prints the host-side read-only integrity commands.
# `verify` runs those checks over SSH; `cleanup` removes the drill resources.
#
# Safety invariants:
#   - Only resources tagged Project=${PROJECT_TAG} (default CSE363) are touched.
#   - The original data volume (Name=unicircle-db-data) is only read/snapshotted.
#   - No resource from another project (for example aspirra) is ever modified.
#
# Usage:
#   infra/ops/ebs_snapshot_restore.sh create
#   infra/ops/ebs_snapshot_restore.sh verify
#   infra/ops/ebs_snapshot_restore.sh cleanup
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${INFRA_DIR}/config.env"
STATE_FILE="${INFRA_DIR}/state.env"

DATA_VOLUME_NAME="unicircle-db-data"
SNAPSHOT_NAME="unicircle-t5-snapshot"
RESTORE_VOLUME_NAME="unicircle-t5-restore"
RESTORE_DEVICE="${T5_RESTORE_DEVICE:-/dev/sdg}"
RESTORE_MOUNT="${T5_RESTORE_MOUNT:-/mnt/t5-restore}"
SNAPSHOT_TIMEOUT_SECONDS="${T5_SNAPSHOT_TIMEOUT_SECONDS:-1800}"
VOLUME_TIMEOUT_SECONDS="${T5_VOLUME_TIMEOUT_SECONDS:-900}"
ATTACH_TIMEOUT_SECONDS="${T5_ATTACH_TIMEOUT_SECONDS:-600}"

usage() {
  cat <<'EOF'
Usage:
  infra/ops/ebs_snapshot_restore.sh <command>

Commands:
  create    Snapshot the tagged data volume, restore a gp3 volume in the same
            AZ, attach it to the DB-bearing host as /dev/sdg, and print the
            read-only integrity commands for the operator.
  verify    SSH into the DB-bearing host (through the app bastion in 2-ec2
            mode) and run the read-only mount + checksum/file-count checks.
  cleanup   Detach and delete the restore volume, delete the snapshot, and
            clear T5_VOLUME_ID / T5_SNAPSHOT_ID from infra/state.env.
            Idempotent and safe to re-run.

Options:
  -h, --help  Show this help text (works without AWS credentials).

Environment overrides:
  T5_RESTORE_DEVICE            Guest attach device (default: /dev/sdg)
  T5_RESTORE_MOUNT             Mount point used by verify (default: /mnt/t5-restore)
  T5_SNAPSHOT_TIMEOUT_SECONDS  Snapshot wait bound (default: 1800)
  T5_VOLUME_TIMEOUT_SECONDS    Volume wait bound (default: 900)
  T5_ATTACH_TIMEOUT_SECONDS    Attach wait bound (default: 600)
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

clear_state_var() {
  local key="$1"
  local tmp_file
  if [[ ! -f "${STATE_FILE}" ]]; then
    return 0
  fi
  tmp_file="$(mktemp)"
  grep -v "^${key}=" "${STATE_FILE}" > "${tmp_file}" || true
  mv "${tmp_file}" "${STATE_FILE}"
  chmod 600 "${STATE_FILE}"
}

require_aws() {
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
}

volume_project_tag() {
  # shellcheck disable=SC2016
  aws ec2 describe-volumes \
    --region "${AWS_REGION}" \
    --filters "Name=volume-id,Values=$1" \
    --query 'Volumes[0].Tags[?Key==`Project`]|[0].Value' --output text
}

volume_name_tag() {
  # shellcheck disable=SC2016
  aws ec2 describe-volumes \
    --region "${AWS_REGION}" \
    --filters "Name=volume-id,Values=$1" \
    --query 'Volumes[0].Tags[?Key==`Name`]|[0].Value' --output text
}

find_data_volume() {
  local volume_id=""
  if [[ -n "${EBS_DATA_VOLUME_ID:-}" && "${EBS_DATA_VOLUME_ID}" != "None" ]]; then
    volume_id="${EBS_DATA_VOLUME_ID}"
  else
    volume_id="$(aws ec2 describe-volumes \
      --region "${AWS_REGION}" \
      --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=${DATA_VOLUME_NAME}" \
      --query 'Volumes[0].VolumeId' --output text)"
  fi
  if [[ -z "${volume_id}" || "${volume_id}" == "None" ]]; then
    die "No EBS data volume tagged Project=${PROJECT_TAG} and Name=${DATA_VOLUME_NAME} in ${AWS_REGION}. Run infra/storage/provision_storage.sh first."
  fi
  local project_tag
  project_tag="$(volume_project_tag "${volume_id}")"
  if [[ "${project_tag}" != "${PROJECT_TAG}" ]]; then
    die "Refusing to touch volume ${volume_id}: Project tag is '${project_tag}', expected '${PROJECT_TAG}'."
  fi
  printf '%s' "${volume_id}"
}

resolve_db_host() {
  local volume_id="$1"
  local instance_id=""
  local instance_state=""
  local project_tag=""
  local az=""

  instance_id="$(aws ec2 describe-volumes \
    --region "${AWS_REGION}" \
    --volume-ids "${volume_id}" \
    --query 'Volumes[0].Attachments[0].InstanceId' --output text)"
  if [[ -z "${instance_id}" || "${instance_id}" == "None" ]]; then
    if [[ "${DEPLOY_MODE:-2-ec2}" == "2-ec2" ]]; then
      instance_id="${DB_INSTANCE_ID:-}"
    else
      instance_id="${APP_INSTANCE_ID:-}"
    fi
  fi
  if [[ -z "${instance_id}" || "${instance_id}" == "None" ]]; then
    die "Could not resolve the DB-bearing instance. Attach the data volume or re-run infra/ec2/provision_ec2.sh."
  fi

  # shellcheck disable=SC2016
  project_tag="$(aws ec2 describe-instances \
    --region "${AWS_REGION}" \
    --instance-ids "${instance_id}" \
    --query 'Reservations[0].Instances[0].Tags[?Key==`Project`]|[0].Value' --output text)"
  if [[ "${project_tag}" != "${PROJECT_TAG}" ]]; then
    die "Refusing to attach to ${instance_id}: Project tag is '${project_tag}', expected '${PROJECT_TAG}'."
  fi

  instance_state="$(aws ec2 describe-instances \
    --region "${AWS_REGION}" \
    --instance-ids "${instance_id}" \
    --query 'Reservations[0].Instances[0].State.Name' --output text)"
  if [[ "${instance_state}" != "running" ]]; then
    die "DB-bearing instance ${instance_id} is '${instance_state}', not running. Start it: ./infra/ec2/manage_instances.sh start"
  fi

  az="$(aws ec2 describe-instances \
    --region "${AWS_REGION}" \
    --instance-ids "${instance_id}" \
    --query 'Reservations[0].Instances[0].Placement.AvailabilityZone' --output text)"
  if [[ -z "${az}" || "${az}" == "None" ]]; then
    die "Could not resolve the Availability Zone for ${instance_id}."
  fi

  printf '%s %s' "${instance_id}" "${az}"
}

find_t5_volumes() {
  aws ec2 describe-volumes \
    --region "${AWS_REGION}" \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=${RESTORE_VOLUME_NAME}" \
    --query 'Volumes[].VolumeId' --output text
}

find_t5_snapshots() {
  aws ec2 describe-snapshots \
    --region "${AWS_REGION}" \
    --owner-ids self \
    --filters "Name=tag:Project,Values=${PROJECT_TAG}" "Name=tag:Name,Values=${SNAPSHOT_NAME}" \
    --query 'Snapshots[].SnapshotId' --output text
}

print_host_commands() {
  local jump_line=""
  if [[ "${DEPLOY_MODE:-2-ec2}" == "2-ec2" ]]; then
    # shellcheck disable=SC2016
    jump_line='ssh -i "$KEY_PATH" -J "ec2-user@$APP_PUBLIC_IP" "ec2-user@$DB_PRIVATE_IP"'
  else
    # shellcheck disable=SC2016
    jump_line='ssh -i "$KEY_PATH" "ec2-user@$APP_PUBLIC_IP"'
  fi

  cat <<EOF

Host-side read-only integrity checks (run after: source infra/state.env)
  1. Open a shell on the DB-bearing host:
     ${jump_line}
  2. Resolve the restored guest device (EBS NVMe serial = volume ID without dashes):
     sudo lsblk -dno NAME,SERIAL | grep -i "$(printf '%s' "${T5_VOLUME_ID}" | tr -d '-')"
  3. Mount the restored data read-only without journal replay:
     sudo mkdir -p "${RESTORE_MOUNT}"
     sudo mount -o ro,noload /dev/<guest-device> "${RESTORE_MOUNT}"
  4. Compare a sentinel file and the file count against the live data:
     sudo sha256sum "${RESTORE_MOUNT}/postgres/PG_VERSION" /mnt/db-data/postgres/PG_VERSION
     echo "restored=\$(sudo find "${RESTORE_MOUNT}/postgres" -type f | wc -l) live=\$(sudo find /mnt/db-data/postgres -type f | wc -l)"
  5. Unmount:
     sudo umount "${RESTORE_MOUNT}"
  Or run all of the above automatically: $(basename "$0") verify

EOF
}

create_exit_trap() {
  local rc=$?
  if [[ "${CREATE_OK:-false}" == "true" ]]; then
    return 0
  fi
  printf '\nERROR: T5 create failed (exit %s).\n' "${rc}" >&2
  if [[ -n "${T5_VOLUME_ID:-}" ]]; then
    printf '  Leftover restore volume: %s (may still be attached to %s)\n' "${T5_VOLUME_ID}" "${INSTANCE_ID:-<unknown>}" >&2
  fi
  if [[ -n "${T5_SNAPSHOT_ID:-}" ]]; then
    printf '  Leftover snapshot: %s\n' "${T5_SNAPSHOT_ID}" >&2
  fi
  if [[ -z "${T5_VOLUME_ID:-}" && -z "${T5_SNAPSHOT_ID:-}" ]]; then
    printf '  No T5 resources were created before the failure.\n' >&2
  fi
  printf '  Clean up with: %s cleanup\n' "$0" >&2
}

create_drill() {
  require_aws

  CREATE_OK="false"
  T5_VOLUME_ID=""
  T5_SNAPSHOT_ID=""
  INSTANCE_ID=""
  trap create_exit_trap EXIT

  local volume_id
  volume_id="$(find_data_volume)"
  local az
  read -r INSTANCE_ID az <<< "$(resolve_db_host "${volume_id}")"
  log "Data volume ${volume_id} on DB-bearing host ${INSTANCE_ID} (${az})."

  local existing_volumes
  local existing_snapshots
  existing_volumes="$(find_t5_volumes)"
  existing_snapshots="$(find_t5_snapshots)"
  if [[ ( -n "${existing_volumes}" && "${existing_volumes}" != "None" ) || ( -n "${existing_snapshots}" && "${existing_snapshots}" != "None" ) ]]; then
    die "Existing T5 drill resources found (volumes: ${existing_volumes:-none}; snapshots: ${existing_snapshots:-none}). Run '$0 cleanup' first."
  fi

  local snapshot_start
  local snapshot_end
  snapshot_start="$(date +%s)"
  log "Creating snapshot of ${volume_id} tagged Name=${SNAPSHOT_NAME}, Purpose=t5-drill..."
  T5_SNAPSHOT_ID="$(aws ec2 create-snapshot \
    --region "${AWS_REGION}" \
    --volume-id "${volume_id}" \
    --description "CSE363 T5 snapshot drill $(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --tag-specifications "ResourceType=snapshot,Tags=[{Key=Name,Value=${SNAPSHOT_NAME}},{Key=Project,Value=${PROJECT_TAG}},{Key=Purpose,Value=t5-drill},{Key=ManagedBy,Value=cli}]" \
    --query 'SnapshotId' --output text)"
  save_state_var "T5_SNAPSHOT_ID" "${T5_SNAPSHOT_ID}"
  log "Created snapshot ${T5_SNAPSHOT_ID}; waiting up to ${SNAPSHOT_TIMEOUT_SECONDS}s for completion..."
  timeout "${SNAPSHOT_TIMEOUT_SECONDS}" aws ec2 wait snapshot-completed \
    --region "${AWS_REGION}" \
    --snapshot-ids "${T5_SNAPSHOT_ID}" \
    || die "Snapshot ${T5_SNAPSHOT_ID} did not complete within ${SNAPSHOT_TIMEOUT_SECONDS}s."
  snapshot_end="$(date +%s)"
  log "[measured] snapshot create + wait: $((snapshot_end - snapshot_start))s"

  local volume_start
  local volume_end
  volume_start="$(date +%s)"
  log "Creating gp3 restore volume from ${T5_SNAPSHOT_ID} in ${az}..."
  T5_VOLUME_ID="$(aws ec2 create-volume \
    --region "${AWS_REGION}" \
    --snapshot-id "${T5_SNAPSHOT_ID}" \
    --availability-zone "${az}" \
    --volume-type gp3 \
    --tag-specifications "ResourceType=volume,Tags=[{Key=Name,Value=${RESTORE_VOLUME_NAME}},{Key=Project,Value=${PROJECT_TAG}},{Key=Purpose,Value=t5-drill},{Key=ManagedBy,Value=cli}]" \
    --query 'VolumeId' --output text)"
  save_state_var "T5_VOLUME_ID" "${T5_VOLUME_ID}"
  log "Created restore volume ${T5_VOLUME_ID}; waiting up to ${VOLUME_TIMEOUT_SECONDS}s for availability..."
  timeout "${VOLUME_TIMEOUT_SECONDS}" aws ec2 wait volume-available \
    --region "${AWS_REGION}" \
    --volume-ids "${T5_VOLUME_ID}" \
    || die "Restore volume ${T5_VOLUME_ID} did not become available within ${VOLUME_TIMEOUT_SECONDS}s."
  volume_end="$(date +%s)"
  log "[measured] restore volume create + available: $((volume_end - volume_start))s"

  log "Attaching ${T5_VOLUME_ID} to ${INSTANCE_ID} as ${RESTORE_DEVICE}..."
  aws ec2 attach-volume \
    --region "${AWS_REGION}" \
    --volume-id "${T5_VOLUME_ID}" \
    --instance-id "${INSTANCE_ID}" \
    --device "${RESTORE_DEVICE}" >/dev/null
  timeout "${ATTACH_TIMEOUT_SECONDS}" aws ec2 wait volume-in-use \
    --region "${AWS_REGION}" \
    --volume-ids "${T5_VOLUME_ID}" \
    || die "Restore volume ${T5_VOLUME_ID} did not reach state 'in-use' within ${ATTACH_TIMEOUT_SECONDS}s."

  CREATE_OK="true"
  log "T5 drill resources ready."
  cat <<EOF

T5 drill state (saved to infra/state.env):
  T5_SNAPSHOT_ID = ${T5_SNAPSHOT_ID}
  T5_VOLUME_ID   = ${T5_VOLUME_ID} (attached to ${INSTANCE_ID} as ${RESTORE_DEVICE})
EOF
  print_host_commands
  log "After capturing evidence, run: $0 cleanup"
}

verify_drill() {
  require_aws

  local volume_id="${T5_VOLUME_ID:-}"
  if [[ -z "${volume_id}" || "${volume_id}" == "None" ]]; then
    volume_id="$(find_t5_volumes | tr '\t' '\n' | head -n 1)"
  fi
  if [[ -z "${volume_id}" || "${volume_id}" == "None" ]]; then
    die "No T5 restore volume found. Run '$0 create' first."
  fi
  if [[ ! "${volume_id}" =~ ^vol-[0-9a-f]+$ ]]; then
    die "Unexpected volume ID '${volume_id}'. Refusing to use it."
  fi
  if [[ ! "${RESTORE_MOUNT}" =~ ^/[A-Za-z0-9._/-]+$ ]]; then
    die "T5_RESTORE_MOUNT '${RESTORE_MOUNT}' must be an absolute path without shell metacharacters."
  fi
  local project_tag
  project_tag="$(volume_project_tag "${volume_id}")"
  if [[ "${project_tag}" != "${PROJECT_TAG}" ]]; then
    die "Refusing to verify volume ${volume_id}: Project tag is '${project_tag}'."
  fi

  KEY_PATH="${KEY_PATH:-}"
  if [[ -z "${KEY_PATH}" || "${KEY_PATH}" == *"<"* ]]; then
    die "Set KEY_PATH to the local SSH private key path in ${CONFIG_FILE} or the environment (never commit the key)."
  fi
  if [[ ! -f "${KEY_PATH}" ]]; then
    die "KEY_PATH '${KEY_PATH}' does not exist. Point it at your Learner Lab key pair file."
  fi

  local known_hosts_file
  known_hosts_file="$(mktemp)"
  local -a ssh_opts=(
    -i "${KEY_PATH}"
    -o BatchMode=yes
    -o IdentitiesOnly=yes
    -o StrictHostKeyChecking=accept-new
    -o "UserKnownHostsFile=${known_hosts_file}"
    -o ConnectTimeout=8
    -o LogLevel=ERROR
  )
  local target=""
  if [[ "${DEPLOY_MODE:-2-ec2}" == "2-ec2" ]]; then
    if [[ -z "${APP_PUBLIC_IP:-}" || -z "${DB_PRIVATE_IP:-}" ]]; then
      rm -f "${known_hosts_file}"
      die "APP_PUBLIC_IP and DB_PRIVATE_IP are missing from infra/state.env. Re-run infra/ec2/manage_instances.sh start."
    fi
    local proxy_cmd="ssh -i ${KEY_PATH} -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=${known_hosts_file} -o ConnectTimeout=8 -o LogLevel=ERROR -W %h:%p ec2-user@${APP_PUBLIC_IP}"
    ssh_opts+=(-o "ProxyCommand=${proxy_cmd}")
    target="ec2-user@${DB_PRIVATE_IP}"
  else
    if [[ -z "${APP_PUBLIC_IP:-}" ]]; then
      rm -f "${known_hosts_file}"
      die "APP_PUBLIC_IP is missing from infra/state.env. Re-run infra/ec2/manage_instances.sh start."
    fi
    target="ec2-user@${APP_PUBLIC_IP}"
  fi

  log "Running read-only integrity checks for ${volume_id} on the DB-bearing host..."
  local rc=0
  # shellcheck disable=SC2029
  ssh "${ssh_opts[@]}" "${target}" "bash -s '${volume_id}' '${RESTORE_MOUNT}'" <<'REMOTE' || rc=$?
set -euo pipefail
VOLUME_ID="$1"
MOUNT_POINT="$2"
SERIAL="$(printf '%s' "${VOLUME_ID}" | tr -d '-')"
DEVICE="$(lsblk -dno NAME,SERIAL | awk -v serial="${SERIAL}" 'index($2, serial) > 0 { print "/dev/" $1; exit }')"
if [[ -z "${DEVICE}" ]]; then
  echo "ERROR: restored volume ${VOLUME_ID} is not visible on this host (is it attached?)." >&2
  exit 1
fi
sudo mkdir -p "${MOUNT_POINT}"
sudo mount -o ro,noload "${DEVICE}" "${MOUNT_POINT}"
unmount_restore() {
  sudo umount "${MOUNT_POINT}" 2>/dev/null || true
}
trap unmount_restore EXIT
if ! sudo test -f "${MOUNT_POINT}/postgres/PG_VERSION"; then
  echo "ERROR: ${MOUNT_POINT}/postgres/PG_VERSION not found; the restored volume is not a PostgreSQL data directory." >&2
  exit 1
fi
echo "restored_device=${DEVICE}"
echo "restored_PG_VERSION=$(sudo cat "${MOUNT_POINT}/postgres/PG_VERSION")"
echo "live_PG_VERSION=$(sudo cat /mnt/db-data/postgres/PG_VERSION)"
echo "restored_file_count=$(sudo find "${MOUNT_POINT}/postgres" -type f | wc -l)"
echo "live_file_count=$(sudo find /mnt/db-data/postgres -type f | wc -l)"
sudo sha256sum "${MOUNT_POINT}/postgres/PG_VERSION" /mnt/db-data/postgres/PG_VERSION
if sudo test -f "${MOUNT_POINT}/t5-sentinel.txt" || sudo test -f /mnt/db-data/t5-sentinel.txt; then
  if ! sudo test -f "${MOUNT_POINT}/t5-sentinel.txt" || ! sudo test -f /mnt/db-data/t5-sentinel.txt; then
    echo "ERROR: t5-sentinel.txt exists on only one mount (restored vs live)." >&2
    exit 1
  fi
  sudo sha256sum "${MOUNT_POINT}/t5-sentinel.txt" /mnt/db-data/t5-sentinel.txt
  RESTORED_SENTINEL_SHA="$(sudo sha256sum "${MOUNT_POINT}/t5-sentinel.txt" | awk '{print $1}')"
  LIVE_SENTINEL_SHA="$(sudo sha256sum /mnt/db-data/t5-sentinel.txt | awk '{print $1}')"
  if [[ "${RESTORED_SENTINEL_SHA}" != "${LIVE_SENTINEL_SHA}" ]]; then
    echo "ERROR: t5-sentinel.txt SHA-256 mismatch (restored=${RESTORED_SENTINEL_SHA}, live=${LIVE_SENTINEL_SHA})." >&2
    exit 1
  fi
  echo "t5_sentinel_sha256_match=YES (${RESTORED_SENTINEL_SHA})"
fi
REMOTE
  rm -f "${known_hosts_file}"
  if [[ "${rc}" -ne 0 ]]; then
    exit "${rc}"
  fi
  log "Verify complete. Confirm the PG_VERSION (and t5-sentinel.txt, if present) checksums match and file counts are consistent."
}

cleanup_drill() {
  require_aws

  local removed="false"
  local -a volumes=()
  local -a snapshots=()
  local ids=""

  ids="$(find_t5_volumes)"
  if [[ -n "${ids}" && "${ids}" != "None" ]]; then
    read -r -a volumes <<< "${ids}"
  fi
  if [[ -n "${T5_VOLUME_ID:-}" && "${T5_VOLUME_ID}" != "None" ]]; then
    local known="false"
    local existing=""
    for existing in "${volumes[@]}"; do
      if [[ "${existing}" == "${T5_VOLUME_ID}" ]]; then
        known="true"
      fi
    done
    if [[ "${known}" != "true" ]]; then
      volumes+=("${T5_VOLUME_ID}")
    fi
  fi

  if [[ "${#volumes[@]}" -eq 0 ]]; then
    log "No T5 restore volumes found."
  else
    local volume_id=""
    for volume_id in "${volumes[@]}"; do
      local project_tag=""
      local volume_name=""
      local attached=""
      local volume_state=""
      project_tag="$(volume_project_tag "${volume_id}")"
      if [[ "${project_tag}" != "${PROJECT_TAG}" ]]; then
        log "Skipping volume ${volume_id}: Project tag is '${project_tag}', not '${PROJECT_TAG}'."
        continue
      fi
      volume_name="$(volume_name_tag "${volume_id}")"
      if [[ "${volume_name}" == "${DATA_VOLUME_NAME}" || "${volume_id}" == "${EBS_DATA_VOLUME_ID:-}" ]]; then
        log "Refusing to delete the original data volume ${volume_id}."
        continue
      fi

      attached="$(aws ec2 describe-volumes \
        --region "${AWS_REGION}" \
        --volume-ids "${volume_id}" \
        --query 'Volumes[0].Attachments[0].InstanceId' --output text)"
      if [[ -n "${attached}" && "${attached}" != "None" ]]; then
        log "Detaching ${volume_id} from ${attached}..."
        aws ec2 detach-volume --region "${AWS_REGION}" --volume-id "${volume_id}" >/dev/null
      fi

      volume_state="$(aws ec2 describe-volumes \
        --region "${AWS_REGION}" \
        --volume-ids "${volume_id}" \
        --query 'Volumes[0].State' --output text)"
      if [[ "${volume_state}" != "available" ]]; then
        log "Waiting up to ${VOLUME_TIMEOUT_SECONDS}s for ${volume_id} to become available..."
        timeout "${VOLUME_TIMEOUT_SECONDS}" aws ec2 wait volume-available \
          --region "${AWS_REGION}" \
          --volume-ids "${volume_id}" \
          || die "Volume ${volume_id} did not become available within ${VOLUME_TIMEOUT_SECONDS}s. Re-run '$0 cleanup'."
      fi

      log "Deleting restore volume ${volume_id}..."
      aws ec2 delete-volume --region "${AWS_REGION}" --volume-id "${volume_id}"
      removed="true"
    done
  fi

  ids="$(find_t5_snapshots)"
  if [[ -n "${ids}" && "${ids}" != "None" ]]; then
    read -r -a snapshots <<< "${ids}"
  fi
  if [[ -n "${T5_SNAPSHOT_ID:-}" && "${T5_SNAPSHOT_ID}" != "None" ]]; then
    local snap_known="false"
    local existing_snap=""
    for existing_snap in "${snapshots[@]}"; do
      if [[ "${existing_snap}" == "${T5_SNAPSHOT_ID}" ]]; then
        snap_known="true"
      fi
    done
    if [[ "${snap_known}" != "true" ]]; then
      snapshots+=("${T5_SNAPSHOT_ID}")
    fi
  fi

  if [[ "${#snapshots[@]}" -eq 0 ]]; then
    log "No T5 snapshots found."
  else
    local snapshot_id=""
    for snapshot_id in "${snapshots[@]}"; do
      local snap_tag=""
      # shellcheck disable=SC2016
      snap_tag="$(aws ec2 describe-snapshots \
        --region "${AWS_REGION}" \
        --owner-ids self \
        --filters "Name=snapshot-id,Values=${snapshot_id}" \
        --query 'Snapshots[0].Tags[?Key==`Project`]|[0].Value' --output text)"
      if [[ "${snap_tag}" != "${PROJECT_TAG}" ]]; then
        log "Skipping snapshot ${snapshot_id}: Project tag is '${snap_tag}', not '${PROJECT_TAG}'."
        continue
      fi
      log "Deleting snapshot ${snapshot_id}..."
      aws ec2 delete-snapshot --region "${AWS_REGION}" --snapshot-id "${snapshot_id}"
      removed="true"
    done
  fi

  clear_state_var "T5_VOLUME_ID"
  clear_state_var "T5_SNAPSHOT_ID"

  if [[ "${removed}" == "true" ]]; then
    log "T5 cleanup complete; state keys cleared."
  else
    log "Nothing to clean up; T5 resources are already absent."
  fi
}

ACTION=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    create|verify|cleanup)
      ACTION="$1"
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

if [[ -z "${ACTION}" ]]; then
  usage >&2
  exit 1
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
DEPLOY_MODE="${DEPLOY_MODE:-2-ec2}"

case "${ACTION}" in
  create) create_drill ;;
  verify) verify_drill ;;
  cleanup) cleanup_drill ;;
esac
