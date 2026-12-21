# ADR-0013: NixOS maintenance through the system CLI

**Status:** Accepted  
**Date:** 2026-12-21  
**Confidence:** Confirmed

## Context

The repository already provides project-native operational commands for system status, service lifecycle management, and backups. NixOS maintenance was instead exposed through Home Manager's `nh` module and shell aliases. In particular, the `nxupd` alias combined flake input updates with system activation, bypassing the repository's feature-branch, pull-request, and CI workflow.

The Home Manager setting scheduled `nh clean user --keep-since 4d --keep 5`, which applied to user profiles. The separate `nxcl` alias ran `nh clean all --keep 5`, which targeted all profiles without the age limit. The cleanup implementation also manages profile generations and auxiliary garbage-collection roots, not merely unreachable store paths.

## Decision

Expose NixOS maintenance through the existing `system` CLI:

- `system update` updates flake inputs on a non-main Git branch and changes `flake.lock` only.
- `system build` builds the checked-out `irkalla` configuration without activation.
- `system switch` builds and activates the checked-out configuration without updating inputs.
- `system generations` lists installed system profile generations without claiming that every generation has a valid bootloader entry.
- `system rollback` activates the previous generation; an explicit generation number selects another installed generation. Both require interactive confirmation.
- `system clean` previews cleanup; `system clean --apply` requires explicit confirmation.

Remove the `nxsw`, `nxupd`, and `nxcl` aliases and the Home Manager `programs.nh` configuration. Retain `nh` only as an internal cleanup implementation dependency because its cleanup operation manages auxiliary GC roots as well as profile generations and store garbage collection. The automatic Home Manager cleanup timer is removed; cleanup becomes an explicit operator action.

Make `system clean` a deliberate, manual all-profile cleanup using both existing retention bounds: keep five generations per profile and all generations newer than four days. Preview first and require exact interactive confirmation before applying. This combines the more conservative retention limits while removing the automatic Home Manager user-only cleanup timer. Do not conflate Nix profile generations, systemd-boot entries, and store garbage collection.

## Alternatives

- Keep `nh` as the user-facing system management interface: rejected because the repository's existing `system` command is the intended operational entry point.
- Replace cleanup with bare `nix-collect-garbage`: rejected because that does not provide equivalent auxiliary GC-root cleanup.
- Automatically update inputs during activation: rejected because it bypasses review and CI.
- Automatically prune systemd-boot entries through a separate configuration limit: rejected because bootloader entry retention is distinct from Nix generation and store retention.

## Consequences

The maintenance interface is consistent with the existing operational CLIs, and input updates are separated from activation. Cleanup is no longer scheduled automatically; the operator previews and explicitly confirms it. The `nh` executable is not exposed as the primary command or configured through Home Manager, but remains in the system CLI's runtime closure for cleanup.

Generation listings describe the NixOS system profile only. They do not prove bootability; systemd-boot entries and ESP files require separate inspection. Runtime activation, rollback, and bootloader verification must be performed on Irkalla after merge.

## Evidence

- Existing aliases and Home Manager configuration were inspected in the default branch.
- Existing `system`, `services`, and `backup` CLI conventions were inspected.
- Nix documentation distinguishes profile-generation deletion from store garbage collection and warns that deleting generations can make rollbacks impossible.
