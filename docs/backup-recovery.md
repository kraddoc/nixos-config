# Backup and recovery

## Status

The Rustic backup module is implemented but **disabled by default**. It uses Rustic with the rclone Filen backend and targets the remote path `Backups/irkalla`. The current account has a 10 GB quota, so source sizes and available quota must be checked before the first full backup.

The configuration currently includes:

- BookOrbit books: `/workspace/services/bookorbit/books`
- BookOrbit application data: `/workspace/services/bookorbit/data/app`
- BookOrbit PostgreSQL logical dump
- Miniflux PostgreSQL logical dump

Live PostgreSQL data directories are deliberately excluded. The database dumps are created with `pg_dumpall` from inside each running database container, then included in the Rustic snapshot. The database dump files are held temporarily under `/workspace/backup-staging/rustic` and removed after the backup command exits.

The NixOS configuration itself remains in GitHub. The SOPS-encrypted secrets file is also tracked there. The SOPS recovery identity has its separate off-host copy in Filen; this backup repository is not a substitute for that recovery copy.

## Credentials and encryption

Add these four keys to `secrets/secrets.yaml` using SOPS:

- `rustic_filen_email`
- `rustic_filen_password`
- `rustic_filen_api_key`
- `rustic_repository_password`

The Filen API key is obtained with the Filen CLI's `export-api-key` command. The Rustic repository password must be a strong, independently generated password. It is not the Filen password, the SOPS age identity, or a service database password.

Keep the Filen account login credentials available independently (for example, in a password manager or offline recovery record). Do not make access to Filen depend solely on credentials encrypted by SOPS when the SOPS recovery identity itself is stored in Filen.

At service start, systemd loads the four SOPS files as systemd credentials. The runner creates a mode-0600 rclone configuration in a root-only runtime directory; the Filen password and API key are obscured using rclone's stdin interface, so they are not passed as command-line arguments. Rclone's obscuring is not encryption. The file is short-lived runtime configuration. Rustic encrypts the backup repository contents with its separate repository password before uploading them.

## Enablement

After adding the four SOPS values, enable the module in the host configuration:

```nix
services.rusticBackup.enable = true;
```

Leave `services.rusticBackup.timer.enable` disabled during initial setup and restore testing. The module installs `rustic`, `rclone`, and `filen-cli`, declares the SOPS secrets, and provides these manual services:

- `rustic-backup-init.service`: initialize the remote repository; run once.
- `rustic-backup-test.service`: upload a tiny snapshot containing `/etc/hostname`.
- `rustic-backup-restore-test.service`: restore that test snapshot and compare it with the original file.
- `rustic-backup-snapshots.service`: list repository snapshots using the same protected credentials as the backup services.
- `rustic-backup-check.service`: check repository integrity.
- `rustic-backup.service`: create database dumps and back up the configured application data.

All services require successful SOPS secret installation. The full backup also requires the `/workspace` mount and both PostgreSQL container units.

## Initial setup and proof of restore

First inspect the data sizes on the host:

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

The database sizes are estimates; `pg_dumpall` output can differ. Also inspect available Filen quota. Keep meaningful headroom; do not plan to consume all 10 GB. If the measured source data plus expected database dumps do not fit, narrow the included sources before proceeding.

After adding the SOPS values and enabling the module, rebuild and activate the host configuration. Then initialize the repository:

```sh
sudo systemctl start rustic-backup-init.service
```

Run the small connectivity test:

```sh
sudo systemctl start rustic-backup-test.service
```

Check its logs:

```sh
sudo journalctl -u rustic-backup-init.service -u rustic-backup-test.service
```

The test snapshot contains only `/etc/hostname`. Restore and compare it with the original file:

```sh
sudo systemctl start rustic-backup-restore-test.service
sudo journalctl -u rustic-backup-restore-test.service
```

The service restores the file into a temporary directory, compares it with the live hostname file, and removes the temporary directory. Do not treat successful initialization or upload alone as a completed test.

Run the repository integrity check after the test:

```sh
sudo systemctl start rustic-backup-check.service
sudo journalctl -u rustic-backup-check.service
```

After the test snapshot has been restored successfully, and source sizes fit the quota, run the full backup:

```sh
sudo systemctl start rustic-backup.service
sudo journalctl -u rustic-backup.service
```

List snapshots without exposing credentials or constructing an ad hoc rclone configuration:

```sh
sudo systemctl start rustic-backup-snapshots.service
sudo journalctl -u rustic-backup-snapshots.service --no-pager
```

This service lists all snapshots in the configured backup profile. Use the snapshot IDs and their recorded paths to select the correct snapshot for a recovery operation; do not assume that `latest` refers to the data set you intend to restore.

## Scheduling and retention

The daily timer is intentionally disabled. No pruning or retention policy is configured yet. With only 10 GB available, retention must be chosen from measured repository growth rather than guessed. First measure the initial backup size and observe subsequent snapshots. Then configure a conservative retention policy and a prune/check schedule.

Do not enable the timer until:

1. the small test snapshot has been restored successfully;
2. the full backup has completed;
3. the repository has passed an integrity check;
4. the actual storage consumption and remaining quota are known;
5. the retention and pruning behavior has been reviewed.

## Recovery notes

The repository password is required to decrypt Rustic backups. Preserve it independently of the host and Filen account, ideally in the same secure recovery process used for the SOPS recovery identity. Losing the Rustic repository password makes the backup contents unrecoverable.

Database recovery requires restoring each dump into a compatible PostgreSQL major version. The current BookOrbit database image is PostgreSQL 16; Miniflux uses PostgreSQL 18. Restore into a clean database cluster and review the dump before executing it because `pg_dumpall --clean` contains destructive drop statements.

A successful file restore does not by itself prove application recovery. A complete disaster-recovery exercise must also restore the databases, restore BookOrbit files, redeploy the NixOS configuration, provision SOPS identities, and verify both applications.
