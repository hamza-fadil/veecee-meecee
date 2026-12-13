#!/usr/bin/env bash
set -euo pipefail

backup_dir=/mnt/hdd1/zilean/backups
container=zilean-postgres
tmp_file="$backup_dir/.zilean.dump.tmp"
final_file="$backup_dir/zilean-latest.dump"

if ! mountpoint -q /mnt/hdd1; then
  printf '/mnt/hdd1 must be mounted before backing up Zilean PostgreSQL.\n' >&2
  exit 1
fi
if ! podman container exists "$container"; then
  printf 'PostgreSQL container %s is not present.\n' "$container" >&2
  exit 1
fi

umask 077
mkdir -p "$backup_dir"
trap 'rm -f "$tmp_file"' EXIT
podman exec "$container" sh -lc 'PGPASSWORD="$POSTGRES_PASSWORD" pg_dump --no-password --format=custom --username="$POSTGRES_USER" --dbname="$POSTGRES_DB"' > "$tmp_file"
test -s "$tmp_file"
chmod 0600 "$tmp_file"
mv -f "$tmp_file" "$final_file"
trap - EXIT
printf 'Wrote current PostgreSQL dump: %s\n' "$final_file"
