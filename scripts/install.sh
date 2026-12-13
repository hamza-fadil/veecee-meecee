#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
unit_dir="${XDG_CONFIG_HOME:-$HOME/.config}/containers/systemd"
user_unit_dir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
env_path="$unit_dir/plex.env"
arr_env_path="$unit_dir/servarr.env"
rdt_env_path="$unit_dir/rdtclient.env"
seerr_env_path="$unit_dir/seerr.env"
autobrr_env_path="$unit_dir/autobrr.env"
zilean_env_path="$unit_dir/zilean.env"
zilean_pgdata_dir=/mnt/hdd1/zilean/pgdata
backup_root=/mnt/hdd2/Backups/media-server

if ! mountpoint -q /mnt/hdd1; then
  printf '/mnt/hdd1 must be mounted before installing this stack.\n' >&2
  exit 1
fi

if ! mountpoint -q /mnt/hdd2; then
  printf '/mnt/hdd2 must be mounted before installing backup services.\n' >&2
  exit 1
fi
if [[ -e "$backup_root" ]] && [[ ! -d "$backup_root" ]]; then
  printf '%s exists and is not a directory.\n' "$backup_root" >&2
  exit 1
fi

zilean_pgdata_nonempty=no
if [[ -d "$zilean_pgdata_dir" ]] && [[ -n "$(find "$zilean_pgdata_dir" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
  zilean_pgdata_nonempty=yes
fi

mkdir -p "$unit_dir" "$user_unit_dir"
mkdir -p /mnt/hdd1/{plex,sonarr,radarr,prowlarr,lidarr,rdtclient,seerr,autobrr}/config
mkdir -p /mnt/hdd1/zilean/{data,pgdata,backups}
mkdir -p /mnt/hdd1/homepage/config
mkdir -p /mnt/hdd1/downloads/rdt
mkdir -p /mnt/hdd1/beszel/data
install -d -m 0700 "$backup_root"/{backrest/{data,config,cache},source,repository}
for app in plex sonarr radarr prowlarr lidarr rdtclient seerr autobrr homepage zilean; do
  if [[ -d "/mnt/hdd1/$app/config" ]]; then
    ln -sfn "/mnt/hdd1/$app/config" "$backup_root/source/$app-config"
  fi
done
ln -sfn /mnt/hdd1/homepage/config "$backup_root/source/homepage-config"
ln -sfn /mnt/hdd1/zilean/backups "$backup_root/source/zilean-db-dumps"
install -m 0644 "$repo_dir"/quadlets/*.container "$unit_dir/"
install -m 0644 "$repo_dir"/quadlets/*.network "$unit_dir/"
install -m 0644 "$repo_dir"/quadlets/homepage/*.yaml /mnt/hdd1/homepage/config/
install -m 0644 "$repo_dir"/systemd/zilean-db-backup.{service,timer} "$user_unit_dir/"
chmod 0755 "$repo_dir/scripts/backup-zilean-db.sh"

if [[ ! -e "$env_path" ]]; then
  install -m 0600 "$repo_dir/quadlets/plex.env.example" "$env_path"
else
  chmod 0600 "$env_path"
fi

if [[ ! -e "$arr_env_path" ]]; then
  install -m 0600 "$repo_dir/quadlets/servarr.env.example" "$arr_env_path"
else
  chmod 0600 "$arr_env_path"
fi

if [[ ! -e "$rdt_env_path" ]]; then
  install -m 0600 "$repo_dir/quadlets/rdtclient.env.example" "$rdt_env_path"
else
  chmod 0600 "$rdt_env_path"
fi

if [[ ! -e "$seerr_env_path" ]]; then
  install -m 0600 "$repo_dir/quadlets/seerr.env.example" "$seerr_env_path"
else
  chmod 0600 "$seerr_env_path"
fi

if [[ ! -e "$autobrr_env_path" ]]; then
  install -m 0600 "$repo_dir/quadlets/autobrr.env.example" "$autobrr_env_path"
else
  chmod 0600 "$autobrr_env_path"
fi

if [[ ! -e "$zilean_env_path" ]]; then
  if [[ "$zilean_pgdata_nonempty" == yes ]]; then
    printf 'Existing Zilean database found but %s is missing; restore the backed-up env file before reinstalling.\n' "$zilean_env_path" >&2
    exit 1
  fi
  if ! command -v openssl >/dev/null 2>&1; then
    printf 'openssl is required to generate the Zilean database password.\n' >&2
    exit 1
  fi
  zilean_db_password="$(openssl rand -hex 32)"
  (umask 077; printf 'POSTGRES_USER=zilean\nPOSTGRES_PASSWORD=%s\nPOSTGRES_DB=zilean\nZilean__Database__ConnectionString=Host=zilean-postgres;Port=5432;Database=zilean;Username=zilean;Password=%s\n' "$zilean_db_password" "$zilean_db_password" > "$zilean_env_path")
else
  chmod 0600 "$zilean_env_path"
fi

systemctl --user daemon-reload
systemctl --user enable --now zilean-db-backup.timer
systemctl --user restart plex.service
for service in sonarr radarr prowlarr lidarr flaresolverr rdtclient seerr autobrr homepage zilean-postgres zilean beszel backrest; do
  systemctl --user start "$service.service"
done

printf 'Installed Quadlets in %s\n' "$unit_dir"
printf 'Private environment: %s\n' "$env_path"
printf 'Private environment: %s\n' "$arr_env_path"
printf 'Private environment: %s\n' "$rdt_env_path"
printf 'Private environment: %s\n' "$seerr_env_path"
printf 'Private environment: %s\n' "$autobrr_env_path"
printf 'Private environment: %s\n' "$zilean_env_path"
printf 'Open Plex http://192.168.1.35:32400/web, Homepage http://192.168.1.35:3000, Beszel http://192.168.1.35:8090, and Backrest http://192.168.1.35:9898 from your LAN.\n'

if [[ "$(loginctl show-user "$USER" -p Linger --value 2>/dev/null || true)" != yes ]]; then
  printf 'For start-at-boot, run: sudo loginctl enable-linger %q\n' "$USER"
fi
