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
seafile_env_path="$unit_dir/seafile.env"
zilean_pgdata_dir=/mnt/hdd1/zilean/pgdata
backup_root=/mnt/hdd2/Backups/media-server
seafile_root=/mnt/hdd1/seafile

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
install -d -m 0755 "$seafile_root"/{shared,mariadb,backups}
install -d -m 0700 "$backup_root"/{backrest/{data,config,cache},source,repository}
install -m 0644 "$repo_dir"/quadlets/*.container "$unit_dir/"
install -m 0644 "$repo_dir"/quadlets/*.network "$unit_dir/"
install -m 0644 "$repo_dir"/quadlets/homepage/*.yaml /mnt/hdd1/homepage/config/
install -m 0644 "$repo_dir"/systemd/zilean-db-backup.{service,timer} "$user_unit_dir/"
install -m 0644 "$repo_dir"/systemd/seafile-db-backup.{service,timer} "$user_unit_dir/"
chmod 0755 "$repo_dir/scripts/backup-zilean-db.sh"
chmod 0755 "$repo_dir/scripts/backup-seafile.sh"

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

if [[ ! -e "$seafile_env_path" ]]; then
  if [[ -n "$(find "$seafile_root/mariadb" "$seafile_root/shared" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
    printf 'Existing Seafile data found but %s is missing; restore the backed-up env file before reinstalling.\n' "$seafile_env_path" >&2
    exit 1
  fi
  if ! command -v openssl >/dev/null 2>&1; then
    printf 'openssl is required to generate Seafile credentials.\n' >&2
    exit 1
  fi
  seafile_db_root_password="$(openssl rand -hex 32)"
  seafile_db_password="$(openssl rand -hex 32)"
  seafile_admin_password="$(openssl rand -hex 24)"
  seafile_jwt_key="$(openssl rand -hex 32)"
  (umask 077; cat > "$seafile_env_path" <<EOF
MYSQL_ROOT_PASSWORD=$seafile_db_root_password
MARIADB_AUTO_UPGRADE=1
INIT_SEAFILE_MYSQL_ROOT_PASSWORD=$seafile_db_root_password
SEAFILE_MYSQL_DB_HOST=seafile-mariadb
SEAFILE_MYSQL_DB_USER=seafile
SEAFILE_MYSQL_DB_PASSWORD=$seafile_db_password
SEAFILE_MYSQL_DB_CCNET_DB_NAME=ccnet_db
SEAFILE_MYSQL_DB_SEAFILE_DB_NAME=seafile_db
SEAFILE_MYSQL_DB_SEAHUB_DB_NAME=seahub_db
SEAFILE_SERVER_HOSTNAME=192.168.1.35:8095
SEAFILE_SERVER_PROTOCOL=http
TIME_ZONE=Europe/Paris
CACHE_PROVIDER=redis
REDIS_HOST=seafile-redis
REDIS_PORT=6379
REDIS_PASSWORD=
INIT_SEAFILE_ADMIN_EMAIL=admin@local.lan
INIT_SEAFILE_ADMIN_PASSWORD=$seafile_admin_password
JWT_PRIVATE_KEY=$seafile_jwt_key
ENABLE_SEADOC=false
ENABLE_NOTIFICATION_SERVER=false
ENABLE_SEAFILE_AI=false
ENABLE_FACE_RECOGNITION=false
EOF
  )
else
  chmod 0600 "$seafile_env_path"
fi

if [[ -z "$(find "$seafile_root/mariadb" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
  podman unshare chown 999:999 "$seafile_root/mariadb"
fi

systemctl --user daemon-reload
systemctl --user enable --now zilean-db-backup.timer seafile-db-backup.timer
systemctl --user restart plex.service
for service in sonarr radarr prowlarr lidarr flaresolverr rdtclient seerr autobrr homepage zilean-postgres zilean beszel backrest seafile-mariadb seafile-redis seafile; do
  systemctl --user start "$service.service"
done

printf 'Installed Quadlets in %s\n' "$unit_dir"
printf 'Private environment: %s\n' "$env_path"
printf 'Private environment: %s\n' "$arr_env_path"
printf 'Private environment: %s\n' "$rdt_env_path"
printf 'Private environment: %s\n' "$seerr_env_path"
printf 'Private environment: %s\n' "$autobrr_env_path"
printf 'Private environment: %s\n' "$zilean_env_path"
printf 'Private environment: %s\n' "$seafile_env_path"
printf 'Open Seafile http://192.168.1.35:8095, Plex http://192.168.1.35:32400/web, Homepage http://192.168.1.35:3000, Beszel http://192.168.1.35:8090, and Backrest http://192.168.1.35:9898 from your LAN.\n'

if [[ "$(loginctl show-user "$USER" -p Linger --value 2>/dev/null || true)" != yes ]]; then
  printf 'For start-at-boot, run: sudo loginctl enable-linger %q\n' "$USER"
fi
