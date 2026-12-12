#!/usr/bin/env bash
set -Eeuo pipefail

# #25: Run as ec2-user on Amazon Linux 2023. See infra/README.md for both topologies.
repo_url="https://github.com/AIU-SoftWave/UniCircle.git"
checkout="$HOME/unicircle"
branch=main
role=single
env_file=""
db_ip=""
offline=false
data_mount=/mnt/db-data
compose_release=v2.39.4

usage() {
  cat <<'EOF'
Usage: ec2-bootstrap.sh [--role single|app|db] [--branch BRANCH]
                        [--checkout PATH] [--env-file PATH] [--db-ip PRIVATE_IPV4]
                        [--offline]

Defaults: single, main, ~/unicircle, and CHECKOUT/.env (mode 600 or 400).
For app, --db-ip is the private DB EC2 IPv4. For db, use this host's
private IPv4. The db and single roles require the dedicated /mnt/db-data mount.
--offline is for db with a preloaded Docker image and an existing checkout.
EOF
}

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
trap 'die "Bootstrap failed near line $LINENO (exit $?). See the preceding command output."' ERR

while (( $# )); do
  case "$1" in
    --role|--branch|--checkout|--env-file|--db-ip)
      (( $# >= 2 )) && [[ -n "$2" && "$2" != --* ]] || die "$1 requires a value."
      case "$1" in
        --role) role="$2" ;;
        --branch) branch="$2" ;;
        --checkout) checkout="$2" ;;
        --env-file) env_file="$2" ;;
        --db-ip) db_ip="$2" ;;
      esac
      shift 2 ;;
    --offline) offline=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "Unknown option: $1. See --help." ;;
  esac
done

is_private_ipv4() {
  local first second third fourth
  [[ "$1" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
  IFS=. read -r first second third fourth <<< "$1"
  (( 10#$first <= 255 && 10#$second <= 255 && 10#$third <= 255 && 10#$fourth <= 255 )) || return 1
  (( 10#$first == 10 || (10#$first == 172 && 10#$second >= 16 && 10#$second <= 31) ||
     (10#$first == 192 && 10#$second == 168) ))
}

case "$role" in
  single) [[ -z "$db_ip" ]] || die "--db-ip applies to app and db only." ;;
  app|db) is_private_ipv4 "$db_ip" || die "--role $role requires a private IPv4 via --db-ip." ;;
  *) die "Invalid role: $role." ;;
esac
[[ "$offline" == false || "$role" == db ]] || die "--offline requires --role db."
(( EUID != 0 )) || die "Run as ec2-user with sudo, not as root."
# shellcheck disable=SC1091
source /etc/os-release
[[ "${ID:-}" == amzn && "${VERSION_ID:-}" == 2023 ]] || die "This script targets Amazon Linux 2023."
exec 9>"$HOME/.unicircle-bootstrap.lock"
flock --nonblock 9 || die "Another UniCircle bootstrap is running on this host."
checkout="$(realpath -m -- "$checkout")"
env_file="$(realpath -m -- "${env_file:-$checkout/.env}")"
[[ -f "$env_file" && -r "$env_file" ]] || die "Prepare a private env file first, or pass --env-file."
case "$(stat -c '%a' -- "$env_file")" in
  400|600) ;;
  *) die "Set mode 600 or 400 on the env file." ;;
esac

if [[ "$role" == db ]]; then
  ip -4 -o addr show scope global | awk '{sub(/\/.*/, "", $4); print $4}' | grep -Fx -- "$db_ip" >/dev/null ||
    die "The DB bind address must be assigned to this host."
fi
if [[ "$role" != app ]]; then
  findmnt --fstab --mountpoint "$data_mount" >/dev/null ||
    die "Configure the dedicated EBS mount in /etc/fstab first (Issue #22)."
  if ! mountpoint -q -- "$data_mount"; then
    sudo mount -- "$data_mount"
    mountpoint -q -- "$data_mount" || die "Failed to mount the dedicated EBS volume."
  fi
fi

if ! command -v git >/dev/null || ! command -v docker >/dev/null; then
  [[ "$offline" == false ]] || die "Preinstall Git and Docker Engine on the private DB host."
  sudo dnf install -y docker git
fi

if ! sudo docker compose version >/dev/null 2>&1; then
  [[ "$offline" == false ]] || die "Preinstall the Docker Compose plugin on the private DB host."
  case "$(uname -m)" in
    x86_64) compose_sha=7af95166a730b87e172d4fc9aefea8725d3c6c7327d59149267b452114ddb7d4 ;;
    aarch64) compose_sha=49082844b87f03cdcd5f5bbef1ba8c9c897b7a2dfb80cea18d61ec8ca6117e0c ;;
    *) die "Unsupported CPU architecture for Docker Compose." ;;
  esac
  compose_asset="$(mktemp)"
  trap 'rm -f -- "$compose_asset"' EXIT
  curl -fsSL --retry 3 --max-time 120 \
    "https://github.com/docker/compose/releases/download/$compose_release/docker-compose-linux-$(uname -m)" \
    -o "$compose_asset"
  printf '%s  %s\n' "$compose_sha" "$compose_asset" | sha256sum --check --status ||
    die "Compose download failed SHA-256 verification."
  sudo install -Dm755 -- "$compose_asset" /usr/local/lib/docker/cli-plugins/docker-compose
fi

if [[ "$branch" == -* ]] || ! git check-ref-format "refs/heads/$branch"; then
  die "Invalid Git branch."
fi
if [[ -e "$checkout/.git" ]]; then
  [[ "$(git -C "$checkout" symbolic-ref --quiet --short HEAD)" == "$branch" ]] ||
    die "The checkout must already be on branch $branch."
  [[ -z "$(git -C "$checkout" status --porcelain)" ]] || die "The checkout has local changes."
  if [[ "$offline" == false ]]; then
    [[ "$(git -C "$checkout" remote get-url origin)" == "$repo_url" ]] || die "Unexpected origin in checkout."
    git -C "$checkout" fetch --no-tags origin "refs/heads/$branch"
    git -C "$checkout" merge --ff-only FETCH_HEAD
    [[ "$(git -C "$checkout" rev-parse HEAD)" == "$(git -C "$checkout" rev-parse FETCH_HEAD)" ]] ||
      die "Checkout is ahead of origin/$branch. Use a clean deployment checkout."
  fi
else
  [[ "$offline" == false ]] || die "Prepare the Git checkout before running offline."
  git clone --branch "$branch" --single-branch -- "$repo_url" "$checkout"
fi

compose_files=(-f "$checkout/compose.yaml")
case "$role" in
  single) compose_files+=(-f "$checkout/infra/compose.ebs.yaml") ;;
  app) compose_files+=(-f "$checkout/infra/compose.app-ec2.yaml") ;;
  db) compose_files+=(-f "$checkout/infra/compose.ebs.yaml" -f "$checkout/infra/compose.db-ec2.yaml") ;;
esac
# Keep the API on loopback for an SSH tunnel or a host reverse proxy.
compose=(sudo env APP_BIND_IP=127.0.0.1 "EC2_DB_IP=$db_ip"
  docker compose --env-file "$env_file" "${compose_files[@]}")
"${compose[@]}" config --quiet

if [[ "$role" != app ]]; then
  # Keep the DB from starting against the root filesystem after an EC2 restart.
  [[ ! -L "$data_mount/postgres" ]] || die "The PostgreSQL data directory must not be a symlink."
  if [[ ! -d "$data_mount/postgres" ]]; then
    sudo install -d -m 0700 -- "$data_mount/postgres"
  fi
  sudo install -d -m 0755 /etc/systemd/system/docker.service.d
  sudo tee /etc/systemd/system/docker.service.d/unicircle-ebs.conf >/dev/null <<EOF
[Unit]
RequiresMountsFor=$data_mount
ConditionPathIsMountPoint=$data_mount
EOF
  sudo systemctl daemon-reload
fi
sudo systemctl enable --now docker
[[ "$role" == app ]] || mountpoint -q -- "$data_mount" || die "The EBS mount disappeared before startup."

up_args=(up --detach --wait --wait-timeout 180)
if [[ "$role" == db ]]; then
  if [[ "$offline" == true ]]; then
    sudo docker image inspect postgres:16-alpine >/dev/null || die "Preload postgres:16-alpine."
    up_args+=(--pull never)
  fi
else
  up_args+=(--build)
fi
if ! "${compose[@]}" "${up_args[@]}"; then
  "${compose[@]}" ps --all
  die "Compose failed to start. Inspect the service logs on the instance."
fi
"${compose[@]}" ps
if [[ "$role" != db ]]; then
  port="$("${compose[@]}" port api 8080)"
  curl --fail --silent --show-error --max-time 5 "http://$port/health/ready"
  printf '\n'
fi
