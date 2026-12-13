# Plex and Arr server Quadlets

Rootless Podman Quadlet configuration for the media server.
Homepage provides a LAN dashboard for Plex, Sonarr, Radarr, Prowlarr, Lidarr,
rdt-client, Seerr, and Autobrr. Its service availability indicators update
automatically; the dashboard links are configured in `quadlets/homepage/services.yaml`.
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

Edit the relevant `quadlets/*.container` file if the new host uses different
paths or IP.

## Install or reinstall

Requirements: Fedora or another systemd Linux host, rootless Podman with Quadlet
support, and the media directories above (or adjusted paths in the Quadlet).

1. Clone this repository on the media server.
2. Review and edit the Quadlet paths, bind IP, and `quadlets/servarr.env.example`.
3. Run `./scripts/install.sh` as the account that should own Plex.
4. Open the LAN web UIs: Plex `:32400/web`, Sonarr `:8989`, Radarr `:7878`,
   Prowlarr `:9696`, Lidarr `:8686`, Zilean API `:8181`, rdt-client `:6500`, Seerr `:5055`, Autobrr `:7474`, and Homepage `:3000`.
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

Run `sudo ./scripts/open-firewall-lan.sh` to allow the ten service ports from
`192.168.1.0/24` only. Edit its source CIDR and zone first if your LAN differs.

For startup at boot and after logout, enable lingering for the service account:

```sh
sudo loginctl enable-linger "$USER"
```

## Environment and security notes

The install script generates the Zilean/PostgreSQL database password into
`~/.config/containers/systemd/zilean.env` with mode `0600`; the same file is
used by both containers. Back it up securely for reinstalls. Arr API keys,
Plex claim tokens, and the Real-Debrid token remain in their respective app
settings under `/mnt/hdd1/*/config`.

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
