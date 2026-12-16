# ADR-0006: SOPS + age for service credentials

- Record created: 2026-12-16
- Status: Confirmed current maintainer decision

## Context

BookOrbit and Miniflux previously had credentials directly in their NixOS service modules. Those values are treated as compromised. The current service modules now refer to runtime secret files, and sops-nix is integrated, but age recipients, the host identity, and the encrypted payload still require setup.

## Decision

- **Confirmed:** use SOPS to encrypt YAML secrets, age recipients for encryption/decryption, and sops-nix for NixOS runtime provisioning.
- **Confirmed:** migrate the existing BookOrbit and Miniflux credentials without rotating them as part of this change.
- **Confirmed:** keep the host's age private identity outside the repository and Nix store; store only public recipients in the repository.
- **Confirmed:** handle credential rotation and Git-history remediation separately.
- **Unknown:** whether other secret-management options were compared; no comparison or rationale beyond the explicit maintainer choice was recorded.

## Alternatives

No alternatives were recorded in the maintainer decision. No other secret-management solution is selected by this record.

## Consequences

Secret values are provisioned at activation under `/run/secrets` and consumed by BookOrbit and Miniflux through mounted files. The NixOS host requires its private age identity at `/var/lib/sops-nix/key.txt`, while maintainers need a separate recovery identity. Service units require sops-nix secret installation and cannot start successfully until the encrypted payload and host identity are provisioned. Runtime processes can still read secret files and may retain values in memory.

The implementation and setup steps are described in [secrets](../secrets.md); current service and storage relationships are described in [operations](../operations.md).

## Historical evidence

- **Confirmed:** the maintainer explicitly selected SOPS, age, and sops-nix for the current migration and excluded automatic rotation and history rewriting.
- **Confirmed:** the prior BookOrbit and Miniflux modules contained credential settings; the current modules use runtime file paths.
- **Unknown:** the historical motivation for initially placing credentials in source, the alternatives considered for this migration, and any broader secret-management roadmap.
