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
| BookOrbit | `ghcr.io/bookorbit/bookorbit:latest`, pull missing | `127.0.0.1:3004:3000`, `192.168.0.100:3004:3000` | `/workspace/services/bookorbit/books`, `data/app` | PostgreSQL-compatible pgvector database on a dedicated `bookorbit` Podman network. A systemd oneshot creates the network, and both BookOrbit container units explicitly require it. |
| BookOrbit database | `docker.io/pgvector/pgvector:pg16`, pull missing | No host port declared | `/workspace/services/bookorbit/data/postgres` | Used by BookOrbit on the dedicated network. |
| Miniflux | `docker.io/miniflux/miniflux:latest`, pull missing | `127.0.0.1:3003:8080`, `192.168.0.100:3003:8080` | None declared for the app container | Depends on PostgreSQL container through the default Podman network; Podman DNS is enabled. |
| Miniflux database | `docker.io/postgres:18`, pull missing | No host port declared | `/workspace/services/miniflux/db` | PostgreSQL data directory; host ownership is configured for the database user. |
| Redlib | `ghcr.io/nachtalb/redlib:latest`, pull missing | `127.0.0.1:3002:8080`, `192.168.0.100:3002:8080` | No bind mount declared | No separate dependency declared. |

The application image tags intentionally remain floating `latest`. The pull policy is now `missing` for all five containers: normal systemd restarts and NixOS activations reuse the locally cached image instead of silently checking for a newer upstream image. A first start still pulls an image if it is not present locally. Explicit image acquisition is handled by the `services` CLI below. This preserves the floating-tag policy while making the moment an update is applied an operator decision. Database tags are also mutable tags, even where they include a major version.

BookOrbit receives its database password, JWT signing secret, and bootstrap token as read-only mounted files. Miniflux reads a complete encrypted database URL and admin password from mounted files; the URL is not assembled by string concatenation. PostgreSQL containers use their supported `POSTGRES_PASSWORD_FILE` interface. That file initializes a new database only; changing it does not change the password of an already-persisted PostgreSQL role. Secret changes request restarts only for affected container units. Application and database processes can still read mounted files or retain values in memory.

Miniflux presentation settings are applied through its REST API by `miniflux-configure.service`. The service waits for the local API, authenticates with a dedicated SOPS-managed API key, discovers the authenticated user's ID, and updates only the theme, custom stylesheet, and custom JavaScript fields. Bootstrap and rotation steps are documented in [the Miniflux configuration README](../modules/nixos/services/self-hosted/miniflux/README.md).

## Service lifecycle and image management

The **services** command manages the five OCI containers declared by the NixOS configuration. Its manifest is generated from **virtualisation.oci-containers.containers**, so image references, systemd unit names, dependencies, and health-check presence are not maintained in a second hand-written service list.

~~~sh
services status
services check
sudo services update miniflux
sudo services update --all
sudo services rollback miniflux
sudo services update --database miniflux-db
~~~

- **status** reports the systemd unit state, container state, health, and image ID.
- **check** runs the configured Podman health checks immediately and verifies that the units and containers are running. Redlib has no native health check, so it is reported as running without a probe.
- **update NAME** updates one application container. **update --all** updates all application containers and deliberately excludes databases. The batch runs applications sequentially after one pre-change backup; if a later service fails, earlier successful updates remain applied.
- **rollback NAME** restores the previous application image. The CLI keeps one previous image per application under **/var/lib/services-cli/rollback**.
- **update --database NAME** is a separate, explicit database operation. It requires typing **UPDATE DATABASE NAME**, creates a pre-change backup, stops only currently active dependent applications, updates and health-checks the database, then attempts to restart every application it stopped. If one or more restarts fail, it reports all failed units and returns a failure without skipping the remaining dependents. Dependents that were already stopped remain stopped. The configured names are **bookorbit-db** and **miniflux-db**; for example, the Miniflux prompt is **UPDATE DATABASE miniflux-db**. Application rollback similarly requires typing **ROLLBACK NAME** (for example, **ROLLBACK miniflux**).

Every update and rollback creates a Rustic backup first. If the backup fails, no container is changed. Application updates can run database migrations; an image rollback cannot reverse those migrations. The backup is a recovery point, not a guarantee that an older application version is compatible with a newer schema. Inspect the application and database migration notes before rolling back.

Database image rollback is intentionally not automated. The previous database image is retained under the local tag `localhost/nixos-services-rollback/NAME:previous`, but restoring it does not reverse on-disk format changes. Restoring an application database dump is a separate recovery operation. If a database update fails, dependent applications are left stopped; restore the pre-change backup and verify the database before restarting them. Do not change PostgreSQL major versions as part of routine image updates.

The CLI serializes update/check operations with a lock. It does not change NixOS configuration, update flake inputs, or activate a system generation. NixOS configuration maintenance is handled separately by the **system** CLI; **services** handles application containers only.

## Startup readiness and health checks

BookOrbit and Miniflux, together with their PostgreSQL containers, use Podman health checks and `podman.sdnotify = "healthy"`. Their generated systemd units are therefore considered started only after the configured health check passes, rather than as soon as the container monitor starts.

| Container | Probe | Interval / timeout | Retries | Startup grace |
|---|---|---:|---:|---:|
| BookOrbit | `GET /api/v1/health` on the container's local port; the endpoint includes a database check | 30s / 5s | 3 | 60s |
| BookOrbit PostgreSQL | `pg_isready -h 127.0.0.1 -U bookorbit -d bookorbit` | 10s / 5s | 10 | 20s |
| Miniflux | `/usr/bin/miniflux -healthcheck auto` | 10s / 5s | 3 | 30s |
| Miniflux PostgreSQL | `pg_isready -h 127.0.0.1 -U miniflux -d miniflux` | 10s / 5s | 10 | 30s |

The PostgreSQL probes use TCP loopback so they do not mistake the temporary local-only server used during image initialization for the final database listener. The BookOrbit and Miniflux systemd start timeouts are 300 seconds; their database units use 180 seconds.

If `/workspace` becomes inactive and is later mounted again, first verify the filesystem, then start the persistent services and their dependents:

```sh
sudo systemctl start podman-bookorbit-db.service
sudo systemctl start podman-bookorbit.service
sudo systemctl start podman-miniflux-db.service
sudo systemctl start podman-miniflux.service
```

If the BookOrbit Podman network is manually removed, the oneshot unit may still be marked active because it uses `RemainAfterExit=true`. A plain `systemctl start` will then not rerun its creation script. Recreate it by restarting the oneshot, then restart the database and application containers in dependency order:

```sh
sudo systemctl restart create-bookorbit-network.service
sudo systemctl restart podman-bookorbit-db.service
sudo systemctl restart podman-bookorbit.service
```


The BookOrbit application and database units explicitly require the `create-bookorbit-network.service` oneshot. This makes the custom Podman network a required dependency, not merely an ordering preference. The application still declares its database dependency through `dependsOn`, so its systemd unit starts after the database unit has reported healthy.

Persistent container units are guarded by the separate `/workspace` filesystem. BookOrbit, BookOrbit PostgreSQL, and Miniflux PostgreSQL require the mount, are ordered after `workspace.mount`, bind to that mount unit with `BindsTo=`, and have a mount-point condition. If the mount unit becomes inactive, systemd stops the bound container unit; if the filesystem is absent at startup, the unit must not start against the empty mount-point directory on the root filesystem. `BindsTo=` does not detect every possible storage failure: a filesystem that hangs while its mount unit remains active may leave the unit active. When `/workspace` is mounted again after an unexpected deactivation, the bound containers are not automatically restarted; start their units explicitly after confirming the filesystem is healthy. Miniflux's application unit is ordered behind its database unit and has no persistent host bind mount of its own.

Health-based readiness is not the same as continuous recovery. These checks report an unhealthy container, but no Podman `--health-on-failure` action is configured. The existing systemd `Restart=on-failure` behavior still handles a process that exits unsuccessfully; an application that remains running but becomes unhealthy requires diagnosis rather than an automatic kill/restart. This avoids turning a database outage into a restart loop for dependent applications.

Redlib retains the default conmon-based systemd readiness signal. The exact installed `ghcr.io/nachtalb/redlib` image has no native health check, and its distroless image does not include the utility used by the upstream Redlib probe. No container health check or separate host-side HTTP probe is configured; `services check` and `system status` report that the unit and container are running without a native health probe.

For a post-switch inspection of the generated units and their effective systemd properties:

```sh
systemctl cat podman-bookorbit.service podman-bookorbit-db.service
systemctl cat podman-miniflux.service podman-miniflux-db.service
systemctl show podman-bookorbit.service -p Type -p NotifyAccess -p TimeoutStartUSec -p BindsTo -p After
systemctl show podman-bookorbit-db.service -p Type -p NotifyAccess -p TimeoutStartUSec -p BindsTo -p After
systemctl show podman-miniflux.service -p Type -p NotifyAccess -p TimeoutStartUSec -p After
systemctl show podman-miniflux-db.service -p Type -p NotifyAccess -p TimeoutStartUSec -p BindsTo -p After
```

For the four Podman units, expect `Type=notify`, `NotifyAccess=all`, and the configured finite start timeouts. The persistent units should also show `BindsTo=workspace.mount` and an ordering dependency on `workspace.mount`. Their generated Podman start scripts should pass `--sdnotify=healthy`; CI checks both the generated unit text and start-script configuration.

For diagnosis on Irkalla:

```sh
systemctl status podman-bookorbit.service podman-bookorbit-db.service
systemctl status podman-miniflux.service podman-miniflux-db.service
sudo podman inspect --format '{{.State.Health.Status}}' bookorbit bookorbit-db miniflux miniflux-db
sudo podman healthcheck run bookorbit
sudo podman healthcheck run bookorbit-db
sudo podman healthcheck run miniflux
sudo podman healthcheck run miniflux-db
journalctl -b -u podman-bookorbit.service -u podman-bookorbit-db.service
journalctl -b -u podman-miniflux.service -u podman-miniflux-db.service
```

A successful systemd start means the startup probe passed; it does not guarantee that the service will remain healthy indefinitely. The health status and service journal should be checked together.

The three web applications bind only to host loopback and the LAN address declared in `hosts/irkalla/default.nix`. Podman's published ports bypass the NixOS input firewall, so their forwarded traffic is additionally filtered in the host's nftables `inet service_ingress` forward hook. The rule runs at priority `-1`, after destination NAT and before Netavark's filter-priority forwarding chain. It checks the original destination port and drops DNATed TCP connections from every source except the trusted client addresses `192.168.0.100` (Irkalla) and `192.168.0.110` (phone). The original-direction match leaves container reply traffic unaffected. The ingress unit must succeed before the three application container units start, and those units wait for `network-online.target` because the LAN address is explicitly bound.

The NixOS firewall remains on its existing iptables backend. The ingress module uses the nftables command to manage a separate table; it does not enable the NixOS nftables firewall backend, flush the ruleset, or modify Netavark, Amnezia, or Zapret tables. PostgreSQL ports remain unpublished and database communication remains on the existing Podman networks.

## Ports and network exposure

The host-level `my.network.containerIngress` settings in `hosts/irkalla/default.nix` define one shared trusted-client allowlist and the LAN address used for port bindings:

- Irkalla: `192.168.0.100`.
- Phone: `192.168.0.110`.
- Smart TV: excluded for now; reconsider after Jellyfin is installed.
- Guest Wi-Fi clients and other LAN clients: not trusted.

The router has DHCP reservations for Irkalla, the phone, and the smart TV. Both guest bands are configured for guest isolation and no access to the main LAN. This router-side isolation is separate from the host-side ingress rule: guest isolation prevents guests from reaching the LAN, while the host rule restricts published container ports even for other devices on the main LAN. No router port forwarding is configured.

UPnP remains enabled on the router pending a check of whether qBittorrent relies on it for incoming peer connections. The UPnP mapping list was empty at the last inspection; this does not establish that UPnP is unused. Recheck qBittorrent before changing the router setting.

Steam Remote Play no longer requests automatic firewall openings from the NixOS Steam module. This is separate from the self-hosted service policy. Zapret's firewall integration remains enabled.

These controls do not establish that every service on the host is LAN-only. Verify other listening sockets and firewall rules separately before relying on that broader claim.

## Network ingress verification

The trusted-client ingress policy was runtime-tested on `irkalla` on 2026-12-20 after activating the feature configuration:

- Requests from Irkalla to all three services through `127.0.0.1` succeeded.
- Requests from the trusted phone over the LAN succeeded.
- Requests from an untrusted client on the main LAN were blocked.
- The active `inet service_ingress` table and its `forward_guard` chain were inspected.

For a post-deployment check, inspect the installed rule and its packet/byte counters:

```sh
sudo nix run nixpkgs#nftables -- list table inet service_ingress
sudo nix run nixpkgs#nftables -- list chain inet service_ingress forward_guard
```

The counter on the drop rule should increase when an untrusted main-LAN client attempts one of the three published ports. Guest Wi-Fi traffic is separately blocked by router guest isolation and may never reach the host rule, so guest attempts are not expected to increment this counter.

Check the ingress unit and the application units if the table is missing after a boot or service restart:

```sh
systemctl status service-ingress-firewall.service
systemctl status podman-redlib.service podman-miniflux.service podman-bookorbit.service
```

To repeat the functional test, check all three local URLs on Irkalla, then the LAN URLs from a trusted phone and an untrusted main-LAN client:

- From Irkalla: `http://127.0.0.1:3002`, `http://127.0.0.1:3003`, and `http://127.0.0.1:3004`.
- From trusted and untrusted LAN clients: `http://192.168.0.100:3002`, `http://192.168.0.100:3003`, and `http://192.168.0.100:3004`.

An HTTP response from the application (including a redirect or authentication response) establishes that the service responded; an untrusted client's connection should fail. This check covers the three published web ports only and is not a general audit of all host exposure.


## Data persistence, backup, and restore

Declared persistent paths are the BookOrbit books/app/database paths and Miniflux database path listed above. Redlib declares no host data volume. qBittorrent and user downloads are configured in Home Manager under user directories, outside the service-container storage layout.

The Rustic-to-Filen backup module is enabled through `modules/nixos/storage/backup/`. On `irkalla`, daily backups are scheduled for 03:30 with up to 30 minutes of randomized delay; weekly retention pruning is scheduled for Sunday at 05:00 with the same delay. Both timers are persistent. The backup scope includes BookOrbit books and application data plus logical dumps of the BookOrbit (PostgreSQL 16) and Miniflux (PostgreSQL 18) clusters. Live PostgreSQL data directories are not copied. The personal `images` directory and Redlib data are excluded.

The configured retention policy keeps 7 daily, 4 weekly, and 3 monthly snapshots per host/label/path group. Scheduled pruning is separate from the daily backup because remote pruning can require downloading and re-uploading partially used repository packs. The manual `backup prune` command previews the plan and requires confirmation; the scheduled service applies the same policy automatically.

The host provides `backup now`, `backup status`, `backup restore`, `backup prune`, and the guarded `backup delete-all` command. Restores go to an isolated directory and do not modify live services or import SQL dumps. See [backup and recovery](backup-recovery.md) for credential dependencies, recovery procedure, and validation limits. The backup runner checks account-wide Filen free space before and after each backup attempt, with notice/warning/critical thresholds below 50%/20%/10% free. It separately reports the size of the Rustic repository under `Backups/irkalla`. These checks are informational and do not block backups. Reports are available in `backup now` output and the system journal; external notifications are deferred until a notification center exists.


## NixOS maintenance

The **system** CLI manages the checked-out NixOS configuration for host
`irkalla`. Its default flake directory is
`/home/nergal/projects/nixos-config`; set `SYSTEM_FLAKE_DIR` to override it.

```sh
system update
system update --lock-only
system build
system switch
system generations
system rollback
system rollback 579
system clean
system clean --apply
```

- **update** runs the complete flake-input proposal workflow. It requires the
  configured repository to be on a clean local `main` branch, including no
  untracked files, and requires an `origin` remote plus normal Git fetch/push
  authentication. It fetches `origin/main`, refuses local commits that are
  not on the remote, and fast-forwards local `main` when it is simply behind.
  It creates a unique `update/flake-inputs-YYYYMMDD-HHMMSS` branch from
  `origin/main`, runs `nix flake update`, and verifies that the only change
  is `flake.lock`. It then runs the same generated-container unit check used
  by CI, followed by `nix flake check --print-build-logs` (formatting,
  Statix, Deadnix, and the Irkalla system build). It then runs
  `nh os build "$SYSTEM_FLAKE_DIR" -H irkalla --diff always` to build the
  proposed system and display package additions, removals, and version changes
  against the installed generation. The comparison uses nh's built-in diff
  support (powered by dix); it is not inferred from the lockfile alone. The
  build runs from a temporary working directory so nh's `result` symlink does
  not pollute the configuration repository. The proposed closure is built but
  never activated by this step. After showing the package and lockfile diffs,
  the command asks for explicit approval before committing
  and pushing the branch. Declining preserves the update branch and lockfile
  for inspection without committing or pushing. After approval, it pushes the
  branch using ordinary Git and prints a GitHub compare URL to open a pull
  request in the browser. It does not use or require the GitHub CLI, create a
  pull request through an API, merge anything, or activate the configuration.
- **update --lock-only** retains the previous manual behavior: run
  `nix flake update` on an existing non-`main` branch after checking that
  `flake.lock` has no staged or unstaged changes. It does not validate,
  commit, or push.
- If input updating, validation, building, or package comparison fails, the
  temporary build directory is removed and the new branch and its changes are
  preserved for inspection; the command does not silently discard work.
  Declining the post-preview confirmation also
  preserves the branch without committing or pushing. If pushing fails, the
  validated commit remains local. If there are no lockfile changes, the empty
  branch is removed and no PR is proposed.
- **build** builds `nixosConfigurations.irkalla` from the current checkout
  without activation.
- **switch** builds and activates that same checkout. Before activation,
  `nh os switch "$SYSTEM_FLAKE_DIR" -H irkalla --diff always` displays package
  additions, removals, and version changes against the installed generation.
  This uses nh's built-in diff support (powered by dix), so the comparison is
  based on the proposed system closure rather than the lockfile diff. The
  command runs from a temporary working directory so nh's `result` symlink
  does not pollute the repository. The package preview is shown before the
  activation step; the command never updates flake inputs implicitly and
  is run as the normal user; nh performs the required privilege
  escalation internally, so the system CLI must not re-execute itself as root.
  The CLI places `/run/wrappers/bin` before `/run/current-system/sw/bin`
  in its PATH so child processes such as nh resolve the NixOS setuid sudo
  wrapper rather than the ordinary non-setuid sudo executable.
- **generations** lists generations in the root-owned NixOS system profile.
  The command uses the system CLI's sudo wrapper because Nix needs write access
  to the profile lock even for this listing operation. A profile generation
  is not proof that its corresponding systemd-boot entry and ESP files are
  present or bootable; inspect the bootloader separately.
- **rollback** activates the previous installed generation. The command
  resolves that generation from the system profile's generation list; supplying
  a generation number selects an installed generation explicitly. Both forms
  use the selected generation's own `switch-to-configuration` executable to
  activate it and update the boot default, without evaluating the current
  configuration or relying on legacy `NIX_PATH` entries. Both forms require
  typing the requested confirmation phrase. A rollback changes the active
  system and boot default; it does not restore application data or reverse
  database migrations.
- **clean** previews the existing retention policy. **clean --apply** requires
  an interactive confirmation before removing generations outside the policy
  and collecting unreachable store paths. The policy retains five generations
  and all generations newer than four days across profiles. The cleanup
  backend also removes stale garbage-collection roots, which can include
  `result` links and direnv environments. Do not treat cleanup as a substitute
  for a verified backup.

The update workflow uses the Git remote's configured authentication mechanism
(SSH keys or a credential helper); no GitHub token or `gh` installation is
needed. The pull request is opened and reviewed through GitHub's web interface.
After it is merged, update the local checkout and use `system switch` as a
separate, deliberate activation step. Verify the resulting generation and
service health after activation. CI never runs update, switch, rollback, or
cleanup.

The previous Home Manager setting scheduled a user-level `nh clean user`
operation with `--keep-since 4d --keep 5`; it cleaned the user's profiles,
not the system profile. The removed `nxcl` alias was different: it ran
`nh clean all --keep 5`, targeting all profiles but without the four-day age
protection. The new `system clean` deliberately targets all profiles and
combines both retention limits (`--keep-since 4d --keep 5`). It is manual and
requires preview plus explicit confirmation; the old automatic user cleanup
timer is removed.

The cleanup implementation uses `nh` internally because its cleanup operation
also manages profile generations and auxiliary GC roots; native
`nix-collect-garbage` alone does not provide the same root-management
behavior. The Home Manager `nh` configuration is removed. Use `system clean`,
not `nh`, as the operator interface. The package remains a runtime dependency
of the system CLI for this cleanup backend and for package-diff previews in
`system update` and `system switch`. Update uses `nh os build --diff always`
to build and compare the proposed system without activating it; switch uses
`nh os switch --diff always` to show the same comparison before activation.

## Unified operational status

The `system` command provides a read-only overview without replacing the
specialized service and backup commands:

```sh
system status
```

The command prompts for your sudo password when it needs elevated privileges;
there is no need to prefix it with `sudo`. On NixOS it uses the privileged wrapper at
`/run/wrappers/bin/sudo`, not the unprivileged sudo binary in the Nix store. It
reports failed systemd units, mount and capacity information for `/` and
`/workspace`, the generated container manifest through `services status`,
backup and repository state through `backup status`, and current journal
usage. Use `services` and `backup` for their respective lifecycle and
recovery operations.

The status command does not activate configuration, restart services, or
change data. Its backup subsection performs a read-only Rustic snapshot
listing against Filen to verify repository access and summarize the latest
snapshots. If another Rustic operation is active, it reports that the
repository query was skipped rather than competing for the repository lock.
