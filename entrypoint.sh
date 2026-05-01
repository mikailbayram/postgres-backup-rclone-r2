#!/bin/sh
# Set up rclone config from env vars, then either run a one-shot command
# (for `kamal accessory exec`) or busybox cron in the foreground (default).

set -eu

mkdir -p /root/.config/rclone
cat > /root/.config/rclone/rclone.conf <<EOF
[r2]
type = s3
provider = Cloudflare
access_key_id = ${S3_ACCESS_KEY_ID}
secret_access_key = ${S3_SECRET_ACCESS_KEY}
endpoint = ${S3_ENDPOINT}
region = auto
EOF
chmod 600 /root/.config/rclone/rclone.conf

# Cron jobs run in a fresh env, so persist the variables backup.sh needs.
{
  echo "export POSTGRES_HOST='${POSTGRES_HOST}'"
  echo "export POSTGRES_USER='${POSTGRES_USER}'"
  echo "export POSTGRES_DATABASE='${POSTGRES_DATABASE}'"
  echo "export POSTGRES_PASSWORD='${POSTGRES_PASSWORD}'"
  echo "export S3_BUCKET='${S3_BUCKET}'"
  echo "export S3_PREFIX='${S3_PREFIX:-backups/postgres}'"
  echo "export BACKUP_KEEP_DAYS='${BACKUP_KEEP_DAYS:-30}'"
} > /etc/backup.env
chmod 600 /etc/backup.env

if [ "$#" -gt 0 ]; then
  exec "$@"
fi

# Drop a friendly first-launch line so kamal accessory logs has something
echo "[entrypoint] starting cron with schedule: $(cat /etc/crontabs/root)"
exec crond -f -l 8
