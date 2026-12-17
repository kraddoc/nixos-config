# ADR-0006: SOPS + age for service credentials

- Record created: 2026-12-16
- Status: Confirmed current maintainer decision

## Context

BookOrbit and Miniflux previously had credentials directly in their NixOS service modules. Those values were treated as compromised. The current service modules refer to runtime secret files, sops-nix is integrated, an encrypted payload is tracked in the repository, and a post-quantum age recipient is configured. The maintainer has confirmed that the previously exposed credentials have since been rotated.

## Decision

- **Confirmed:** use SOPS to encrypt YAML secrets, age recipients for encryption/decryption, and sops-nix for NixOS runtime provisioning.
- **Confirmed:** rotate the BookOrbit and Miniflux credentials that were previously exposed in Nix source. Rotation has been completed.
- **Confirmed:** keep the host's age private identity outside the repository and Nix store; store only public recipients in the repository.
- **Confirmed:** do not treat credential rotation as equivalent to Git-history cleanup. Historical copies may remain in Git history, clones, backups, or old system generations.
- **Unknown:** whether other secret-management options were compared; no comparison or rationale beyond the explicit maintainer choice was recorded.

## Alternatives

No alternatives were recorded in the maintainer decision. No other secret-management solution is selected by this record.

## Consequences

Secret values are provisioned at activation under `/run/secrets` and consumed by BookOrbit and Miniflux through mounted files. The NixOS host expects its private age identity at `/var/lib/sops-nix/key.txt`; the repository does not establish whether that identity is currently provisioned correctly on the host. The current creation rule shows one configured recipient; a separately stored recovery identity and tested recovery process are not established by the repository contents.

Service units require sops-nix secret installation and cannot start successfully until the encrypted payload can be decrypted and its runtime files are provisioned. Runtime processes can still read secret files and may retain values in memory.

The implementation and setup steps are described in [secrets](../secrets.md); current service and storage relationships are described in [operations](../operations.md).

## Historical evidence

- **Confirmed:** the maintainer explicitly selected SOPS, age, and sops-nix for the current migration and excluded automatic rotation and history rewriting as part of that migration.
- **Confirmed:** the prior BookOrbit and Miniflux modules contained credential settings; the current modules use runtime file paths.
- **Confirmed:** the maintainer subsequently reported rotating the previously exposed credentials.
- **Unknown:** the historical motivation for initially placing credentials in source, the alternatives considered for this migration, and any broader secret-management roadmap.
