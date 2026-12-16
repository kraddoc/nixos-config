# ADR-0001: Flakes and Home Manager as the configuration foundation

- Record created: 2026-12-16
- Historical change: 2026-06-18, commit `ebde0ae`
- Status: Reconstructed historical record

## Context

The initial repository commit is titled “Initial commit: NixOS config with flakes + home-manager”. Its file list includes `flake.nix`, `flake.lock`, NixOS module aggregators, and Home Manager modules.

## Decision

- **Confirmed:** the repository was established around Nix flakes and Home Manager from its initial recorded commit.
- **Unknown:** why these technologies were selected and what alternatives were considered.

## Alternatives

Not recorded in the available history.

## Consequences

The current system and user configuration are evaluated through one flake. External inputs are declared in `flake.nix` and resolved through `flake.lock`.

## Historical evidence

- **Confirmed:** commit `ebde0ae`, title and initial file list.
- **Inferred:** the initial structure was intended to keep system and user configuration in one versioned configuration; the commit establishes the structure but does not state this motivation.
- **Unknown:** original goals beyond the commit title.
