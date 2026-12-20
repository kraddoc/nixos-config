# System update roadmap

**Host:** `irkalla`  
**Repository:** [kraddoc/nixos-config](https://github.com/kraddoc/nixos-config)  
**Last reviewed:** 2026-12-20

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
| 4 | CI and configuration validation | Next |
| 5 | Service lifecycle and management | Pending |
| 6 | Operational visibility | Pending |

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
**Merge commit:** `974204393d11ff68312a937dc38555c06722fa5e)  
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

**Status: Next**

The current flake and local workflow are documented in [Architecture](architecture.md#flake-composition) and [Development and deployment workflows](workflows.md).

Existing capabilities observed on 2026-12-20:

- `nix fmt` uses the flake's `nixfmt-tree` formatter.
- The development shell includes `statix`, `deadnix`, `sops`, and `age`.
- `nix flake check --no-build` evaluates the flake checks.
- `checks.nixos-irkalla` exposes the NixOS toplevel derivation.
- `nix build .#checks.x86_64-linux.nixos-irkalla` builds that system check without activating it.
- No separate test suite is defined.
- No `.github/workflows/` directory or GitHub Actions workflow exists in the inspected default-branch tree.

The formatter and static-analysis commands are documented for local use, but `statix` and `deadnix` are not currently exposed as flake checks. There is no remote CI enforcement yet.

### Investigation and proposed work

- [ ] Review the current flake outputs and supported evaluation platform before defining CI.
- [ ] Decide whether formatter and lint checks should become named flake checks or remain explicit CI commands.
- [ ] Add automated formatting verification without modifying source files in CI.
- [ ] Run `statix` and `deadnix` in CI using the repository's pinned nixpkgs/dev-shell tool versions.
- [ ] Evaluate the flake and its checks.
- [ ] Decide whether the full NixOS toplevel build belongs on every PR, on a separate workflow, or only in a less frequent validation path.
- [ ] Add a minimal GitHub Actions workflow for pull requests and updates to the default branch.
- [ ] Keep local commands aligned with CI and update [workflows](workflows.md).
- [ ] Document required checks and any repository branch-protection settings separately from workflow implementation.
- [ ] Confirm failures are readable and actionable, and avoid running the same expensive build more than once per change without a reason.

### Completion criteria

- Changes receive automated validation before merging.
- CI checks reflect the actual repository and supported environment.
- Failures are understandable and actionable.
- Expensive checks are not duplicated unnecessarily.
- Local validation instructions and CI behavior agree.

No Phase 4 implementation or CI policy is assumed by this roadmap entry; select the design after inspecting the current configuration and considering build cost and reliability.

## Phase 5 — Service lifecycle and management

**Status: Pending**

Review the actual self-hosted service modules and host operational workflows before introducing changes.

Potential investigation areas:

- [ ] Podman service dependencies and startup ordering.
- [ ] Restart behavior, health checks, and recovery after dependency or container failure.
- [ ] Database dependencies, persistence, and initialization assumptions.
- [ ] Service management commands and their operational safety.
- [ ] Application image update and rollback procedures, including the intentional `latest` image policy.
- [ ] Consistency and maintainability of service module configuration.
- [ ] Dependencies on the workspace mount and SOPS secret installation.
- [ ] Whether service lifecycle procedures are documented and reproducible.

### Completion criteria

- Services start and recover predictably.
- Dependencies and persistence are clearly defined.
- Operational procedures are documented.
- Service failures can be diagnosed efficiently.

Do not change container update policy or persistent service data behavior implicitly. Explain operational risks and use a reviewable change for any policy change.

## Phase 6 — Operational visibility

**Status: Pending**

Evaluate concrete visibility gaps before adding monitoring infrastructure.

Potential investigation areas:

- [ ] Backup status reporting, including failed and missed scheduled runs.
- [ ] Service status and relevant system health information.
- [ ] Visibility of failures and missed scheduled operations.
- [ ] Journal access, useful log context, and log retention.
- [ ] Lightweight monitoring or notifications, only where they solve a demonstrated problem.
- [ ] Operational commands that summarize the state of important system components.

### Completion criteria

- Important failures are discoverable.
- Backup and service health can be checked easily.
- Operational information is useful without unnecessary maintenance overhead.

Prefer existing systemd, journal, and backup mechanisms when they adequately solve the problem. Any new monitoring service should justify its own persistence, maintenance, security, and failure modes.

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
