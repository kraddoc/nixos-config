# Backup and recovery

## Status

The `services.rusticBackup.enable` option defaults to **disabled**, but the storage module imports the backup submodule and enables it for the current `irkalla` configuration. Its daily timer remains disabled. It uses Rustic with the rclone Filen backend and targets the remote path `Backups/irkalla`. The current account has a 10 GB quota, so source sizes and available quota must be monitored.

The configuration currently includes:

- BookOrbit books: `/workspace/services/bookorbit/books`
- BookOrbit application data: `/workspace/services/bookorbit/data/app`
- BookOrbit PostgreSQL logical dump
- Miniflux PostgreSQL logical dump

Live PostgreSQL data directories are deliberately excluded. The database dumps are created with `pg_dumpall` from inside each running database container, then included in the Rustic snapshot. The database dump files are held temporarily under `/workspace/backup-staging/rustic` and removed after the backup command exits.

The NixOS configuration and encrypted SOPS payload are tracked in GitHub. Intended independent recovery locations are Bitwarden for Filen login credentials and the Rustic repository password, and Filen for the SOPS age recovery identity. The age recovery identity stored in Filen and both configured SOPS identities have previously decrypted the tracked payload successfully. Bitwarden access and retrieval of its relevant entries have not yet been demonstrated from a clean machine.

## Credentials and encryption

Add these four keys to `secrets/secrets.yaml` using SOPS:

- `rustic_filen_email`
- `rustic_filen_password`
- `rustic_filen_api_key`
- `rustic_repository_password`

The Filen API key is obtained with the Filen CLI's `export-api-key` command. The Rustic repository password must be a strong, independently generated password. It is not the Filen password, the SOPS age identity, or a service database password.

Recover the Filen login credentials and Rustic repository password from Bitwarden. Use those Filen login credentials to access Filen and retrieve the age recovery identity. The Filen API key is in the SOPS payload, so it is available only after age-based decryption. Verify Bitwarden login/recovery and entry retrieval independently; their intended location alone does not prove recoverability.

At service start, systemd loads the four SOPS files as systemd credentials. The runner creates a mode-0600 rclone configuration in a root-only runtime directory; the Filen password and API key are obscured using rclone's stdin interface, so they are not passed as command-line arguments. Rclone's obscuring is not encryption. The file is short-lived runtime configuration. Rustic encrypts the backup repository contents with its separate repository password before uploading them.

### Recreate rclone configuration during recovery

The following reproduces the runner's temporary configuration pattern after obtaining the Filen email, password, and API key. It prompts without echoing the password or API key, passes those values to `rclone obscure` through standard input, does not put them in command arguments or output, and creates a private temporary file. The obscured values are reversible obfuscation, not encryption. Keep the file only as long as needed and remove its directory when finished.

```sh
umask 077
runtime_dir="$(mktemp -d /run/rclone-recovery.XXXXXX)"
chmod 0700 "$runtime_dir"
read -r -p 'Filen email: ' filen_email
read -r -s -p 'Filen password: ' filen_password; printf '\n'
read -r -s -p 'Filen API key: ' filen_api_key; printf '\n'
{
  printf '[filen]\ntype = filen\nemail = %s\nupload_concurrency = 4\n' "$filen_email"
  printf 'password = %s\n' "$(printf '%s' "$filen_password" | rclone obscure -)"
  printf 'api_key = %s\n' "$(printf '%s' "$filen_api_key" | rclone obscure -)"
} > "$runtime_dir/rclone.conf"
chmod 0600 "$runtime_dir/rclone.conf"
unset filen_email filen_password filen_api_key
export RCLONE_CONFIG="$runtime_dir/rclone.conf"
```

This reproduces only rclone configuration generation. It does not establish a Rustic profile or prove that the installed rclone Filen backend can authenticate. Check `rclone --help` and the installed Rustic version's help before attempting access; no clean-machine Rustic invocation is documented here as verified. After use, remove the temporary directory with `rm -rf -- "$runtime_dir"`.

## Enablement

The current storage composition imports `modules/nixos/storage/backup/`, whose `default.nix` enables the backup module. No separate host-level enablement line is required. To disable the backup module, remove that import from the storage composition.

Leave `services.rusticBackup.timer.enable` disabled during initial setup and restore testing. The module installs `rustic`, `rclone`, and `filen-cli`, declares the SOPS secrets, and provides these manual services:

- `rustic-backup-init.service`: initialize the remote repository; run once.
- `rustic-backup-test.service`: upload a tiny snapshot containing `/etc/hostname`.
- `rustic-backup-restore-test.service`: restore that test snapshot and compare it with the original file.
- `rustic-backup-snapshots.service`: list repository snapshots using the same protected credentials as the backup services.
- `rustic-backup-check.service`: check repository integrity.
- `rustic-backup.service`: create database dumps and back up the configured application data.

All services require successful SOPS secret installation. The full backup also requires the `/workspace` mount and both PostgreSQL container units.

## Everyday use

The host installs a small `backup` command so routine operations do not require remembering systemd unit names or Rustic options:

| Command | What it does |
|---|---|
| `backup now` | Runs a full backup now and shows its result. |
| `backup status` | Shows whether the last backup succeeded and whether automatic backups are enabled. Error details are shown only when the last run failed. |
| `backup restore` | Lists snapshots, asks which snapshot to restore, and restores it to a separate protected directory. |
| `backup prune` | Previews the retention policy and asks for confirmation before removing old snapshots and pruning the repository. |
| `backup help` | Shows the available commands. |

Run these as your normal user; the command asks for administrator privileges when needed. The backup command uses the existing SOPS-managed credentials and Rustic configuration. It does not expose credentials in command arguments.

A restore is deliberately non-destructive. It asks for confirmation and writes to `/var/lib/rustic-restores/<snapshot-id>`. It refuses to use a destination that already exists. It never writes directly into BookOrbit's live directories, changes either PostgreSQL database, or imports SQL dumps. Inspect restored content first. The SQL dump snapshots and BookOrbit file snapshots are separate snapshot sets, so restore each required snapshot separately. Import database dumps only into a clean, compatible PostgreSQL cluster; the dumps contain destructive `DROP` statements.

The command does not enable scheduled backups. Retention and pruning are manual: `backup prune` always previews the proposed removals and requires confirmation. The daily timer remains disabled.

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

This service lists all snapshots in the configured backup profile. Use the snapshot IDs and their recorded paths to select the correct snapshot for a recovery operation; do not assume that `latest` refers to the data set you intend to restore. Rustic 0.12.0 accepts `rustic restore <snapshot-id> <destination>`; it restores into the destination without deleting unrelated destination files unless `--delete` is supplied. The validation services deliberately omit `--delete` and refuse to reuse an existing destination.

## Validated restore procedure

On 2026-12-19, snapshot `35873a80` was restored from Filen with the `rustic-backup-restore-validation.service`. Rustic authenticated successfully and restored two SQL files (678.7 KiB total) under:

```text
/var/lib/rustic-backup-validation/35873a80/workspace/backup-staging/rustic/
├── bookorbit.sql (634287 bytes)
└── miniflux.sql (60699 bytes)
```

Both files were readable PostgreSQL cluster dumps. Their headers identified the `bookorbit` and `miniflux` databases and roles. Do not print complete dumps or unsanitized headers: the files include password hashes and other database contents.

The backup profile makes BookOrbit files a separate snapshot set. The file snapshot `c747f30c` was restored by `rustic-backup-restore-bookorbit-files.service` to `/var/lib/rustic-backup-validation/c747f30c`. Rustic restored 13 directories and zero files. The resulting tree included the BookOrbit books directory and app-data subdirectories, including `book-bucket`, `book-dock`, `covers`, `read-aloud`, and upload/temp directories. This matches the expected empty library; empty directories are valid.

The service IDs are explicit in `backup.nix`. For another snapshot, change the service `ExecStart` snapshot ID and destination selection, rebuild/activate, and verify the destination is new and isolated before starting it. Both restore services use the existing systemd credentials, `backup.toml`, rclone runtime config, and Rustic password file; secrets are not supplied as command-line arguments.

### PostgreSQL validation

The restored dumps were imported into the existing isolated containers, `backup-validation-bookorbit` and `backup-validation-miniflux`, through their local PostgreSQL sockets. No production database connection or production data directory was used. The dumps contain `DROP DATABASE` and `DROP ROLE`, so import them only into the isolated validation clusters.

The first import attempt correctly stopped because each validation cluster's application role owned its `postgres` and `template1` databases. In those validation containers only, ownership was transferred to the separate `postgres` superuser, then the imports were rerun with `ON_ERROR_STOP=1`:

```sh
sudo podman exec --user postgres backup-validation-bookorbit \
  psql -X -d postgres \
  -c 'ALTER DATABASE postgres OWNER TO postgres;' \
  -c 'ALTER DATABASE template1 OWNER TO postgres;'

sudo podman exec --user postgres backup-validation-miniflux \
  psql -X -d postgres \
  -c 'ALTER DATABASE postgres OWNER TO postgres;' \
  -c 'ALTER DATABASE template1 OWNER TO postgres;'

sudo cat /var/lib/rustic-backup-validation/35873a80/workspace/backup-staging/rustic/bookorbit.sql |
  sudo podman exec -i --user postgres backup-validation-bookorbit \
    psql -X -v ON_ERROR_STOP=1 -d postgres

sudo cat /var/lib/rustic-backup-validation/35873a80/workspace/backup-staging/rustic/miniflux.sql |
  sudo podman exec -i --user postgres backup-validation-miniflux \
    psql -X -v ON_ERROR_STOP=1 -d postgres
```

Both imports completed, creating schemas, loading data, and building indexes. Read-only per-public-table `COUNT(*)` comparisons between the live databases and validation databases matched for the reported tables; Miniflux's 14 public tables matched. No discrepancy was reported. The application file restore and SQL restore were tested separately; application-level startup against the validation databases was not part of this validation.

The existing validation containers and named volumes were retained. Do not delete or recreate them as part of routine validation. The configured backup timer remains disabled. A manual retention policy is now configured; it is not run automatically. The user has since completed a successful restore test on an empty NixOS machine. This confirms that backup data could be retrieved and restored in that test; it does not by itself establish a full application-level rebuild.

## Scheduling and retention

The daily timer is intentionally disabled. Retention is configured in `modules/nixos/storage/backup/retention.toml` and is applied only when you run `backup prune`:

| Snapshot interval | Retained points |
|---|---:|
| Daily | 7 |
| Weekly | 4 |
| Monthly | 3 |

Rustic applies the policy independently to snapshot groups, grouped here by host, label, and paths. This keeps the BookOrbit file snapshots and PostgreSQL dump snapshots on separate retention schedules. The keep rules overlap: a snapshot that qualifies as daily may also qualify as weekly or monthly, so the final number of retained snapshots is not necessarily 14 per group.

`backup prune` first runs Rustic's `forget --dry-run` and displays the snapshots that would be removed. It does not change the repository until you explicitly confirm. After confirmation it runs `forget --prune`, which removes snapshots outside the policy and reclaims data no longer referenced by retained snapshots. Pruning can take time and may require downloading and re-uploading partially used repository packs.

Backup, restore, and prune operations share an exclusive lock. If another Rustic operation is running, the command exits without starting; wait for it to finish and retry.

The retention policy is manual and the daily backup timer remains disabled. Do not enable the timer until:

1. the small test snapshot has been restored successfully;
2. the full backup has completed;
3. the repository has passed an integrity check;
4. the actual storage consumption and remaining quota are known;
5. a manual `backup prune` preview has been reviewed and the result is understood.

## Recovery notes

## Clean-machine recovery checklist

This is a sequence with explicit verification stops. Items marked **checkpoint** require operator confirmation; they are not established by the documentation alone.

1. Obtain NixOS installation media and install NixOS on replacement storage. The repository contains the `irkalla` hardware configuration, but its root, `/home`, `/nix`, and `/boot` filesystem UUIDs refer to the original disks. **Checkpoint:** identify replacement filesystems, update the local hardware configuration as needed, and confirm `/workspace` storage is available and mounted at its configured path. No installation command is prescribed here because the correct partitioning and mount layout are machine-specific.
2. Obtain access to GitHub and retrieve this repository, including its tracked encrypted `secrets/secrets.yaml`; then retrieve the locked flake inputs. **Checkpoint:** ensure the checkout contains the encrypted payload and flake lock and that network access can fetch the inputs. GitHub retrieval does not require SOPS credentials.
3. Sign in to Bitwarden from the replacement environment and retrieve the Filen login credentials and Rustic repository password. **Checkpoint:** this independent Bitwarden access path has not yet been demonstrated in a clean-machine exercise.
4. Sign in to Filen and download the age recovery identity. **Checkpoint:** the Filen-stored identity and both configured identities have previously been tested against the tracked payload, but retrieval following a clean-machine Bitwarden login has not been demonstrated.
5. Use an age/SOPS version supporting the configured `age1pq1` recipients and verify decryption without displaying plaintext:

   ```sh
   SOPS_AGE_KEY_FILE=/secure/path/sops-recovery.txt \
     sops decrypt --output /dev/null secrets/secrets.yaml
   ```

   **Checkpoint:** successful decryption with the Filen-retrieved identity has previously been reported. Repeat after retrieval and confirm exit status. Do not print decrypted YAML.
6. Recover the Filen API key from the SOPS payload using a protected editor or secret-handling workflow; do not send it to terminal output or logs. It is not independently stored in Bitwarden according to the current documented arrangement. Create the temporary rclone configuration using the procedure above. **Checkpoint:** verify that rclone can authenticate to the configured Filen backend; this clean-machine operation has not been tested.
7. Obtain Rustic and rclone from the NixOS configuration or compatible packages. Supply the Rustic repository password through a private password file and follow the installed Rustic help to configure/access the `rclone:filen:Backups/irkalla` repository. **Checkpoint:** the exact manual Rustic commands for clean-machine repository listing and restore have not been verified. Do not initialize the repository during recovery.
8. Select a snapshot by its ID and recorded paths after listing snapshots. Do not assume `latest` is the desired recovery point. **Checkpoint:** confirm the selected snapshot contains the needed database dumps and file paths before restoring.
9. Restore the BookOrbit books/app-data snapshot and the SQL dump snapshot to new, isolated destinations. The existing validation service IDs (`35873a80` for SQL and `c747f30c` for BookOrbit files) are historical examples only. **Checkpoint:** exact arbitrary-snapshot restore commands are not documented as clean-machine tested; Rustic 0.12.0 syntax is noted above, but verify the installed version help and destination behavior before use.
10. Install/deploy the NixOS configuration only after adapting hardware UUIDs and confirming `/workspace`. Provision the recovered age identity at `/var/lib/sops-nix/key.txt` with root ownership, mode `0400`, and a root-owned parent directory mode `0700`. Build and activate only after reviewing the resulting host configuration and service dependencies. **Checkpoint:** no clean-install deployment has been tested.
11. Restore each SQL dump only into a clean compatible database cluster: BookOrbit PostgreSQL 16 and Miniflux PostgreSQL 18. The dumps include destructive `DROP` statements. Existing import commands in the validation section apply to the retained isolated validation containers, not arbitrary replacement containers. **Checkpoint:** prepare and verify fresh-cluster import commands for the actual replacement deployment; do not reuse validation-container commands blindly.
12. Restore BookOrbit books and application data to `/workspace/services/bookorbit/books` and `/workspace/services/bookorbit/data/app`, with ownership and permissions appropriate to the configured containers. Start/rebuild services and verify database connectivity, BookOrbit library and account access, and Miniflux feed/login behavior. **Checkpoint:** application-level recovery has not been tested.

### Recovery dependency map

```text
NixOS installer ──> replacement host/storage ──> repository + flake inputs from GitHub
Bitwarden ──> Filen login ──> age recovery identity in Filen ──> decrypt SOPS payload
                                                       └──────> Filen API key
Bitwarden ──> Rustic repository password
Filen login + SOPS API key ──> temporary rclone config ──┐
Rustic password ─────────────────────────────────────────┴─> list/restore Rustic snapshots
Restored SQL + files + compatible clean services ──> application verification
```

The repository, NixOS installer, and Bitwarden access are independent starting points. The SOPS payload is accessible after GitHub retrieval but decrypting it depends on the Filen-retrieved age identity. Backup access then depends on both Filen/rclone authentication and the Rustic password. No documented recovery step inherently requires the original machine; the clean-machine exercise remains necessary to verify that assumption in practice.

### Remaining unverified operations

- Bitwarden recovery/login and retrieval of the two relevant entries from a clean machine.
- Filen login and retrieval of the age identity after that Bitwarden recovery.
- NixOS installation, flake input retrieval, storage adaptation, SOPS provisioning, and service activation on replacement hardware.
- Importing the dumps into fresh PostgreSQL 16 and 18 clusters in that environment.
- Combined application startup and functional verification with restored databases and BookOrbit files.

Previously tested: both configured SOPS identities and the Filen-stored age identity decrypted the tracked payload; on 2026-12-19 the SQL snapshot and BookOrbit file snapshot were restored separately on `irkalla`; SQL imports and row-count comparisons were performed in isolated validation containers. The user subsequently restored backup data successfully on an empty NixOS machine. A complete application-level disaster-recovery exercise, including clean PostgreSQL deployment and both applications running against the recovered data, remains unverified.

The repository password is required to decrypt Rustic backups. Preserve it independently of the host and Filen account, ideally in the same secure recovery process used for the SOPS recovery identity. Losing the Rustic repository password makes the backup contents unrecoverable.

Database recovery requires restoring each dump into a compatible PostgreSQL major version. The current BookOrbit database image is PostgreSQL 16; Miniflux uses PostgreSQL 18. Restore into a clean database cluster and review the dump before executing it because `pg_dumpall --clean` contains destructive drop statements.

A successful file restore does not by itself prove application recovery. A complete disaster-recovery exercise must also restore the databases, restore BookOrbit files, redeploy the NixOS configuration, provision SOPS identities, and verify both applications.
