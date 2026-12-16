# System operations

This page describes behavior configured in the repository. It is not a substitute for verifying the running machine's firewall, mounts, or backups.

## Filesystems and storage dependencies

The generated hardware configuration defines:

- Btrfs for `/`, with `/home` and `/nix` as named subvolumes on the same filesystem.
- A VFAT EFI filesystem at `/boot`.
- No hardware-defined swap device.

The NixOS core module separately configures a 16 GiB swapfile at `/var/lib/swapfile` and enables zswap.

`modules/nixos/storage/workspace.nix` mounts a separate XFS filesystem at `/workspace` by UUID. Nix build directory and sandbox settings, `TMPDIR`/related temporary variables, language/package caches, general AI/ML model caches, and service data all rely on this mount. If it is unavailable, these configured paths are unavailable; verify the mount before diagnosing a build or service failure.

Systemd tmpfiles creates the workspace subdirectories and sets ownership. The rules marked `R` remove the build temporary and Nix sandbox trees when tmpfiles processes them; those paths are scratch space, not persistent service data. Service modules create their own data directories under `/workspace/services`.

## Container architecture

The active self-hosted modules use NixOS OCI containers with Podman. BookOrbit and Miniflux require sops-nix to provision their read-only secret-file mounts before their systemd container units start; see [secrets](secrets.md). A NixOS assertion blocks building the host while the encrypted payload is absent; provision it before evaluation or deployment.

| Service | Image policy | Host mapping | Persistent host data | Dependency/network |
|---|---|---:|---|---|
| BookOrbit | `ghcr.io/bookorbit/bookorbit:latest`, pull newer | `3004:3000` | `/workspace/services/bookorbit/books`, `data/app` | PostgreSQL-compatible pgvector database on a dedicated `bookorbit` Podman network. A systemd oneshot creates the network before the container units. |
| BookOrbit database | `docker.io/pgvector/pgvector:pg16`, pull newer | No host port declared | `/workspace/services/bookorbit/data/postgres` | Used by BookOrbit on the dedicated network. |
| Miniflux | `docker.io/miniflux/miniflux:latest`, pull newer | `3003:8080` | None declared for the app container | Depends on PostgreSQL container through the default Podman network; Podman DNS is enabled. |
| Miniflux database | `docker.io/postgres:18` | No host port declared | `/workspace/services/miniflux/db` | PostgreSQL data directory; host ownership is configured for the database user. |
| Redlib | `ghcr.io/nachtalb/redlib:latest`, pull newer | `3002:8080` | No bind mount declared | No separate dependency declared. |
| YTZero | `ghcr.io/pelski/ytzero:latest`, pull newer | `3001:3001` | `/workspace/services/ytzero/data` | App state and cache live under the bind mount. |

The `latest` tags and `pull = "newer"` behavior are intentional maintainer policy. They allow container updates to follow upstream tags as the containers are next pulled/rebuilt; they do not provide immutable image reproducibility. Database tags are also mutable tags, even where they include a major version.

BookOrbit receives its database password, JWT signing secret, and bootstrap token as read-only mounted files. Miniflux reads a complete encrypted database URL and admin password from mounted files; the URL is not assembled by string concatenation. PostgreSQL containers use their supported `POSTGRES_PASSWORD_FILE` interface. That file initializes a new database only; changing it does not change the password of an already-persisted PostgreSQL role. Secret changes request restarts only for affected container units. Application and database processes can still read mounted files or retain values in memory. No credentials or persistent database state were changed.

## Ports and network exposure

The container modules declare host port mappings without a host-address restriction. The repository does not configure a reverse proxy or TLS termination for these services. No explicit per-service ingress policy is documented here, and effective exposure can also depend on Podman and the host firewall. **Unknown:** whether each service is intended to be reachable from the LAN or only from the local machine. Verify runtime bindings and firewall behavior before relying on local-only exposure.

The NixOS Steam module opens its Remote Play firewall ports. Zapret configures its firewall integration. These settings are separate from the self-hosted service mappings.

## Data persistence, backup, and restore

Declared persistent paths are the BookOrbit books/app/database paths, Miniflux database path, and YTZero data path listed above. Redlib declares no host data volume. qBittorrent and user downloads are configured in Home Manager under user directories, outside the service-container storage layout.

No automated backup job, backup destination, retention policy, or verified restore procedure is present in the inspected configuration. **Unknown:** whether external backups exist. Before relying on these services, the maintainer should document the backup source, database-consistent backup procedure, retention, and restore test. Do not treat the workspace filesystem itself as a backup.
