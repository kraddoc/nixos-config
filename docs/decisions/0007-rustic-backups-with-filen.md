# ADR-0007: Rustic backups with Filen storage

- Record created: 2026-12-19
- Status: Accepted; implemented and operationally validated on `irkalla`

## Context

The host needs an off-site backup path for selected application data and database contents. Filen was selected as the storage provider, with a free-plan quota of 10 GB. The available rclone package in the NixOS package set includes the Filen backend; the Filen CLI package is available for obtaining the API key.

The backup implementation is maintained as a NixOS storage submodule under `modules/nixos/storage/backup/`. Its operational guide is [Backup and recovery](../backup-recovery.md).

## Decision

- Use **Rustic** as the backup engine rather than Restic.
- Use **Filen** as the off-site storage provider, accessed through **rclone's Filen backend**.
- Use Rustic for repository encryption, deduplication, snapshots, restore, retention, and repository checks.
- Obtain the Filen API key through the Filen CLI; use rclone to access the remote repository.
- Store Filen account credentials, the API key, and the independent Rustic repository password in SOPS-managed secrets. Do not store these values in the Nix configuration or repository in plaintext.
- Back up BookOrbit books and application data plus logical PostgreSQL dumps for BookOrbit and Miniflux. Do not copy live PostgreSQL data directories.
- Enable the module for `irkalla`; keep the reusable module options disabled by default when imported elsewhere.
- Schedule daily backups and separate weekly retention pruning on `irkalla`.
- Retain 7 daily, 4 weekly, and 3 monthly snapshots per host/label/path group.

## Alternatives

- **Restic:** considered, but Rustic was selected as the backup engine.
- **Another storage provider:** not selected; Filen's available free quota and rclone integration informed the choice.
- **No off-site backup:** rejected in favor of establishing a recoverable off-site copy.

No further comparative evaluation or rationale was recorded.

## Consequences

Rustic's repository password is separate from the SOPS age identity and Filen credentials. It must be preserved independently; losing it makes the encrypted Rustic repository unrecoverable.

SOPS protects the credentials used by the host, but it does not remove the need for an independent recovery path. Disaster recovery depends on access to the Filen account, the SOPS recovery identity, and the Rustic repository password. These materials must remain available independently of the host and the backup repository.

The 10 GB quota constrains the backup scope and makes ongoing measurement necessary. Pruning is separated from daily backups because remote repository maintenance can require downloading and re-uploading partially used packs. Scheduled pruning applies the configured retention policy automatically; the manual command retains an interactive preview and confirmation.

The implementation has been exercised on the host: backups completed, snapshots were restored to isolated destinations, SQL dumps were imported into isolated PostgreSQL validation containers, and row-count comparisons matched for the reported tables. The maintainer also confirmed a successful recovery exercise on an empty NixOS machine. These tests establish that backup data could be retrieved and restored; they do not establish a fully automated rebuild or application-level cutover.

## Historical evidence

- **Confirmed:** the maintainer selected Rustic over Restic.
- **Confirmed:** the Filen free account quota was stated as 10 GB.
- **Confirmed:** rclone's Filen backend and the Filen CLI package were identified as available in nixpkgs.
- **Confirmed:** the maintainer approved the Rustic + Filen approach and requested that the decision be recorded in the repository's ADRs.
- **Confirmed:** the host backup, restore, pruning, and recovery workflows were exercised before enabling the timers.
- **Unknown:** any further performance, reliability, or cost comparison between backup engines or storage providers.
