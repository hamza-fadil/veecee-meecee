#!/usr/bin/env bash
set -euo pipefail

backup_dir=/mnt/hdd1/seafile/backups
container=seafile-mariadb
tmp_file="$backup_dir/.seafile-latest.sql.gz.tmp"
final_file="$backup_dir/seafile-latest.sql.gz"
restart_seafile=no

if ! mountpoint -q /mnt/hdd1; then
  printf '/mnt/hdd1 must be mounted before backing up Seafile.\n' >&2
  exit 1
fi
if systemctl --user is-active --quiet seafile.service; then
  systemctl --user stop seafile.service
  restart_seafile=yes
fi
restart_app() {
  if [[ "$restart_seafile" == yes ]]; then
    systemctl --user start seafile.service
  fi
}
trap 'rm -f "$tmp_file"; restart_app' EXIT

umask 077
mkdir -p "$backup_dir"
podman exec "$container" sh -lc 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mariadb-dump --user=root --all-databases --single-transaction --routines --events' | gzip -c > "$tmp_file"
test -s "$tmp_file"
chmod 0600 "$tmp_file"
mv -f "$tmp_file" "$final_file"
trap - EXIT
restart_app
printf 'Wrote current Seafile database dump: %s\n' "$final_file"
