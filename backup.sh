#!/usr/bin/env bash
# PennyVoice database backup. Run from the repo directory on the Pi.
# Keeps the newest 14 dumps in ~/pennyvoice-backups/.
set -euo pipefail
cd "$(dirname "$0")"
BACKUP_DIR="$HOME/pennyvoice-backups"
mkdir -p "$BACKUP_DIR"
if docker ps >/dev/null 2>&1; then DOCKER="docker"; else DOCKER="sudo docker"; fi
STAMP="$(date +%Y%m%d-%H%M)"
OUT="$BACKUP_DIR/pennyvoice-$STAMP.sql.gz"
$DOCKER compose -f compose.prod.yaml exec -T postgres \
  pg_dump -U pennyvoice pennyvoice | gzip > "$OUT"
echo "Backup written: $OUT ($(du -h "$OUT" | cut -f1))"
ls -t "$BACKUP_DIR"/pennyvoice-*.sql.gz | tail -n +15 | xargs -r rm --
