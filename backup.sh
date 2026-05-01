#!/bin/sh
# Dump Postgres, gzip, stream straight to R2 via rclone.
# Then prune objects older than BACKUP_KEEP_DAYS days.

set -eu

# Cron-launched runs inherit a clean env; load what entrypoint persisted.
if [ -f /etc/backup.env ]; then
  . /etc/backup.env
fi

TIMESTAMP=$(date -u +%Y%m%dT%H%M%SZ)
KEY="${S3_PREFIX}/${POSTGRES_DATABASE}-${TIMESTAMP}.dump.gz"
TARGET="r2:${S3_BUCKET}/${KEY}"

echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] dump → ${TARGET}"

PGPASSWORD="${POSTGRES_PASSWORD}" pg_dump \
  -h "${POSTGRES_HOST}" \
  -U "${POSTGRES_USER}" \
  -d "${POSTGRES_DATABASE}" \
  --format=custom \
  --no-owner --no-privileges \
  | gzip \
  | rclone rcat --s3-no-check-bucket "${TARGET}"

echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] uploaded"

if [ -n "${BACKUP_KEEP_DAYS:-}" ] && [ "${BACKUP_KEEP_DAYS}" -gt 0 ]; then
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] pruning objects older than ${BACKUP_KEEP_DAYS}d"
  rclone delete --min-age "${BACKUP_KEEP_DAYS}d" \
    "r2:${S3_BUCKET}/${S3_PREFIX}/" || true
fi

echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] done"
