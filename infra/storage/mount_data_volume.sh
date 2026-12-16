#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# UniCircle — Format & Mount Dedicated EBS Data Volume on the DB-Bearing Host
# Role 3: Identity & Storage (@Slim-Hady)
#
# Runs on the EC2 host as 'ec2-user' (uses sudo when needed). No AWS CLI needed.
# Finds the attached EBS volume by its volume ID through /dev/disk/by-id,
# formats it ext4 only when empty, mounts it at /mnt/db-data, and adds a UUID
# entry to /etc/fstab with 'nofail' so it survives reboots and stop/start.
#
# Usage (on the DB-bearing EC2 host):
#   bash mount_data_volume.sh <vol-id> [mount-point]
# ==============================================================================

MOUNT_POINT="${2:-/mnt/db-data}"
VOLUME_ID="${1:-${EBS_DATA_VOLUME_ID:-}}"
VOLUME_LABEL="unicircle-dbdata"

log() {
  printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

if [[ -z "${VOLUME_ID}" ]]; then
  die "Usage: bash mount_data_volume.sh <vol-id> [mount-point]"
fi
if [[ ! "${VOLUME_ID}" =~ ^vol-[0-9a-zA-Z]+$ ]]; then
  die "Invalid EBS volume ID: ${VOLUME_ID}"
fi
if [[ "${EUID}" -eq 0 ]]; then
  die "Run as ec2-user, not root (the script uses sudo when needed)."
fi
for cmd in sudo blkid findmnt mountpoint lsblk; do
  command -v "${cmd}" >/dev/null 2>&1 || die "Required command not found: ${cmd}"
done

# --- 1. Resolve the Attached Volume to Its Real Block Device ---
# Amazon Linux 2023 on Nitro instances exposes EBS volumes as NVMe devices; the
# stable by-id symlink is built from the volume ID with the dash removed.
BY_ID_DEV="/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_${VOLUME_ID//-/}"
if [[ ! -e "${BY_ID_DEV}" ]]; then
  die "Volume ${VOLUME_ID} is not visible on this host (${BY_ID_DEV} missing). Attach it to this instance and re-run."
fi
REAL_DEV="$(readlink -f "${BY_ID_DEV}")"
if [[ ! -b "${REAL_DEV}" ]]; then
  die "${BY_ID_DEV} does not point to a block device."
fi
log "Resolved ${VOLUME_ID} to block device ${REAL_DEV}"

# --- 2. Format Only If the Volume Is Empty (Idempotent) ---
EXISTING_FS="$(sudo blkid -s TYPE -o value "${REAL_DEV}" 2>/dev/null || true)"
if [[ -n "${EXISTING_FS}" ]]; then
  if [[ "${EXISTING_FS}" != "ext4" ]]; then
    die "Volume ${VOLUME_ID} (${REAL_DEV}) already has filesystem '${EXISTING_FS}', not ext4. Refusing to format."
  fi
  log "Existing ext4 filesystem detected on ${REAL_DEV}; skipping format."
else
  log "No filesystem found on ${REAL_DEV}; formatting as ext4 with 16-char label ${VOLUME_LABEL}..."
  sudo mkfs.ext4 -L "${VOLUME_LABEL}" "${REAL_DEV}"
fi

# --- 3. Mount Point & UUID-Based /etc/fstab Entry (Persistent) ---
if [[ -d "${MOUNT_POINT}" ]] && ! mountpoint -q -- "${MOUNT_POINT}"; then
  if [[ -n "$(sudo ls -A "${MOUNT_POINT}")" ]]; then
    die "Mount point ${MOUNT_POINT} exists, is not mounted, and is not empty. Refusing to hide its files."
  fi
fi
sudo mkdir -p "${MOUNT_POINT}"

VOLUME_UUID="$(sudo blkid -s UUID -o value "${REAL_DEV}")"
if [[ -z "${VOLUME_UUID}" ]]; then
  die "Could not read filesystem UUID from ${REAL_DEV}."
fi

if sudo grep -qE "^UUID=${VOLUME_UUID}[[:space:]]+${MOUNT_POINT}[[:space:]]" /etc/fstab; then
  log "UUID ${VOLUME_UUID} is already present in /etc/fstab for ${MOUNT_POINT}."
elif sudo grep -q "^UUID=${VOLUME_UUID}[[:space:]]" /etc/fstab; then
  die "UUID ${VOLUME_UUID} is already in /etc/fstab but not for ${MOUNT_POINT}. Inspect /etc/fstab before re-running."
elif sudo grep -qE "[[:space:]]${MOUNT_POINT}[[:space:]]" /etc/fstab; then
  die "A different /etc/fstab entry already targets ${MOUNT_POINT}. Inspect /etc/fstab before re-running."
else
  FSTAB_LINE="UUID=${VOLUME_UUID} ${MOUNT_POINT} ext4 defaults,nofail,x-systemd.device-timeout=10 0 2"
  log "Adding persistent /etc/fstab entry: ${FSTAB_LINE}"
  printf '%s\n' "${FSTAB_LINE}" | sudo tee -a /etc/fstab >/dev/null
fi

# --- 4. Mount Now (If Needed) and Verify ---
if ! mountpoint -q -- "${MOUNT_POINT}"; then
  sudo systemctl daemon-reload
  log "Mounting ${MOUNT_POINT}..."
  sudo mount -- "${MOUNT_POINT}"
fi

findmnt --fstab --mountpoint "${MOUNT_POINT}" >/dev/null \
  || die "${MOUNT_POINT} is missing from /etc/fstab after write."
findmnt "${MOUNT_POINT}" >/dev/null \
  || die "${MOUNT_POINT} is not mounted."

log "Mount verified. Volume ${VOLUME_ID} (UUID ${VOLUME_UUID}) is mounted at ${MOUNT_POINT}."
lsblk -f "${REAL_DEV}"
df -hT "${MOUNT_POINT}"
printf 'NOTE: The database bootstrap (infra/scripts/ec2-bootstrap.sh) creates %s/postgres itself with mode 0700; do not pre-create it.\n' "${MOUNT_POINT}"
