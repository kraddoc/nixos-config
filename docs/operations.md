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

The active self-hosted modules use NixOS OCI containers with Podman. BookOrbit and Miniflux require sops-nix to provision their read-only secret-file mounts before their systemd container units start; see [secrets](secrets.md). A NixOS assertion requires the encrypted payload to exist before the host configuration can be built. The encrypted file is present in the repository; this assertion does not prove that the host's private identity is installed or that runtime decryption has succeeded.

| Service | Image policy | Host mapping | Persistent host data | Dependency/network |
|---|---|---:|---|---|
| BookOrbit | `ghcr.io/bookorbit/bookorbit:latest`, pull newer | `3004:3000` | `/workspace/services/bookorbit/books`, `data/app` | PostgreSQL-compatible pgvector database on a dedicated `bookorbit` Podman network. A systemd oneshot creates the network before the container units. |
| BookOrbit database | `docker.io/pgvector/pgvector:pg16`, pull newer | No host port declared | `/workspace/services/bookorbit/data/postgres` | Used by BookOrbit on the dedicated network. |
| Miniflux | `docker.io/miniflux/miniflux:latest`, pull newer | `3003:8080` | None declared for the app container | Depends on PostgreSQL container through the default Podman network; Podman DNS is enabled. |
| Miniflux database | `docker.io/postgres:18` | No host port declared | `/workspace/services/miniflux/db` | PostgreSQL data directory; host ownership is configured for the database user. |
| Redlib | `ghcr.io/nachtalb/redlib:latest`, pull newer | `3002:8080` | No bind mount declared | No separate dependency declared. |

The `latest` tags and `pull = "newer"` behavior are intentional maintainer policy. They allow container updates to follow upstream tags as the containers are next pulled/rebuilt; they do not provide immutable image reproducibility. Database tags are also mutable tags, even where they include a major version.

BookOrbit receives its database password, JWT signing secret, and bootstrap token as read-only mounted files. Miniflux reads a complete encrypted database URL and admin password from mounted files; the URL is not assembled by string concatenation. PostgreSQL containers use their supported `POSTGRES_PASSWORD_FILE` interface. That file initializes a new database only; changing it does not change the password of an already-persisted PostgreSQL role. Secret changes request restarts only for affected container units. Application and database processes can still read mounted files or retain values in memory.

Miniflux presentation settings are applied through its REST API by `miniflux-configure.service`. The service waits for the local API, authenticates with a dedicated SOPS-managed API key, discovers the authenticated user's ID, and updates only the theme, custom stylesheet, and custom JavaScript fields. Bootstrap and rotation steps are documented in [the Miniflux configuration README](../modules/nixos/services/self-hosted/miniflux/README.md).

## Ports and network exposure

The container modules declare host port mappings without a host-address restriction. The repository does not configure a reverse proxy or TLS termination for these services. No explicit per-service ingress policy is documented here, and effective exposure can also depend on Podman and the host firewall. **Unknown:** whether each service is intended to be reachable from the LAN or only from the local machine. Verify runtime bindings and firewall behavior before relying on local-only exposure.

The NixOS Steam module opens its Remote Play firewall ports. Zapret configures its firewall integration. These settings are separate from the self-hosted service mappings.

## Data persistence, backup, and restore

Declared persistent paths are the BookOrbit books/app/database paths and Miniflux database path listed above. Redlib declares no host data volume. qBittorrent and user downloads are configured in Home Manager under user directories, outside the service-container storage layout.

The Rustic-to-Filen backup module is enabled through `modules/nixos/storage/backup/`. On `irkalla`, daily backups are scheduled for 03:30 with up to 30 minutes of randomized delay; weekly retention pruning is scheduled for Sunday at 05:00 with the same delay. Both timers are persistent. The backup scope includes BookOrbit books and application data plus logical dumps of the BookOrbit (PostgreSQL 16) and Miniflux (PostgreSQL 18) clusters. Live PostgreSQL data directories are not copied. The personal `images` directory and Redlib data are excluded.

The configured retention policy keeps 7 daily, 4 weekly, and 3 monthly snapshots per host/label/path group. Scheduled pruning is separate from the daily backup because remote pruning can require downloading and re-uploading partially used repository packs. The manual `backup prune` command previews the plan and requires confirmation; the scheduled service applies the same policy automatically.

The host provides `backup now`, `backup status`, `backup restore`, `backup prune`, and the guarded `backup delete-all` command. Restores go to an isolated directory and do not modify live services or import SQL dumps. See [backup and recovery](backup-recovery.md) for credential dependencies, recovery procedure, and validation limits. The Filen quota is 10 GB and must be monitored.
