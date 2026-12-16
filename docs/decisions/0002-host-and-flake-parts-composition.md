# ADR-0002: Explicit host and Flake Parts composition

- Record created: 2026-12-16
- Historical change: 2026-12-14, commit `221558f`
- Status: Reconstructed historical record

## Context

Before this change, system modules lived under `modules/system/`. The commit introduced `flake/parts/`, `hosts/irkalla/default.nix`, and the `modules/nixos/` hierarchy, and added an architecture guide.

## Decision

- **Confirmed:** the repository was reorganized around Flake Parts, an explicit host entry point, and a NixOS module tree.
- **Inferred:** the structure creates a clearer boundary between flake outputs, host composition, and module responsibilities.
- **Unknown:** the historical motivation for the exact directory split and whether additional hosts were anticipated at the time.

The current maintainer has separately confirmed that future architecture should support multiple hosts. That is current direction, not evidence of the 2026 historical motivation.

## Alternatives

Not recorded in the available history.

## Consequences

The flake's active host and output composition can be traced through explicit imports. Current shared modules still contain host-specific values; multi-host support is a direction, not a completed refactor.

## Historical evidence

- **Confirmed:** commit `221558f` adds the Flake Parts files and host entry point and renames/moves the module tree.
- **Unknown:** the commit title does not explain why the refactor was made.
