# Backup and recovery

## Current deployment

The Rustic backup module is enabled for `irkalla` through `modules/nixos/storage/backup/default.nix`. That module enables both the backup service and its scheduled timers. The reusable `services.rusticBackup.enable` and `services.rusticBackup.timer.enable` options default to disabled when the module is imported elsewhere.

Backups use Rustic with rclone's Filen backend and the repository:

```text
rclone:filen:Backups/irkalla
```

The Filen account currently has a 10 GB quota. Monitor used and available space; do not assume the quota will accommodate indefinite growth.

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

The intended independent recovery arrangement is:

- Bitwarden: Filen login credentials and the Rustic repository password.
- Filen: off-host copy of the SOPS age recovery identity.
- SOPS payload in Git: encrypted Filen API key and other service credentials.

Keep private age identities and all secret values out of Git and the Nix store. The host identity is provisioned at `/var/lib/sops-nix/key.txt`, owned by root with mode `0400`, inside a root-owned directory with mode `0700`. Use an age/SOPS version that supports the configured native post-quantum age recipients.

To verify host-side decryption without printing plaintext:

```sh
sudo env SOPS_AGE_KEY_FILE=/var/lib/sops-nix/key.txt \
  sops decrypt --output /dev/null secrets/secrets.yaml
```

The recovery identity downloaded from Filen has also been tested successfully against the tracked encrypted payload. Access to the independent Bitwarden and Filen recovery materials remains a critical dependency; keep those credentials accessible independently of this host.

## Routine commands

Run the following as your normal user. The `backup` command requests administrator privileges when required.

| Command | Behavior |
|---|---|
| `backup now` | Run a full backup immediately, then show backup history and timer state. |
| `backup status` | Show recent backup attempts, backup freshness, timer state and last/next triggers, latest prune and integrity-check results, and a live read-only repository/snapshot summary. |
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

A subsequent recovery exercise on an empty NixOS machine successfully retrieved and restored backup data. This provides evidence that the recovery path works beyond the original host. It does not establish a complete, automated rebuild of all services or prove application-level startup against the recovered databases.

The configured backup and weekly prune timers have been enabled on `irkalla` and confirmed working by the maintainer. Filen quota must still be monitored as data grows.

## Clean-machine recovery outline

1. Install NixOS on replacement storage. Adapt the host hardware configuration for the replacement filesystems and confirm that the data filesystem is mounted at `/workspace`. The repository's current hardware UUIDs refer to the original machine.
2. Retrieve this repository and its flake inputs from GitHub. The tracked `secrets/secrets.yaml` contains ciphertext; GitHub access alone does not decrypt it.
3. Retrieve the Filen login credentials and the independent Rustic repository password from Bitwarden.
4. Use the Filen account to retrieve the off-host SOPS age recovery identity. Keep it in a private location.
5. Verify SOPS decryption without displaying plaintext:

   ```sh
   SOPS_AGE_KEY_FILE=/secure/path/sops-recovery.txt \
     sops decrypt --output /dev/null secrets/secrets.yaml
   ```

6. After decryption, recover the Filen API key through a protected secret-handling workflow. Do not print decrypted YAML or put the API key in shell arguments, logs, or the Nix store.
7. Provide Rustic with the repository password through a private password file and configure rclone's Filen backend using the recovered account credentials. Do not initialize the existing repository during recovery.
8. List snapshots and select them by snapshot ID and recorded paths. Do not assume that `latest` is the data set required.
9. Restore the BookOrbit file snapshot and SQL dump snapshot to new, isolated destinations. Confirm the restored contents before using them.
10. Import SQL dumps only into clean, compatible PostgreSQL clusters. Recreate service configuration and dependencies, then perform application-level validation before directing users or traffic to the recovered services.

The recovery outline describes dependencies and safe ordering; it is not a fully automated bare-metal restore procedure. In particular, replacement disk layout, exact service cutover, and application-level validation remain operator tasks.
