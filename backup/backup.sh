#!/usr/bin/env bash
# Nightly backup of the app stack: database dump plus uploaded files.
set -euo pipefail

STACK_DIR="/opt/stacks/app"
TARGET="/opt/backups/app"
KEEP_DAYS=14
STAMP="$(date +%F_%H%M)"
OUT="$TARGET/$STAMP"

mkdir -p "$OUT"

# 1. Database dump from inside the container, no database port is exposed
docker compose -f "$STACK_DIR/compose.yaml" exec -T mongo \
  mongodump --archive --gzip > "$OUT/db.archive.gz"

# 2. Uploaded files from the named volume
docker run --rm -v app_uploads:/data:ro -v "$OUT":/out alpine \
  tar czf /out/uploads.tar.gz -C /data .

# 3. Stack definition (the .env file with secrets is not copied here)
cp "$STACK_DIR/compose.yaml" "$OUT/"

# 4. An empty dump counts as a failed backup
test -s "$OUT/db.archive.gz"

# 5. Retention
find "$TARGET" -mindepth 1 -maxdepth 1 -type d -mtime +"$KEEP_DAYS" -exec rm -rf {} +

echo "backup ok: $OUT"
