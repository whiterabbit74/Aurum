#!/bin/bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
START_TS="$(date +%s)"
LOG_FILE="${LOG_FILE:-$SCRIPT_DIR/deploy.log}"
: > "$LOG_FILE"

timestamp() { date +"%Y-%m-%d %H:%M:%S"; }
log() { local message="$1"; printf '[%s] %s\n' "$(timestamp)" "$message" | tee -a "$LOG_FILE"; }
fail() { local message="$1"; log "❌ $message"; exit 1; }
require_cmd() { local cmd="$1"; command -v "$cmd" >/dev/null 2>&1 || fail "Command not found: $cmd"; }
on_error() { local exit_code="$1"; local line_no="$2"; log "❌ Script failed at line $line_no (exit code: $exit_code)."; log "📄 Log: $LOG_FILE"; exit "$exit_code"; }
finish() { local exit_code="$?"; local elapsed="$(( $(date +%s) - START_TS ))"; [[ "$exit_code" -eq 0 ]] && log "✅ Done in ${elapsed}s." || log "❌ Failed after ${elapsed}s."; }

trap 'on_error $? $LINENO' ERR
trap finish EXIT

REMOTE="${DEPLOY_REMOTE:-macdiff}"
REMOTE_DIR="${DEPLOY_REMOTE_DIR:-/home/ubuntu/aurum}"
PLATFORM="${DEPLOY_PLATFORM:-linux/amd64}"
BACKUP_RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-30}"
IMAGE_TAG="${AURUM_IMAGE_TAG:-$(git -C "$REPO_ROOT" rev-parse --short HEAD)}"
BACKEND_IMAGE="aurum-backend:$IMAGE_TAG"
WEB_IMAGE="aurum-web:$IMAGE_TAG"
DEPLOY_BASE_PATH="${AURUM_BASE_PATH:-/moneysjdnfksdjn/}"
DEPLOY_API_BASE="${AURUM_API_BASE:-${DEPLOY_BASE_PATH}api}"

require_cmd docker
require_cmd git
require_cmd ssh
require_cmd scp
cd "$REPO_ROOT"

ensure_clean_tree() { [[ -z "$(git status --porcelain)" ]] || fail "Git tree is not clean; commit changes before deploy."; }

build_images() {
    docker info >/dev/null 2>&1 || fail "Docker Desktop/Engine is not running on this Mac. Start it and retry."
    log "Building $PLATFORM images locally: $IMAGE_TAG"
    docker buildx build --platform "$PLATFORM" --tag "$BACKEND_IMAGE" --file backend/Dockerfile --load backend >>"$LOG_FILE" 2>&1
    docker buildx build --platform "$PLATFORM" --tag "$WEB_IMAGE" --file frontend/Dockerfile \
        --build-arg "VITE_BASE_PATH=$DEPLOY_BASE_PATH" \
        --build-arg "VITE_API_BASE=$DEPLOY_API_BASE" \
        --load frontend >>"$LOG_FILE" 2>&1
}

backup_remote() {
    log "Creating PostgreSQL backup on $REMOTE"
    ssh "$REMOTE" "REMOTE_DIR='$REMOTE_DIR' RETENTION='$BACKUP_RETENTION_DAYS' bash -s" <<'REMOTE_BACKUP'
set -Eeuo pipefail
cd "$REMOTE_DIR"
test -f .env || { echo "Missing $REMOTE_DIR/.env" >&2; exit 1; }
mkdir -p backups
backup_path="backups/aurum-$(date -u +%Y%m%dT%H%M%SZ).dump"
docker compose exec -T db sh -c 'pg_dump -Fc -U "$POSTGRES_USER" -d "$POSTGRES_DB"' > "$backup_path"
test -s "$backup_path"
find backups -type f \( -name '*.dump' -o -name '*.pgdump' \) -mtime +"$RETENTION" -delete
printf 'backup=%s size=%s\n' "$backup_path" "$(du -h "$backup_path" | awk '{print $1}')"
REMOTE_BACKUP
}

send_images() {
    log "Sending prebuilt images to $REMOTE"
    docker save "$BACKEND_IMAGE" "$WEB_IMAGE" | ssh "$REMOTE" 'docker load' >>"$LOG_FILE" 2>&1
}

deploy_remote() {
    log "Updating compose definition without remote build"
    scp docker-compose.yml "$REMOTE:$REMOTE_DIR/docker-compose.yml" >>"$LOG_FILE" 2>&1
    ssh "$REMOTE" "REMOTE_DIR='$REMOTE_DIR' BACKEND_IMAGE='$BACKEND_IMAGE' WEB_IMAGE='$WEB_IMAGE' bash -s" <<'REMOTE_DEPLOY'
set -Eeuo pipefail
cd "$REMOTE_DIR"
test -f .env || { echo "Missing $REMOTE_DIR/.env" >&2; exit 1; }
for entry in "AURUM_BACKEND_IMAGE=$BACKEND_IMAGE" "AURUM_WEB_IMAGE=$WEB_IMAGE"; do
    key="${entry%%=*}"
    grep -q "^${key}=" .env && sed -i "s#^${key}=.*#${entry}#" .env || printf '%s\n' "$entry" >> .env
done
AURUM_BACKEND_IMAGE="$BACKEND_IMAGE" AURUM_WEB_IMAGE="$WEB_IMAGE" docker compose config --quiet
AURUM_BACKEND_IMAGE="$BACKEND_IMAGE" AURUM_WEB_IMAGE="$WEB_IMAGE" docker compose up -d --no-build
for _ in $(seq 1 30); do
    if AURUM_BACKEND_IMAGE="$BACKEND_IMAGE" AURUM_WEB_IMAGE="$WEB_IMAGE" docker compose exec -T backend curl -fsS http://127.0.0.1:8000/api/health >/dev/null 2>&1; then
        docker compose ps
        exit 0
    fi
    sleep 2
done
docker compose ps
docker compose logs --tail=80 backend web >&2
exit 1
REMOTE_DEPLOY
}

case "${1:-deploy}" in
    backup) backup_remote ;;
    deploy)
        ensure_clean_tree
        build_images
        backup_remote
        send_images
        deploy_remote
        log "Live URL: https://mktorder.com/moneysjdnfksdjn/"
        ;;
    *) fail "Usage: $0 [deploy|backup]" ;;
esac
