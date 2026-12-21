## Phase 5 — Service lifecycle and management

**Status: Complete**

The first implementation slice was merged in PR [#10 — Improve container readiness and storage dependencies](https://github.com/kraddoc/nixos-config/pull/10), merge commit `0b18fae00b6d5c0fc74742a939681ec428e35082`, and the maintainer confirmed the merged configuration was switched on Irkalla (2026-12-20). A controlled `nixos-rebuild test` activation and runtime verification preceded the merge; the permanent switch is now also confirmed.

### Implementation and verification record

Implemented on the feature branch:

- [x] Add Podman health checks and health-based initial readiness for BookOrbit, BookOrbit PostgreSQL, Miniflux, and Miniflux PostgreSQL.
- [x] Give health-based systemd starts finite timeouts.
- [x] Require the `/workspace` mount for containers with persistent bind mounts, guard against starting when the mount point is not mounted, and bind their lifecycle to `workspace.mount`.
- [x] Make both BookOrbit containers explicitly require the custom network-creation unit.
- [x] Document the probes, readiness semantics, mount-loss behavior, BookOrbit network recovery, and operational diagnostics in [System operations](../operations.md#startup-readiness-and-health-checks).
- [x] Add CI assertions against the evaluated systemd unit text for health notification, startup timeouts, and persistent mount dependencies.
- [x] Record the readiness and dependency policy in [ADR-0010](../decisions/0010-container-readiness-and-storage-dependencies.md).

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
- [x] Separate explicit image acquisition from ordinary service restarts: retain floating tags, use `pull = "missing"`, and document the operator-controlled update workflow in [System operations](../operations.md#service-lifecycle-and-image-management) and [ADR-0011](../decisions/0011-explicit-container-image-updates.md).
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
