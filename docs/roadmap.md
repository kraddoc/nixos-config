# System update roadmap

**Host:** `irkalla`  
**Repository:** [kraddoc/nixos-config](https://github.com/kraddoc/nixos-config)  
**Last reviewed:** 2026-12-21

This document is the persistent project tracker for system reliability, recoverability, security, validation, and operational maintainability. It is intended to be updated as work is proposed, implemented, tested, merged, and activated.

The repository and runtime evidence remain authoritative for implementation details. This roadmap is a status index and planning record, not a substitute for module documentation, operational procedures, or ADRs.

## How to maintain this roadmap

For each phase, distinguish these states:

- **Pending:** work has not started.
- **In progress:** work is underway on a feature branch or in an agreed investigation.
- **Implemented:** the change exists in a branch or commit, but may not yet be merged.
- **Merged:** the change is part of the default branch.
- **Activated:** the relevant configuration has been deployed to the host.
- **Verified:** the expected behavior has been tested, with evidence recorded.

A phase may be called complete when its stated completion criteria are met and the relevant merged/runtime evidence is recorded. Do not treat a successful evaluation as a successful build, a successful build as activation, or activation as runtime verification.

When updating this file:

1. Reconcile status with the current default branch, relevant PRs, documentation, and runtime evidence.
2. Record meaningful changes and dates; do not infer activation or testing from a merge.
3. Keep deferred considerations visible without treating them as active tasks.
4. Update the relevant operational documentation alongside implementation.
5. Record significant architectural choices in an ADR.
6. Keep detailed procedures in their subject-specific documents; avoid duplicating them here.

## Overall status

| Phase | Scope | Status |
|---|---|---|
| 1 | Secrets and recovery | Complete |
| 2 | Backups and disaster recovery | Complete |
| 3 | Network hardening | Complete |
| 4 | CI and configuration validation | Complete |
| 5 | Service lifecycle and management | Complete |
| 6 | Operational visibility | Complete |

---

## Phase 1 — Secrets and recovery

**Status: Complete**

See [Secrets and credentials](secrets.md).

Recorded implementation and verification:

- SOPS integration and encrypted service secrets are present.
- Two independent native post-quantum age identities are configured as recipients.
- The primary host identity was tested successfully.
- The recovery identity was tested successfully.
- The recovery identity retrieved from Filen was tested successfully.
- Private identities are kept outside the repository and Nix store.
- Runtime secret delivery through sops-nix is documented.

**Residual operational observation:** independent retrieval of Bitwarden credentials from a clean replacement machine was not explicitly demonstrated in the secrets documentation. Retain this as an observation, not an open Phase 1 task.

## Phase 2 — Backups and disaster recovery

**Status: Complete**

See [Backup and recovery](backup-recovery.md).

Recorded implementation and verification:

- Rustic is deployed with Filen through rclone.
- Backup scope and PostgreSQL logical dump strategy are documented.
- Daily backups and weekly pruning are scheduled.
- Retention is configured for 7 daily, 4 weekly, and 3 monthly snapshots.
- Interactive, isolated restore workflow is implemented.
- BookOrbit files and PostgreSQL dumps were restored independently.
- SQL imports were validated in separate PostgreSQL containers.
- Reported table row counts matched.
- A recovery exercise on an empty NixOS machine successfully retrieved and restored backup data.
- Integrity checks, quota monitoring, and clean-machine recovery steps are documented.

**Known limitation:** complete automated bare-metal recovery and application cutover are not implemented. Replacement hardware configuration, service reconstruction, and application-level validation remain operator tasks. This limitation does not invalidate completion of the backup and recovery phase.

## Phase 3 — Network hardening

**Status: Complete**

See [System operations — Ports and network exposure](operations.md#ports-and-network-exposure) and [ADR-0008](decisions/0008-trusted-lan-service-ingress.md).

**Merged:** PR [#6 — Restrict self-hosted services to trusted LAN clients](https://github.com/kraddoc/nixos-config/pull/6)  
**Merge commit:** `974204393d11ff68312a937dc38555c06722fa5e`  
**Activated and runtime-tested:** maintainer confirmed the merged configuration was switched and expected behavior was observed.

Implemented:

- Dedicated nftables forwarding guard for Podman-published services.
- Redlib, Miniflux, and BookOrbit restricted to loopback and Irkalla's LAN address.
- Shared trusted-client allowlist.
- Guest Wi-Fi isolation retained at router level.
- Steam Remote Play automatic firewall openings removed.
- No router port forwarding introduced.
- ADR-0008 and operational documentation added.

Deferred considerations:

- Verify qBittorrent's UPnP dependency before changing router UPnP settings.
- Reconsider smart TV access after Jellyfin is installed.

Do not reopen this phase without a concrete regression or new requirement.

## Phase 4 — CI and configuration validation

**Status: Complete**

The purpose of this phase is to catch configuration mistakes before they are merged into main. The checks validate source formatting, common Nix issues, flake evaluation, and whether the Irkalla system configuration can be built. They do not test runtime service behavior and do not deploy the host.

### Existing baseline

The repository already provides:

- nixfmt-tree as its flake formatter and in the development shell.
- statix and deadnix in the development shell.
- checks.nixos-irkalla, which exposes the Irkalla system toplevel derivation.
- Local workflow documentation in [workflows](workflows.md).

Before this phase, the formatter and static-analysis tools were not declared as flake checks, and no GitHub Actions workflow existed.

### Selected implementation

- Add named flake checks for formatting (`treefmt --ci`), Statix, and Deadnix, using packages from the flake's locked nixpkgs.
- Disable only Statix's `repeated_keys` style rule because it flags intentional dotted NixOS module option paths; keep all other rules enabled.
- Preserve the existing `nixos-irkalla` system build check.
- Make `nix flake check` the canonical command that evaluates and builds all four checks.
- Add GitHub Actions for pull requests, pushes to main, and manual runs. CI will run the same full flake check on ubuntu-24.04.
- Pin third-party Actions to immutable commit SHAs and configure Dependabot to propose updates.
- Keep CI read-only: no secrets, deployment credentials, system activation, or extra cache service.

### Implementation checklist

- [x] Reinspect the current flake, development shell, agent instructions, and local workflow.
- [x] Select named flake checks and the full-build-on-every-PR policy.
- [x] Add named formatting, Statix, and Deadnix flake checks (evaluation and build verification pending CI).
- [x] Add the GitHub Actions workflow and pinned action update configuration.
- [x] Update local workflow instructions, contributor guidance, and this roadmap.
- [x] Run CI on the pull request and resolve implementation and baseline findings; all four checks passed on PR #8 (2026-12-20).
- [x] Configure `Nix flake checks` as a required status check in the active `Default` ruleset for `main`.

### CI evidence

- Pull-request CI run [50632796917](https://github.com/kraddoc/nixos-config/actions/runs/50632796917) on commit `a348103041a543116704dd7ed7a4392824ff21bb` completed successfully on 2026-12-20.
- The run passed formatting, Statix, Deadnix, and the Irkalla system toplevel build.
- PR [#8](https://github.com/kraddoc/nixos-config/pull/8) was merged on 2026-12-20 as merge commit `f027871d3bcd4641b180881ce971015604c546cd`.
- Post-merge CI run [50635068870](https://github.com/kraddoc/nixos-config/actions/runs/50635068870) on the merge commit completed successfully; all four checks passed again.
- The active repository `Default` ruleset applies to `main` and requires the `Nix flake checks` status.

### Completion criteria

- Formatting, Statix, and Deadnix run as named flake checks.
- The existing Irkalla system toplevel builds successfully.
- GitHub Actions runs the complete check on every pull request and push to main.
- The CI result is configured as a required check for merging.
- Local instructions and CI behavior agree, and the result is documented.

## Phase 5 — Service lifecycle and management

**Status: Complete**

The first implementation slice was merged in PR [#10 — Improve container readiness and storage dependencies](https://github.com/kraddoc/nixos-config/pull/10), merge commit `0b18fae00b6d5c0fc74742a939681ec428e35082`, and the maintainer confirmed the merged configuration was switched on Irkalla (2026-12-20). A controlled `nixos-rebuild test` activation and runtime verification preceded the merge; the permanent switch is now also confirmed.

### Implementation and verification record

Implemented on the feature branch:

- [x] Add Podman health checks and health-based initial readiness for BookOrbit, BookOrbit PostgreSQL, Miniflux, and Miniflux PostgreSQL.
- [x] Give health-based systemd starts finite timeouts.
- [x] Require the `/workspace` mount for containers with persistent bind mounts, guard against starting when the mount point is not mounted, and bind their lifecycle to `workspace.mount`.
- [x] Make both BookOrbit containers explicitly require the custom network-creation unit.
- [x] Document the probes, readiness semantics, mount-loss behavior, BookOrbit network recovery, and operational diagnostics in [System operations](operations.md#startup-readiness-and-health-checks).
- [x] Add CI assertions against the evaluated systemd unit text for health notification, startup timeouts, and persistent mount dependencies.
- [x] Record the readiness and dependency policy in [ADR-0010](decisions/0010-container-readiness-and-storage-dependencies.md).

Evidence and remaining checks:

- [x] Confirm PR CI passes formatting, static analysis, generated-unit assertions, evaluation, and the system toplevel build after the mount-lifecycle refinement (run [50654363813](https://github.com/kraddoc/nixos-config/actions/runs/50654363813), 2026-12-20).
- [x] Confirm post-merge CI after PR #11: run [50657256912](https://github.com/kraddoc/nixos-config/actions/runs/50657256912) completed successfully.
- [x] Confirm post-merge CI after PR #12: run [50662423903](https://github.com/kraddoc/nixos-config/actions/runs/50662423903) completed successfully.
- [x] Inspect the generated units on Irkalla: all four use `Type=notify`, `NotifyAccess=all`, and finite start timeouts; the three persistent units contain `BindsTo=workspace.mount`, `RequiresMountsFor=/workspace`, and `ConditionPathIsMountPoint=/workspace`.
- [x] Verify on Irkalla that all four Podman health checks pass with the currently installed images and all four systemd units reach active/running state. Image IDs and digests remained unchanged during the controlled test.
- [x] Test Miniflux's first-time PostgreSQL initialization and application migrations against an isolated disposable PostgreSQL 18 data set. The exact locally installed images were used without pulling; Miniflux reached schema version `137`, matching the live instance, created the initial administrator, and remained healthy after restart. The test containers, network, credentials, and data were removed by the test cleanup (maintainer-reported output, 2026-12-20).
- [x] Test BookOrbit's first-time PostgreSQL 16 initialization and application migrations against an isolated disposable data set. The exact locally installed app and database images were used without pulling; PostgreSQL initialized successfully, BookOrbit reached healthy state, and the database contained 185 migration records and 198 public application tables. Installed extensions were `pg_trgm`, `plpgsql`, `unaccent`, `uuid-ossp`, and `vector`. BookOrbit remained healthy after restart against the same disposable database; no production data or service units were touched (maintainer-reported output, 2026-12-20).
- [x] Close the failure-injection investigation without disrupting live services. The health-notification path was verified with an isolated disposable PostgreSQL container; additional delayed-start, process-exit, unhealthy-transition, and mount-deactivation injection was deliberately deferred rather than performed against production.
- [x] Inspect the exact Nachtalb Redlib image: it has no native health check and its distroless image lacks the upstream probe utility. Leave the container unchanged; the operational status commands report it as running without a native probe. A separate host-side HTTP probe was not adopted.
- [x] Implement the `services` management CLI with a manifest generated from the evaluated OCI container configuration; add status, health-check, explicit application update, database update, and application rollback commands.
- [x] Separate explicit image acquisition from ordinary service restarts: retain floating tags, use `pull = "missing"`, and document the operator-controlled update workflow in [System operations](operations.md#service-lifecycle-and-image-management) and [ADR-0011](decisions/0011-explicit-container-image-updates.md).
- [x] Document pre-change Rustic backups, database update safeguards, application rollback limitations, and the separation between `services` and `nxupd`.
- [x] Complete PR CI: generated systemd-unit assertions, formatting, static analysis, evaluation, and the Irkalla system toplevel build passed on PR run [50670692955](https://github.com/kraddoc/nixos-config/actions/runs/50670692955) (2026-12-20).
- [x] Complete maintainer review of the generated service manifest, CLI behavior, and final documentation.
- [x] Merge PR #13 (`5f299c98a869fbb523adbfca4a411de0e6232eb8`) and activate the configuration on Irkalla.
- [x] Verify `services status` and `services check` on Irkalla: BookOrbit, BookOrbit DB, Miniflux, and Miniflux DB are active/running/healthy; Redlib is active/running without a native health check. No live image update was performed as part of activation verification.

### Remaining investigation areas

- Optional operational follow-up, not a Phase 5 completion gate: exercise an application update/rollback during a separately scheduled maintenance window. The command-mock tests and CI validate the implementation without introducing a live image change.
- Keep database major-version changes and database restore/cutover as separately planned maintenance operations.

### Completion criteria

- Services start and recover predictably.
- Dependencies and persistence are clearly defined.
- Operational procedures are documented.
- Service failures can be diagnosed efficiently.

Do not change container update policy or persistent service data behavior implicitly. Explain operational risks and use a reviewable change for any policy change.

## Phase 6 — Operational visibility

**Status: Complete**

Phase 6 is merged, activated, and runtime-verified on Irkalla. The implementation provides a compact, read-only overview of host health and backup state without introducing a separate monitoring stack.

### Implementation and verification record

- [x] Add a read-only `system status` overview for failed units, storage/mounts, containers, backups, and journal usage.
- [x] Extend `backup status` with backup freshness, timer state and scheduling, last prune and integrity-check outcomes, repository availability, snapshot count, and latest snapshot.
- [x] Schedule the existing Rustic integrity-check service weekly with a persistent systemd timer.
- [x] Update operational and backup documentation; record the architecture in [ADR-0012](decisions/0012-operational-visibility.md).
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

## Deferred and cross-phase considerations

These items are deliberately not independent phases:

- **Bare-metal recovery automation:** the current recovery process is documented, but replacement hardware setup, service reconstruction, and application cutover remain manual. Revisit only when the expected benefit justifies the added complexity.
- **Bitwarden clean-machine retrieval test:** preserve as an operational observation from Phase 1.
- **UPnP and qBittorrent:** inspect actual dependency before changing router behavior.
- **Smart TV access:** reconsider when Jellyfin is deployed.
- **Multi-host architecture:** the repository documents multi-host support as an intended direction, but currently configures one host. Avoid broad refactoring unless another host or a concrete requirement makes it worthwhile.
- **Container image pinning:** `latest` is an intentional maintainer policy documented in repository guidance. Do not change it incidentally during service lifecycle work.

## Change log

| Date | Update |
|---|---|
| 2026-12-20 | Initial persistent roadmap created from the system-update handoff and reconciled with the repository documentation and current default-branch state. |
| 2026-12-20 | Phase 4 implementation started: named flake checks, GitHub Actions validation, pinned action updates, and aligned local documentation added on a feature branch. |
| 2026-12-20 | Reviewed the initial Statix baseline; disabled only the repeated_keys style rule for intentional dotted NixOS option paths. |
| 2026-12-20 | The first successful CI run completed all four checks; required-status-check enforcement remained a repository settings task at that point. |
| 2026-12-20 | PR #8 merged as `f027871d3bcd4641b180881ce971015604c546cd`; post-merge CI run 50635068870 passed all four checks, and `Nix flake checks` was made a required check in the active Default ruleset. Phase 4 marked complete. |
| 2026-12-20 | ADR-0009 records the automated flake-validation and required-CI-merge-gate decision. |
| 2026-12-20 | Phase 5 readiness slice merged as PR #10 (`0b18fae`); maintainer confirmed permanent switch on Irkalla. PR #11 merged the roadmap correction as `6602e52`. Controlled runtime verification confirmed health checks and mount/network dependencies. Fresh Miniflux PostgreSQL initialization and migrations passed at schema version 137, including first-admin persistence after restart. BookOrbit fresh PostgreSQL 16 initialization and migrations passed with 185 migration records and 198 application tables. Both tests used local images and disposable data, without touching production data or service units. Post-merge CI after PR #11 (50657256912) and PR #12 (50662423903) both passed. The exact Redlib image was confirmed to have no native health check. An isolated disposable PostgreSQL test confirmed the `--sdnotify=healthy` to systemd readiness path with `NotifyAccess=all`; further failure injection was deliberately deferred to avoid production disruption. |
| 2026-12-20 | Phase 5 service management implementation was completed on `feat/phase-5-services-cli`: generated OCI manifest, `services` CLI, explicit image pulls with floating tags retained, guarded database updates, application image rollback, ADR-0011, and operator documentation. PR CI run 50670692955 passed the generated-unit assertions, formatting, static analysis, evaluation, and Irkalla toplevel build. PR #13 was merged as `5f299c98a869fbb523adbfca4a411de0e6232eb8`; the maintainer subsequently rebuilt Irkalla and confirmed `services status` and `services check` runtime results. |
| 2026-12-20 | Phase 5 PR #13 merged as `5f299c98a869fbb523adbfca4a411de0e6232eb8`; maintainer confirmed the rebuilt system and runtime checks. Phase 5 marked complete. Phase 6 runtime audit completed and approved implementation scope recorded. |

| 2026-12-21 | Phase 6 implementation merged as PR #14 (`15f8268a`); PR #15 (`8dc53eb0`) fixed the incompatible Rustic snapshot flags; PR #16 (`8be1ff77`) fixed sudo resolution by using the NixOS privileged wrapper. Maintainer rebuilt/activated the final configuration and confirmed end-to-end runtime behavior for ordinary-user `system status` and Rustic repository status. Phase 6 marked complete. PR CI run 50763125304 passed; post-merge push CI run 50765062053 was still running when this entry was written. |
