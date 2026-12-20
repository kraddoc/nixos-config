# ADR-0006: SOPS + age for service credentials

- Record created: 2026-12-16
- Status: Confirmed current maintainer decision; updated 2026-12-20

## Context

BookOrbit and Miniflux previously had credentials directly in their NixOS service modules. Those values were treated as compromised. The current service modules refer to runtime secret files, sops-nix is integrated, an encrypted payload is tracked in the repository, and native post-quantum age recipients are configured. The maintainer has confirmed that the previously exposed credentials have since been rotated.

## Decision

- **Confirmed:** use SOPS to encrypt YAML secrets, age recipients for encryption/decryption, and sops-nix for NixOS runtime provisioning.
- **Confirmed:** rotate the BookOrbit and Miniflux credentials that were previously exposed in Nix source. Rotation has been completed.
- **Confirmed:** keep private identities outside the repository and Nix store; store only public recipients in the repository.
- **Confirmed:** the SOPS creation rule contains two independently generated native post-quantum age recipients: a primary host identity and a separate recovery identity.
- **Confirmed:** the primary identity at `/var/lib/sops-nix/key.txt` and the recovery identity have both been tested successfully against the tracked encrypted payload. The recovery identity retrieved from Filen was also tested successfully.
- **Unknown:** whether other secret-management options were compared; no comparison or rationale beyond the explicit maintainer choice was recorded.

## Alternatives

No alternatives were recorded in the maintainer decision. No other secret-management solution is selected by this record.

## Consequences

Secret values are provisioned at activation under `/run/secrets` and consumed by BookOrbit and Miniflux through mounted files. The NixOS host expects its primary private age identity at `/var/lib/sops-nix/key.txt`. The separately generated recovery identity is stored off-host in Filen; the downloaded recovery copy has been tested against the tracked encrypted payload.

For disaster recovery, Bitwarden is the intended independent store for Filen login credentials and the Rustic repository password. Accessing Bitwarden and retrieving those entries from a clean replacement machine has not yet been explicitly demonstrated; intended storage does not prove retrievability. See [secrets](../secrets.md) and [backup and recovery](../backup-recovery.md) for the current recovery dependencies and procedures.

Service units require sops-nix secret installation and cannot start successfully until the encrypted payload can be decrypted and its runtime files are provisioned. Runtime processes can still read secret files and may retain values in memory.

The implementation and setup steps are described in [secrets](../secrets.md); current service and storage relationships are described in [operations](../operations.md).

## Historical evidence

- **Confirmed:** the maintainer explicitly selected SOPS, age, and sops-nix for the current migration and excluded automatic rotation and history rewriting as part of that migration.
- **Confirmed:** the prior BookOrbit and Miniflux modules contained credential settings; the current modules use runtime file paths.
- **Confirmed:** the maintainer subsequently reported rotating the previously exposed credentials.
- **Confirmed:** the current [secrets documentation](../secrets.md) records two independent native post-quantum age recipients and successful decryption tests with the primary and recovery identities, including a recovery identity retrieved from Filen.
- **Unknown:** the historical motivation for initially placing credentials in source, the alternatives considered for this migration, and any broader secret-management roadmap.
