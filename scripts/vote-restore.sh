#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <folder|latest>" >&2
  exit 1
fi

TARGET="$1"
COMPOSE_FILE="/opt/vote/compose.yaml"
SSH_KEY="/root/.ssh/id_backup"
REMOTE="vbackup@backup01"
TMPDIR="$(mktemp -d)"

cleanup() {
  rm -rf "$TMPDIR"
}
trap cleanup EXIT

if [[ "$TARGET" == "latest" ]]; then
  FOLDER="$(
    rsync --list-only -e "ssh -i ${SSH_KEY}" "${REMOTE}:vote/" \
      | awk '/^d/ && $NF ~ /^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{6}$/ {print $NF}' \
      | sort \
      | tail -n 1
  )"
  if [[ -z "$FOLDER" ]]; then
    echo "ERROR: No backups found on ${REMOTE}" >&2
    exit 1
  fi
else
  FOLDER="$TARGET"
fi

echo "Restoring from backup: ${FOLDER}"

rsync -az -e "ssh -i ${SSH_KEY}" \
  "${REMOTE}:vote/${FOLDER}/" \
  "${TMPDIR}/"

(
  cd "$TMPDIR"
  sha256sum -c SHA256SUMS
)

docker compose -f "$COMPOSE_FILE" up -d db

for _ in $(seq 1 30); do
  if docker compose -f "$COMPOSE_FILE" exec -T db pg_isready -U postgres >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

docker compose -f "$COMPOSE_FILE" stop worker result

gunzip -c "${TMPDIR}/db.sql.gz" \
  | docker compose -f "$COMPOSE_FILE" exec -T db \
    psql -v ON_ERROR_STOP=1 -U postgres -d postgres

docker compose -f "$COMPOSE_FILE" up -d

echo "Restore completed successfully from ${FOLDER}"
