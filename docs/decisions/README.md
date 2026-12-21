# Architecture decision records

These records preserve decisions with evidence. Historical records reconstruct implementation changes from Git history and distinguish evidence from rationale; a commit that proves a change does not necessarily prove why it was made. Current records capture explicit maintainer decisions and are not presented as historical rationale.

## Confidence labels

- **Confirmed:** directly stated by a maintainer, visible in source, or explicitly evidenced by a historical commit/diff.
- **Inferred:** a plausible interpretation of the implementation or history, not a recorded rationale.
- **Unknown:** the available evidence does not establish it.

Each ADR uses the same sections: context, decision, alternatives, consequences, and historical evidence. “Not recorded” means no alternative or rationale is invented after the fact.

## Records

- [ADR-0001: Flakes and Home Manager as the configuration foundation](0001-flakes-and-home-manager.md)
- [ADR-0002: Explicit host and Flake Parts composition](0002-host-and-flake-parts-composition.md)
- [ADR-0003: Separate workspace storage for build activity](0003-workspace-build-storage.md)
- [ADR-0004: Miniflux replaces FreshRSS](0004-miniflux-replaces-freshrss.md)
- [ADR-0005: Podman OCI containers for self-hosted services](0005-podman-oci-services.md)
- [ADR-0006: SOPS + age for service credentials](0006-sops-age-secrets.md)
- [ADR-0007: Rustic backups with Filen storage](0007-rustic-backups-with-filen.md)
- [ADR-0008: Trusted-LAN ingress for published self-hosted services](0008-trusted-lan-service-ingress.md)
- [ADR-0009: Automated flake validation as a merge gate](0009-automated-flake-validation.md)
- [ADR-0010: Container readiness and persistent-service dependencies](0010-container-readiness-and-storage-dependencies.md)
- [ADR-0011: Explicit container image updates and guarded rollback](0011-explicit-container-image-updates.md)
- [ADR-0012: Operational visibility through native systemd and existing CLIs](0012-operational-visibility.md)
- [ADR-0013: NixOS maintenance through the system CLI](0013-system-cli-nixos-maintenance.md)

## Current maintainer direction

These are current confirmed instructions, not reconstructed historical rationale:

- Keep one agent-neutral root `AGENTS.md`; do not add agent-specific instruction files.
- Design toward multi-host support without broad refactoring in unrelated work.
- Keep application container `latest` tags intentional.
- Use SOPS + age with sops-nix for service credentials. The encrypted payload and recipient configuration are present in the repository; the host private identity must be provisioned securely on the host and recovery arrangements should be verified before relying on them.
