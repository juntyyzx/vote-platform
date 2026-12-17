#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="/srv/backups/vote"
KEEP=7

if [[ ! -d "$BACKUP_DIR" ]]; then
  exit 0
fi

mapfile -t DIRS < <(
  find "$BACKUP_DIR" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' \
    | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{6}$' \
    | sort -r
)

if (( ${#DIRS[@]} > KEEP )); then
  for old in "${DIRS[@]:KEEP}"; do
    rm -rf "${BACKUP_DIR:?}/${old}"
  done
fi
