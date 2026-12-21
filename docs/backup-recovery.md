# Backup and recovery

## Current deployment

The Rustic backup module is enabled for `irkalla` through `modules/nixos/storage/backup/default.nix`. That module enables both the backup service and its scheduled timers. The reusable `services.rusticBackup.enable` and `services.rusticBackup.timer.enable` options default to disabled when the module is imported elsewhere.

Backups use Rustic with rclone's Filen backend and the repository:

```text
rclone:filen:Backups/irkalla
```

The Filen account has a 10 GB quota. The maintainer's latest usage estimate was approximately 20 KB, so capacity is not currently a concern. The runner checks account-wide capacity immediately before a backup and again after the upload attempt. It uses the account's reported **free space**, so unrelated files stored in Filen count toward the limit just like Rustic backups. The thresholds are based on the percentage of total quota remaining: notice below 50% free, warning below 20% free, and critical below 10% free. After the upload attempt, the runner also measures the `Backups/irkalla` Rustic repository separately; this measurement is informational and does not affect the account-capacity thresholds. A failed backup remains a failed systemd operation, but the runner makes a best-effort post-failure capacity check before exiting. Quota and repository-size lookup failures are logged as warnings and never turn a successful backup into a failure. The checks run only around backup attempts, not continuously. At present, reports are shown by `backup now` and recorded in the system journal; no external notification is sent.

## Backup scope

The backup profile contains two independently labeled snapshot sets:

| Snapshot set | Sources |
|---|---|
| `bookorbit-files` | `/workspace/services/bookorbit/books` and `/workspace/services/bookorbit/data/app` |
| `postgresql-dumps` | Temporary SQL dumps under `/workspace/backup-staging/rustic` |

Before each full backup, the runner creates logical cluster dumps from the running PostgreSQL containers:

- BookOrbit: PostgreSQL 16, container `bookorbit-db`.
- Miniflux: PostgreSQL 18, container `miniflux-db`.

The dumps are generated with `pg_dumpall --clean --if-exists`, included in the backup, and removed from the staging directory when the backup command exits. Live PostgreSQL data directories are not copied. The personal `images` directory and Redlib data are not included.

The SQL dumps contain destructive `DROP DATABASE` and `DROP ROLE` statements. Never import them into a live or non-empty production cluster. Restore them to a clean, compatible PostgreSQL cluster and validate the result before planning application cutover.

## Credentials and encryption

The following SOPS keys are required:

- `rustic_filen_email`
- `rustic_filen_password`
- `rustic_filen_api_key`
- `rustic_repository_password`

The Filen API key is obtained with the Filen CLI's `export-api-key` command. The Rustic repository password is an independent secret; it is not the Filen password, the SOPS age identity, or a database password. Losing it makes the encrypted Rustic repository unrecoverable.

The backup services receive the SOPS-managed values through systemd credentials. The runner creates a short-lived, root-only rclone configuration. Rclone's `obscure` operation is reversible obfuscation, not encryption; repository contents are encrypted by Rustic with the separate repository password.

The independent recovery arrangement is:

- **Bitwarden:** Filen login credentials and the Rustic repository password.
- **Filen:** off-host copy of the SOPS age recovery identity.
- **Git repository:** encrypted SOPS payload at `secrets/secrets.yaml`, including the encrypted Filen API key and other service credentials.

Keep private age identities and all secret values out of Git and the Nix store. The host identity is provisioned at `/var/lib/sops-nix/key.txt`, owned by root with mode `0400`, inside a root-owned directory with mode `0700`. Use an age/SOPS version that supports the configured native post-quantum age recipients.

To verify host-side decryption without printing plaintext:

```sh
sudo env SOPS_AGE_KEY_FILE=/var/lib/sops-nix/key.txt \
  sops decrypt --output /dev/null secrets/secrets.yaml
```

The recovery identity downloaded from Filen has been tested successfully against the tracked encrypted payload. Access to the independent Bitwarden and Filen recovery materials remains a critical dependency; keep those credentials accessible independently of this host.

## Routine commands

Run the following as your normal user. The `backup` command requests administrator privileges when required.

| Command | Behavior |
|---|---|
| `backup now` | Run a full backup immediately, then show the unified backup status report, including Filen capacity and Rustic repository size. |
| `backup status` | Show a grouped, colorized overview of backup health and recent runs, account-wide Filen capacity, Rustic repository size and snapshot summary, timer state and last/next triggers, and the latest prune and integrity-check results. Colors are disabled for non-interactive output and when `NO_COLOR` is set. |
| `backup restore` | List snapshots, select one, and restore it to `/var/lib/rustic-restores/<snapshot-id>`. |
| `backup prune` | Preview the retention plan, list snapshots that would be removed, and ask for confirmation before applying it. |
| `backup delete-all` | Destructively remove every snapshot and prune unreferenced repository data after an exact confirmation phrase. |
| `backup help` | Show command help. |

Restore is deliberately isolated and non-destructive. The selector groups snapshots by their exact source-folder sets and displays newest first. It refuses to overwrite an existing destination. It does not modify live application directories, databases, or import SQL dumps. Inspect restored files before copying anything into a live service path. The BookOrbit file snapshot and PostgreSQL dump snapshot are separate; restore each required set independently.

The low-level systemd services are also available for maintenance:

- `rustic-backup-init.service`: initialize the repository; normally a one-time setup action.
- `rustic-backup-test.service` and `rustic-backup-restore-test.service`: upload and verify a small `/etc/hostname` connectivity test snapshot.
- `rustic-backup-snapshots.service`: list repository snapshots.
- `rustic-backup-check.service`: run a Rustic repository integrity check.
- `rustic-backup.service`: create database dumps and run the configured backup.
- `rustic-backup-prune.service`: apply the configured retention policy non-interactively; this is intended for the scheduled timer.

All services require SOPS secret installation. The full backup also requires the `/workspace` mount and both PostgreSQL container units.

## Automatic schedule

The backup and prune timers were already enabled on `irkalla`. A weekly repository integrity-check timer is configured alongside them:

| Operation | Calendar | Random delay |
|---|---|---|
| Backup | Daily at 03:30 | Up to 30 minutes |
| Retention and prune | Sunday at 05:00 | Up to 30 minutes |
| Repository integrity check | Saturday at 06:00 | Up to 30 minutes |

All three timers are persistent, so a missed calendar event can be triggered after the host becomes active again. `backup status` reports each timer's state, last trigger, and next scheduled trigger.

Pruning runs separately from the daily backup. This avoids making every backup wait for remote repository maintenance. The scheduled prune service uses the same exclusive lock as other Rustic operations and applies the policy automatically after generating and logging its dry-run plan. The manual `backup prune` command remains interactive and requires confirmation.

## Retention policy

The policy in `modules/nixos/storage/backup/retention.toml` is:

| Interval | Keep |
|---|---:|
| Daily | 7 |
| Weekly | 4 |
| Monthly | 3 |

Rustic applies the policy independently to groups identified by host, label, and paths. This keeps the BookOrbit file snapshots and PostgreSQL dump snapshots on separate retention schedules. Retention windows overlap; the final count is not necessarily 14 snapshots per group.

Pruning removes snapshots outside the policy and reclaims repository data no longer referenced by retained snapshots. On the rclone/Filen backend, this can take time and may require downloading and re-uploading partially used repository packs. It is intentionally not coupled to each daily backup.

## Initial setup and maintenance checks

For a new deployment, first check source sizes and available Filen quota. Database size estimates can differ from the resulting `pg_dumpall` files:

```sh
sudo du -sh \
  /workspace/services/bookorbit/books \
  /workspace/services/bookorbit/data/app

sudo podman exec --user postgres bookorbit-db \
  psql -U bookorbit -d postgres -Atc \
  "SELECT pg_size_pretty(pg_database_size('bookorbit'));"

sudo podman exec --user postgres miniflux-db \
  psql -U miniflux -d postgres -Atc \
  "SELECT pg_size_pretty(pg_database_size('miniflux'));"

df -h /workspace
```

For manual maintenance:

```sh
sudo systemctl start rustic-backup-check.service
sudo journalctl -u rustic-backup-check.service --no-pager

sudo systemctl start rustic-backup-snapshots.service
sudo journalctl -u rustic-backup-snapshots.service --no-pager
```

A scheduled prune can also be exercised directly with:

```sh
sudo systemctl start rustic-backup-prune.service
sudo journalctl -u rustic-backup-prune.service --no-pager
```

**Warning:** starting the prune service applies the retention policy; it is not a dry-run-only test. Review the manual `backup prune` preview first if you are uncertain which snapshots will be removed.

Backup, restore, prune, and delete-all operations share an exclusive lock. If another Rustic operation is running, a new operation exits rather than overlapping it.

## Validation history and known limits

The host has successfully run backups, interactive restore, manual pruning, and the guarded delete-all operation. Repository integrity checks have also completed successfully; they are now scheduled weekly on Saturday. The restore selector has been used to restore both the BookOrbit file snapshot and the PostgreSQL dump snapshot to isolated locations. The SQL dumps were imported into separate validation PostgreSQL containers; read-only per-table row-count comparisons matched for the reported tables. The file restore and SQL restore were validated separately, not as a full application cutover.

A recovery exercise on an empty NixOS machine successfully retrieved the remote Rustic repository and restored backup data. The maintainer has reconfirmed that independent credential access, Filen access, and backups work as expected. This provides evidence that the recovery path works beyond the original host.

This does not establish a complete, automated rebuild of all services or prove application-level startup against the recovered databases. The exercise validated retrieval and restoration; application cutover remains an operator task.

The configured backup and weekly prune timers have been enabled on `irkalla` and confirmed working by the maintainer. The post-backup quota check uses the pinned rclone Filen backend's account-usage endpoint.

## Recovery quick reference

Keep these locations straight; the secret values themselves belong only in their existing secure stores:

| Needed item | Where to find it |
|---|---|
| Filen login credentials | Bitwarden |
| Rustic repository password | Bitwarden |
| SOPS age recovery identity | Filen |
| Encrypted service secrets | `secrets/secrets.yaml` in the Git repository |
| Rustic repository | `rclone:filen:Backups/irkalla` |

The repository contains two backup sets:

- `bookorbit-files`: BookOrbit books and application data.
- `postgresql-dumps`: logical dumps of the BookOrbit and Miniflux PostgreSQL clusters.

Restore snapshots to an isolated destination first. The SQL dumps contain destructive statements and must only be imported into clean, compatible PostgreSQL clusters. Do not initialize the existing Rustic repository during recovery.

The repository's hardware UUIDs refer to the original machine, so replacement storage and filesystem configuration may need adapting. A full application cutover and validation against recovered databases are not part of the tested restore exercise.
