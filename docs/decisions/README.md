# Architecture decision records

These records reconstruct decisions from the implementation and Git history. They distinguish evidence from rationale; a commit that proves a change does not necessarily prove why it was made.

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

## Current maintainer direction

These are current confirmed instructions, not reconstructed historical rationale:

- Keep one agent-neutral root `AGENTS.md`; do not add agent-specific instruction files.
- Design toward multi-host support without broad refactoring in unrelated work.
- Keep application container `latest` tags intentional.
- Handle secret management in a separate task without selecting a solution here.
