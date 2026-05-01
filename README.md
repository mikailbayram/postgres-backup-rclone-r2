# postgres-backup-rclone-r2

Tiny Docker image that takes a daily `pg_dump`, gzips it, and pushes it to a
Cloudflare R2 bucket via [rclone](https://rclone.org/) — which has
first-class R2 support, no AWS-SDK quirks.

Built because every off-the-shelf "postgres backup to S3" image we tried
either hit AWS SDK / R2 compatibility issues (signing, integrity checksums,
addressing-style) or wasn't maintained anymore.

## What it does

1. Reads Postgres + R2 creds from env vars on container start
2. Renders an `rclone.conf` for the R2 backend
3. busybox `crond` runs `backup.sh` on a schedule (default 03:00 UTC)
4. `backup.sh`: `pg_dump --format=custom | gzip | rclone rcat r2:bucket/prefix/<timestamp>.dump.gz`
5. After upload, prunes objects in the prefix older than `BACKUP_KEEP_DAYS`

Single dump per day. No incremental, no WAL shipping — logical custom-format
dump, simple to restore with `pg_restore`.

## Env vars

| Var | Required | Default | Description |
|---|---|---|---|
| `POSTGRES_HOST` | yes | — | Host or IP, reachable from this container |
| `POSTGRES_DATABASE` | yes | — | DB to dump |
| `POSTGRES_USER` | yes | — | Connecting user |
| `POSTGRES_PASSWORD` | yes | — | Password for the user |
| `S3_ACCESS_KEY_ID` | yes | — | R2 token access key |
| `S3_SECRET_ACCESS_KEY` | yes | — | R2 token secret |
| `S3_ENDPOINT` | yes | — | `https://<account>.r2.cloudflarestorage.com` |
| `S3_BUCKET` | yes | — | R2 bucket name (must match the token's scope exactly) |
| `S3_PREFIX` | no | `backups/postgres` | Object key prefix |
| `BACKUP_KEEP_DAYS` | no | `30` | Prune objects older than this |

## Schedule

Default crontab (in the image) runs at **03:00 UTC** daily. To change the
schedule, mount your own crontab over `/etc/crontabs/root`:

```yaml
files:
  - my-crontab:/etc/crontabs/root
```

## Run a backup right now

The image's entrypoint allows passing a one-shot command:

```bash
docker exec <container> sh /usr/local/bin/backup.sh
```

## Restoring

Download the latest dump and run it through `pg_restore`:

```bash
rclone copy r2:my-bucket/backups/postgres/latest.dump.gz .
gunzip latest.dump.gz
pg_restore --clean --create -h ... -U ... -d postgres latest.dump
```

Or use the [restore drill script](../infra/scripts/restore-postgres.sh) that
runs against a scratch local Postgres.

## Image

- Base: `postgres:16-alpine` (matches our prod major)
- Adds: `rclone`, `tini`
- Layers: ~10 MB on top of the postgres-alpine base
- Pushed as `ghcr.io/mikailbayram/linkifunnel-postgres-backup:1`

## Why rclone over awscli

- rclone's R2 backend (`provider = Cloudflare`) is purpose-built for R2 — no
  AWS-SDK signature/checksum behavior changes can break it.
- Smaller dependency footprint than awscli v2 (single static binary).
- Cleaner CLI for filesystem-style ops (`rclone delete --min-age` for prune).

## Build + push

```bash
docker build -t ghcr.io/mikailbayram/linkifunnel-postgres-backup:1 .
docker push ghcr.io/mikailbayram/linkifunnel-postgres-backup:1
```
