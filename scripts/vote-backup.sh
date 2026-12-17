#!/usr/bin/env bash
set -euo pipefail

LOG_FILE="/var/log/vote-backup.log"
COMPOSE_FILE="/opt/vote/compose.yaml"
SSH_KEY="/root/.ssh/id_backup"
REMOTE="vbackup@backup01"
STAMP="$(date +%Y-%m-%d_%H%M%S)"
TMPDIR="$(mktemp -d)"

cleanup() {
  rm -rf "$TMPDIR"
}
trap cleanup EXIT

exec >>"$LOG_FILE" 2>&1

log() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

log "START backup ${STAMP}"

docker compose -f "$COMPOSE_FILE" exec -T db \
  pg_dump -U postgres --clean --if-exists postgres \
  | gzip -c > "${TMPDIR}/db.sql.gz"

if [[ ! -s "${TMPDIR}/db.sql.gz" ]]; then
  log "ERROR: db.sql.gz is empty"
  exit 1
fi

(
  cd "$TMPDIR"
  sha256sum db.sql.gz > SHA256SUMS
)

rsync -az -e "ssh -i ${SSH_KEY}" \
  "${TMPDIR}/" \
  "${REMOTE}:vote/${STAMP}/"

log "DONE backup ${STAMP}"
