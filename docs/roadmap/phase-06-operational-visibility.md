## Phase 6 — Operational visibility

**Status: Complete**

Phase 6 is merged, activated, and runtime-verified on Irkalla. The implementation provides a compact, read-only overview of host health and backup state without introducing a separate monitoring stack.

### Implementation and verification record

- [x] Add a read-only `system status` overview for failed units, storage/mounts, containers, backups, and journal usage.
- [x] Extend `backup status` with backup freshness, timer state and scheduling, last prune and integrity-check outcomes, repository availability, snapshot count, and latest snapshot.
- [x] Schedule the existing Rustic integrity-check service weekly with a persistent systemd timer.
- [x] Update operational and backup documentation; record the architecture in [ADR-0012](../decisions/0012-operational-visibility.md).
- [x] Merge the implementation in [PR #14](https://github.com/kraddoc/nixos-config/pull/14), merge commit `15f8268a200b8985bdd6734ba870ccdc84550df5`.
- [x] Correct the Rustic JSON snapshot query in [PR #15](https://github.com/kraddoc/nixos-config/pull/15), merge commit `8dc53eb0619a70a42a1a72944af6b0219d4447d7`. Rustic rejects the mutually exclusive combination of `--all` and `--json`.
- [x] Correct privilege escalation in [PR #16](https://github.com/kraddoc/nixos-config/pull/16), merge commit `8be1ff771166a7d51870e1052d70cefee6721b04`. The command now uses NixOS's privileged wrapper at `/run/wrappers/bin/sudo`, rather than the unprivileged Nix-store executable.
- [x] Pass PR CI run [50763125304](https://github.com/kraddoc/nixos-config/actions/runs/50763125304) for PR #16, including formatting, static analysis, flake evaluation, and the Irkalla toplevel build.
- [x] Rebuild and activate the merged configuration on Irkalla (maintainer-confirmed).
- [x] Runtime-verify that `system status` runs as an ordinary user, requests sudo authentication when needed, and returns the status report.
- [x] Runtime-verify that Rustic repository/snapshot status no longer fails and that the unified report works end to end (maintainer-confirmed, 2026-12-21).

The PR CI run passed (run [50763125304](https://github.com/kraddoc/nixos-config/actions/runs/50763125304)). The separate post-merge push run [50765062053](https://github.com/kraddoc/nixos-config/actions/runs/50765062053) was still in progress when this document was updated; runtime verification was independently confirmed by the maintainer.

### Completion criteria

- Important failures are discoverable without assembling multiple commands.
- Backup freshness, schedule, repository access, and maintenance outcomes are visible.
- The integrity check runs automatically and its result is inspectable.
- Operational information is useful without unnecessary maintenance overhead.
- The merged configuration is activated and the status workflows are runtime-verified.

The implementation deliberately reuses systemd, the journal, Podman, Rustic, and the existing specialized CLIs. No monitoring daemon, database, metrics collector, notification service, or journald retention policy is introduced. Redlib remains reported as running without a native health probe; a separate host-side HTTP probe was not adopted.
---
