# ADR-0003: Separate workspace storage for build activity

- Record created: 2026-12-16
- Historical changes: 2026-07-03, commits `8b113d6` and `abe05da`
- Status: Reconstructed historical record

## Context

The history includes “switched build directories to sata drive” and “added sandbox autoclearing”. The current workspace module mounts a separate filesystem at `/workspace`, places Nix build/temp paths there, and defines tmpfiles cleanup for build scratch directories.

## Decision

- **Confirmed:** build directories were moved to separate storage and sandbox cleanup was added; current configuration continues that arrangement under `/workspace`.
- **Inferred:** the separation is intended to keep build churn and temporary data off the main system filesystem. The current module comment says it offloads build churn.
- **Unknown:** the original capacity, performance, or hardware rationale and the intended behavior if the workspace device is unavailable.

## Alternatives

Not recorded in the available history.

## Consequences

Nix builds and configured temporary/cache paths depend on the workspace mount. Cleanup rules apply to build scratch trees, not service data. Persistent service data is also placed under `/workspace`, so it needs an independent backup plan.

## Historical evidence

- **Confirmed:** commit titles `8b113d6` and `abe05da`; current `modules/nixos/storage/workspace.nix`.
- **Unknown:** no commit message records the detailed operational tradeoffs.
