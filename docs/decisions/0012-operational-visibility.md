# ADR-0012: Operational visibility through native systemd and existing CLIs

- **Status:** Accepted
- **Date:** 2026-12-20
- **Implementation:** Complete (2026-12-21)

## Context

The host had several independent sources of operational state: systemd units,
Podman containers, Rustic backup jobs, mount points, and the system journal.
Inspecting them required multiple commands. Backup history was available, but
timer scheduling, repository availability, snapshot metadata, and the last
prune/integrity-check results were not presented together. The Rustic integrity
check service existed but had no recurring timer.

A monitoring stack would add persistent services and maintenance overhead
without a demonstrated need for metrics, alert routing, or long-term dashboards.

## Decision

- Provide a read-only system status command that aggregates failed units,
  storage/mount state, the existing services status output, backup status,
  and journal usage.
- Keep container lifecycle management in services and backup/recovery
  operations in backup; the system command only composes their status views.
- Extend backup status with timer state and scheduling, backup freshness,
  last prune and integrity-check outcomes, and a read-only Rustic snapshot
  query to verify repository access and summarize snapshot count/latest.
- Schedule the existing Rustic integrity-check service weekly with a persistent
  systemd timer.
- Do not add a monitoring daemon, database, metrics collector, notification
  service, or journal-retention policy.

## Alternatives considered

- **Prometheus/Grafana or another monitoring stack:** rejected because the
  current requirement is local operational inspection, not metrics history or
  alerting.
- **A second service-management implementation:** rejected; the overview reuses
  the existing specialized CLIs.
- **Automatic notifications:** deferred until a concrete notification target
  and failure-handling requirement exist.

## Consequences

- One command provides a useful host overview while specialized commands remain
  authoritative for detailed operations.
- The backup status query contacts the remote repository to confirm access; it
  is read-only and respects the existing Rustic operation lock.
- The weekly integrity check consumes remote I/O and can take time; its service
  retains the existing six-hour timeout.
- Journal retention remains under systemd's existing defaults until a concrete
  storage-retention requirement emerges.

## Evidence

This record captures the maintainer-approved Phase 6 scope and the runtime
audit performed on 2026-12-20. The audit found no failed units, healthy storage
capacity, persistent journaling, and successful backup/prune operations. It
also found no scheduled Rustic integrity-check timer.


## Implementation and verification record

- PR [#14](https://github.com/kraddoc/nixos-config/pull/14) merged the status overview, backup-status enhancements, and weekly integrity-check timer (merge commit `15f8268a200b8985bdd6734ba870ccdc84550df5`).
- PR [#15](https://github.com/kraddoc/nixos-config/pull/15) removed the mutually exclusive `--all` flag from the Rustic JSON snapshot query (merge commit `8dc53eb0619a70a42a1a72944af6b0219d4447d7`).
- PR [#16](https://github.com/kraddoc/nixos-config/pull/16) made the system status command invoke NixOS's privileged sudo wrapper explicitly and removed the unprivileged `pkgs.sudo` runtime input (merge commit `8be1ff771166a7d51870e1052d70cefee6721b04`).
- The maintainer confirmed that the final configuration was rebuilt and activated on Irkalla, that `system status` prompts and elevates correctly when invoked as an ordinary user, and that Rustic repository/snapshot status succeeds (2026-12-21).
- PR CI run [50763125304](https://github.com/kraddoc/nixos-config/actions/runs/50763125304) passed, including formatting, static analysis, flake evaluation, and the Irkalla toplevel build. The separate post-merge push run [50765062053](https://github.com/kraddoc/nixos-config/actions/runs/50765062053) was still in progress when this record was updated.
