# Plex and Arr server Quadlets

Rootless Podman Quadlet configuration for the media server.
Homepage provides a LAN dashboard for Plex, Sonarr, Radarr, Prowlarr, Lidarr,
rdt-client, Seerr, and Autobrr. Its service availability indicators update
automatically; the dashboard links are configured in `quadlets/homepage/services.yaml`.
Beszel provides system/container monitoring, and Backrest manages encrypted
Restic backups of service configuration on `/mnt/hdd2`.
FlareSolverr is available to Prowlarr over the private Podman network. The app
containers share a private network and a common download path.

## Current layout

| Host path | Container path | Use |
| --- | --- | --- |
| `/mnt/hdd1/movies` | `/movies` | Movies |
| `/mnt/hdd1/tv` | `/tv` | TV |
| `/mnt/hdd1/anime` | `/anime` | Anime (Plex and Sonarr) |
| `/mnt/hdd1/music` | `/music` | Music |
| `/mnt/hdd1/plex/config` | `/config` | Plex database and settings |
| `/mnt/hdd1/sonarr/config` | `/config` | Sonarr database and settings |
| `/mnt/hdd1/radarr/config` | `/config` | Radarr database and settings |
| `/mnt/hdd1/prowlarr/config` | `/config` | Prowlarr database and settings |
| `/mnt/hdd1/lidarr/config` | `/config` | Lidarr database and settings |
| `/mnt/hdd1/homepage/config` | `/app/config` | Homepage dashboard configuration |
| `/mnt/hdd1/zilean/data` | `/app/data` | Zilean data |
| `/mnt/hdd1/zilean/pgdata` | `/var/lib/postgresql/data` | Zilean PostgreSQL database |
| `/mnt/hdd1/rdtclient/config` | `/data/db` | rdt-client database and settings |
| `/mnt/hdd1/downloads/rdt` | `/data/downloads` | Shared rdt-client/Arr downloads |
| `/mnt/hdd1/seerr/config` | `/app/config` | Seerr database and settings |
| `/mnt/hdd1/autobrr/config` | `/config` | Autobrr database and settings |
| `/mnt/hdd1/beszel/data` | `/beszel_data` | Beszel monitoring history |
| `/mnt/hdd1/seafile/shared` | `/shared` | Seafile libraries and server data |
| `/mnt/hdd1/seafile/mariadb` | `/var/lib/mysql` | Seafile MariaDB database |
| `/mnt/hdd1/seafile/backups` | Backrest source | Daily Seafile SQL dump |
| `/mnt/hdd2/Backups/media-server/repository` | Restic repository | Encrypted server configuration backup |

Edit the relevant `quadlets/*.container` file if the new host uses different
paths or IP.

## Install or reinstall

Requirements: Fedora or another systemd Linux host, rootless Podman with Quadlet
support, and the media directories above (or adjusted paths in the Quadlet).

1. Clone this repository on the media server.
2. Review and edit the Quadlet paths, bind IP, and `quadlets/servarr.env.example`.
3. Run `./scripts/install.sh` as the account that should own Plex.
4. Open the LAN web UIs: Plex `:32400/web`, Sonarr `:8989`, Radarr `:7878`,
   Prowlarr `:9696`, Lidarr `:8686`, Zilean API `:8181`, rdt-client `:6500`, Seerr `:5055`, Autobrr `:7474`, Homepage `:3000`, Beszel `:8090`, Backrest `:9898`, and Seafile `:8095`.
5. In Seerr, sign in with Plex and connect Sonarr/Radarr using container
   addresses `http://sonarr:8989` and `http://radarr:7878`. Use the Plex
   container address `http://plex:32400`.
6. In rdt-client, set its first-login username/password, add the Real-Debrid API
   token, and set both **Download path** and **Mapped path** to
   `/data/downloads`.
7. In Sonarr and Radarr, add a qBittorrent download client pointing at host
   `rdtclient`, port `6500`, using the rdt-client login. Use category `sonarr`
   for Sonarr and `radarr` for Radarr. Both apps see downloads at
   `/data/downloads`.
8. In Prowlarr, add Sonarr at `http://sonarr:8989` and Radarr at
   `http://radarr:7878`, using each app's API key. Add only indexers/sources
   that are authorized to distribute the material you request.
9. Add root folders `/tv` and `/anime` in Sonarr, `/movies` in Radarr, and `/music` in Lidarr. In Autobrr, finish
   its account setup and add only authorized announce sources and actions.
   In Plex, claim the server and add the libraries using the paths in the
   table. Leave Plex
   **Settings → Server → Remote Access** disabled.

In **Settings → General → Host**, set Allowed Hosts so each Arr app accepts
its LAN address and its private-network name:

| App | Allowed Hosts |
| --- | --- |
| Sonarr | `192.168.1.35,localhost,127.0.0.1,sonarr` |
| Radarr | `192.168.1.35,localhost,127.0.0.1,radarr` |
| Prowlarr | `192.168.1.35,localhost,127.0.0.1,prowlarr` |

The install script copies the environment examples to the Quadlet user
configuration directory only if private files do not already exist. Those
private files are ignored by Git. It then reloads the user systemd manager and
starts the generated services.

Prowlarr indexers and automatic searches are configured in its UI. Add only
sources that explicitly allow downloading the files you request.

Open Seafile at `http://192.168.1.35:8095` and sign in as
`admin@local.lan`. The installer generates the initial password in the
private `~/.config/containers/systemd/seafile.env` file. Install a Seafile
desktop sync or Drive client on each computer and use that same server URL.
The [official download page](https://www.seafile.com/en/download/) has Windows,
macOS, and Linux clients. This instance uses HTTP on the trusted LAN only; do
not port-forward it to the internet.

Run `sudo ./scripts/open-firewall-lan.sh` to allow the service ports from
`192.168.1.0/24` only. Edit its source CIDR and zone first if your LAN differs.
The rule includes Plex's UDP GDM discovery ports (32410, 32412–32414), limited
to that LAN subnet.

For startup at boot and after logout, enable lingering for the service account:

```sh
sudo loginctl enable-linger "$USER"
```

## Environment and security notes

The install script generates the Zilean/PostgreSQL database password into
`~/.config/containers/systemd/zilean.env` with mode `0600`; the same file is
used by both containers. Back it up securely for reinstalls. Arr API keys,
Plex claim tokens, and the Real-Debrid token remain in their respective app
settings under `/mnt/hdd1/*/config`. Seafile's generated database, JWT, and
initial admin credentials are in `~/.config/containers/systemd/seafile.env`
with mode `0600`; save a secure copy for recovery. To print only the initial
admin password locally, run `grep '^INIT_SEAFILE_ADMIN_PASSWORD=' ~/.config/containers/systemd/seafile.env`.

The Arr containers use `UserNS=keep-id`, so their UID/GID 1000 maps to the
unprivileged host account. rdt-client runs as container UID/GID 0 with the
default rootless user namespace because its init script needs root inside the
container; that maps to the unprivileged host account and does not grant host
root privileges.

The current host needs `SecurityLabelDisable=true` because SELinux could not
relabel one of the existing media files for a rootless container. Plex's media
folders are read-only; Sonarr and Radarr have write access to their own library
folders to import authorized media. Keep this setting only if the new host has
the same SELinux and filesystem constraints; otherwise prefer normal SELinux
labeling for stronger container isolation.

## Backups and monitoring

Backrest is bound to the LAN address on port 9898. It receives the selected
configuration and data directories as read-only mounts under `/source`; media
files are excluded. In Backrest, create a local repository at
`/repository`, set a strong repository password, and create a daily plan for
`/source`. Store the repository password in a private password manager. Do not
lose it: Restic cannot restore an encrypted repository without it. The
installer creates the repository directory but initializes the encrypted
repository only after you enter a password.

The installer enables a daily user-systemd timer for Zilean PostgreSQL. It
replaces `/mnt/hdd1/zilean/backups/zilean-latest.dump` atomically and keeps it
mode `0600`; Backrest reads it through `/source/zilean-db-dumps`. Run the
backup once immediately with `systemctl --user start zilean-db-backup.service`,
then verify the timer with `systemctl --user list-timers zilean-db-backup.timer`.
Only the latest SQL dump is kept in the source directory; Backrest retains the
historical snapshots according to its plan. Configure a retention/forget
policy in Backrest to prune older snapshots. The Beszel Hub history and private
Quadlet environment files are not included in this backup source; keep a
separate secure copy of the environment files needed to reinstall. Seafile's
file store is mounted under `/source/seafile-data`, and its database is
dumped daily to `/source/seafile-db-dumps`; the dump job briefly stops Seafile
for a consistent database export. Both are included when the `/source` plan
runs.

Beszel is available on port 8090. Create its admin account, then use **Add
System** and follow the UI instructions to pair a binary agent. Install the
agent using the [official agent installation guide](https://beszel.dev/guide/agent-installation)
and keep its base systemd service's `HUB_URL`, `KEY`, and `TOKEN` private. Do
not put those generated values in this repository. For rootless Podman
container metrics and SMART data, copy
`examples/beszel-agent.override.conf.example` to
`/etc/systemd/system/beszel-agent.service.d/override.conf`:

```sh
sudo install -D -m 0644 examples/beszel-agent.override.conf.example \
  /etc/systemd/system/beszel-agent.service.d/override.conf
```

Edit that file for the target account, Podman socket UID, and actual disk paths
and types (`SMART_DEVICES` and `DeviceAllow`). Then reload systemd and restart
the agent:

```sh
sudo systemctl daemon-reload
sudo systemctl restart beszel-agent
```

The override runs the binary agent as the account that owns Podman's socket,
sets `DOCKER_HOST`, adds the `disk` supplementary group, grants `smartctl`'s
required capabilities, and allows access to only the listed block devices.
The disk group and `CAP_SYS_RAWIO`/`CAP_SYS_ADMIN` are powerful; keep this
agent and its host permissions limited to trusted monitoring. Find actual
device names and types with `lsblk -d -o NAME,MODEL,TRAN` and `smartctl --scan`.
USB bridges may need a type such as `sat`; not every bridge passes SMART data
through.

Verify the applied settings with
`systemctl show beszel-agent -p User -p SupplementaryGroups -p AmbientCapabilities -p DeviceAllow`
and inspect agent errors with `journalctl -u beszel-agent -n 50 --no-pager`.
Avoid including the full systemd environment in shared logs or screenshots; its
base service contains the pairing token.

Plex Quick Sync uses the host Intel `/dev/dri/renderD128` device. On this
Fedora host, install `libva-intel-media-driver` and `libva-utils`, and ensure
the account running rootless Podman has render-device access. Plex hardware
transcoding also requires Plex Pass.

Plex runs on the private Podman bridge with TCP 32400 published on the host.
The Quadlet sets `ADVERTISE_IP=http://192.168.1.35:32400/` so Plex clients
receive the reachable LAN address instead of a container-only address. Update
that value whenever the server LAN IP changes. The UDP GDM ports are also
published for local discovery. Keep the Shield on the same trusted LAN; guest
Wi-Fi or client isolation can block direct access even when the server is
advertising the right address. Plex's official bridge example uses this
advertisement setting and the GDM UDP ports.

On this Fedora server, finish Quick Sync setup with:

```sh
sudo dnf install -y libva-intel-media-driver libva-utils
sudo usermod -aG render hfadil
```

Then log out/in (or reboot) so the new group applies, restart Plex with
`systemctl --user restart plex.service`, and enable hardware acceleration in
Plex **Settings → Transcoder**. Quick Sync is passed through at
`/dev/dri/renderD128`. The Intel media driver is installed on this host.

Allow the new dashboards through the LAN-only firewall rules with:

```sh
sudo ./scripts/open-firewall-lan.sh
```

The script now includes ports 8090 (Beszel), 8095 (Seafile), and 9898 (Backrest). Firewall
changes were not applied automatically because sudo requires an interactive
password on this host.

Most Quadlets include an in-container HTTP health check with automatic restart
after repeated failures. PostgreSQL uses `pg_isready`. Beszel's Hub image has
no shell or HTTP probe utility, so it is monitored by the agent connection
rather than an in-container check. Zilean's probe checks that its HTTP server
responds; it does not check the database or application readiness because the
root path currently returns HTTP 404. Health checks run once a minute and
restart a container after three failed checks. Check status with
`podman ps --format "table {{.Names}}\t{{.Status}}"`.
