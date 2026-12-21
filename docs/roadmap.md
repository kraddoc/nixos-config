# System roadmap

**Host:** `irkalla`  
**Repository:** [kraddoc/nixos-config](https://github.com/kraddoc/nixos-config)  
**Last reviewed:** 2026-12-21

This is the roadmap index for system reliability, recoverability, security, validation, and operational maintainability. Detailed scope, implementation records, evidence, and completion criteria live in individual phase documents.

The repository and runtime evidence remain authoritative for implementation details. This index is a status overview, not a substitute for module documentation, operational procedures, or ADRs.

## How to maintain the roadmap

For each phase, distinguish these states:

- **Pending:** work has not started.
- **In progress:** work is underway on a feature branch or in an agreed investigation.
- **Implemented:** the change exists in a branch or commit, but may not yet be merged.
- **Merged:** the change is part of the default branch.
- **Activated:** the relevant configuration has been deployed to the host.
- **Verified:** the expected behavior has been tested, with evidence recorded.

A phase may be called complete when its stated completion criteria are met and the relevant merged/runtime evidence is recorded. Do not treat a successful evaluation as a successful build, a successful build as activation, or activation as runtime verification.

When updating the roadmap:

1. Reconcile status with the current default branch, relevant PRs, documentation, and runtime evidence.
2. Record meaningful changes and dates; do not infer activation or testing from a merge.
3. Keep deferred considerations visible without treating them as active tasks.
4. Update relevant operational documentation alongside implementation.
5. Record significant architectural choices in an ADR.
6. Keep detailed procedures in their subject-specific documents; avoid duplicating them in the roadmap.

## Overall status

| Phase | Scope | Status |
|---|---|---|
| 1 | Secrets and recovery | Complete |
| 2 | Backups and disaster recovery | Complete |
| 3 | Network hardening | Complete |
| 4 | CI and configuration validation | Complete |
| 5 | Service lifecycle and management | Complete |
| 6 | Operational visibility | Complete |
| 7 | Maintenance and recovery readiness | Complete |
| 8 | Security audit | Planned |
| 9 | Hardware and storage resilience | Planned |

## Phase documents

- [Phase 1 — Secrets and recovery](roadmap/phase-01-secrets-and-recovery.md)
- [Phase 2 — Backups and disaster recovery](roadmap/phase-02-backups-and-disaster-recovery.md)
- [Phase 3 — Network hardening](roadmap/phase-03-network-hardening.md)
- [Phase 4 — CI and configuration validation](roadmap/phase-04-ci-and-configuration-validation.md)
- [Phase 5 — Service lifecycle and management](roadmap/phase-05-service-lifecycle-and-management.md)
- [Phase 6 — Operational visibility](roadmap/phase-06-operational-visibility.md)
- [Phase 7 — Maintenance and recovery readiness](roadmap/phase-07-maintenance-and-recovery-readiness.md)

## Future phases

These are intentionally high-level placeholders. Their scope should be defined only after the preceding work and a fresh review of the system.

- **Phase 8 — Security audit:** perform a read-only review of the current security posture, identify concrete gaps, and implement only justified improvements.
- **Phase 9 — Hardware and storage resilience:** review actual hardware health and storage risks, then address demonstrated gaps. Hardware-specific work such as SMART/NVMe monitoring or UPS integration depends on the equipment present.

Infrastructure expansion, separate monitoring stacks, and general usability automation remain demand-driven backlog items rather than committed phases. Avoid adding infrastructure without a demonstrated operational benefit.

## Deferred and cross-phase considerations

See [deferred considerations](roadmap/deferred.md). Longer-term implementation tasks are tracked in [docs/todo](todo/README.md).

## Change history

See [roadmap history](roadmap/history.md).
