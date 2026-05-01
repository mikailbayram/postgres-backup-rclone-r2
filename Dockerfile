# Postgres → R2 backup, scheduled by busybox cron, transferred by rclone.
# rclone has a first-class Cloudflare R2 backend, no AWS SDK quirks.

FROM postgres:16-alpine

RUN apk add --no-cache rclone tini

COPY entrypoint.sh /entrypoint.sh
COPY backup.sh /usr/local/bin/backup.sh
COPY crontab /etc/crontabs/root

RUN chmod +x /entrypoint.sh /usr/local/bin/backup.sh

ENTRYPOINT ["tini", "--", "/entrypoint.sh"]
