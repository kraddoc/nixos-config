# ADR-0007: Rustic backups with Filen storage

- Record created: 2026-12-19
- Status: Accepted; implementation and operational validation pending

## Context

The host needs an off-site backup path for selected application data and database contents. Filen was selected as the storage provider, with a free-plan quota of 10 GB. The available rclone package in the NixOS package set is 1.76.1 and includes the Filen backend; the Filen CLI package is available for obtaining the API key.

The backup implementation is being introduced as an optional NixOS storage module. Its configuration and operational guide are part of the accompanying change in [PR #5](https://github.com/kraddoc/nixos-config/pull/5).

## Decision

- Use **Rustic** as the backup engine rather than Restic.
- Use **Filen** as the off-site storage provider, accessed through **rclone's Filen backend**.
- Use Rustic for repository encryption, deduplication, snapshots, restore, and repository checks.
- Obtain the Filen API key through the Filen CLI; use rclone to access the remote repository.
- Store Filen account credentials, the API key, and the independent Rustic repository password in SOPS-managed secrets. Do not store these values in the Nix configuration or repository in plaintext.
- Back up the selected BookOrbit files/application data and logical PostgreSQL dumps. The exact paths and commands are defined in the backup module and its Rustic configuration.
- Keep the backup module disabled by default. Keep the systemd timer disabled until manual backup, restore, integrity, and quota checks have succeeded.
- Defer retention and pruning policy until actual backup size and growth are measured against Filen's 10 GB quota.

## Alternatives

- **Restic:** considered, but Rustic was selected as the backup engine.
- **Another storage provider:** not selected; Filen's available free quota and rclone integration informed the choice.
- **No off-site backup:** rejected in favor of establishing a recoverable off-site copy.

No further comparative evaluation or rationale was recorded.

## Consequences

Rustic's repository password is separate from the SOPS age identity and Filen credentials. It must be preserved independently; losing it makes the encrypted Rustic repository unrecoverable.

SOPS protects the credentials used by the host, but it does not remove the need for an independent recovery path. Disaster recovery must account for access to the Filen account, the SOPS recovery identity, and the Rustic repository password. These dependencies should not be assumed to be recoverable from the backup repository itself.

The 10 GB quota constrains the initial backup scope and makes measurement necessary before choosing retention or enabling automatic runs. The initial implementation therefore provides manual operations first and leaves scheduled execution disabled.

The decision is accepted, but the implementation has not yet been established as operationally correct. Rustic configuration and command syntax, rclone's Filen authentication, systemd ordering, database dump permissions, and a real restore must be validated on the host before enabling scheduled backups.

Operational instructions and the current backup scope are documented in [backup and recovery](../backup-recovery.md). The implementation is in [the optional backup module](../../modules/nixos/storage/backup.nix).

## Historical evidence

- **Confirmed:** the maintainer selected Rustic over Restic.
- **Confirmed:** the Filen free account quota was stated as 10 GB.
- **Confirmed:** rclone 1.76.1 and the Filen CLI package were identified as available in nixpkgs.
- **Confirmed:** the maintainer approved the Rustic + Filen approach and requested that the decision be recorded in the repository's ADRs.
- **Unknown:** any further performance, reliability, or cost comparison between backup engines or storage providers.
