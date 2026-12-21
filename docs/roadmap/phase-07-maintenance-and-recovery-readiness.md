# Phase 7 — Maintenance & Recovery Readiness

**Status: Complete**

**Goal:** Make routine system updates predictable, safe, and reversible, while ensuring the system can be recovered without relying on undocumented knowledge or fragile manual steps.

**Approach:** Audit existing practices first. Implement improvements only where genuine gaps exist.

## 1. NixOS update management

**Status: Verified**

- The `system` CLI provides feature-branch-only flake updates, build, switch, generation inspection, rollback, and guarded cleanup.
- Flake updates change `flake.lock` only; build and activation remain explicit operations.
- Updates follow the feature-branch and pull-request workflow.
- Generation rollback was fixed for flake-based systems and confirmed working by the maintainer.
- Old `nh` aliases were removed in favor of the unified `system` interface.

See [system operations](../operations.md) and the relevant maintenance ADRs.

## 2. Container update management

**Status: Verified**

- Application image updates and rollbacks use the `services` CLI.
- Database updates are separate, explicit operations with pre-update backups and dependent-service handling.
- Application rollback and PostgreSQL upgrade procedures have been tested and confirmed working by the maintainer.
- Database image rollback is deliberately not automated because restoring an older image does not reverse on-disk format changes or database migrations.

See [system operations](../operations.md) for the procedures and safeguards.

## 3. Backup capacity and maintenance

**Status: Verified**

- Filen quota: 10 GB.
- Latest usage estimate from the maintainer: approximately 20 KB.
- Current capacity is not a concern. Existing retention remains unchanged: 7 daily, 4 weekly, and 3 monthly snapshots per host/label/path group.
- Each backup attempt checks account-wide Filen free space before and after the upload attempt. It reports notice/warning/critical levels below 50%/20%/10% free; unrelated files in the Filen account are included in this calculation.
- After the upload attempt, the runner separately measures the Rustic repository size. Repository size does not determine the capacity warning level.
- Capacity and repository-size checks are informational. A failed backup remains a failed operation, while lookup failures do not independently fail a successful backup.
- The backup status dashboard reports account-wide Filen quota usage, Rustic repository size, snapshot history, latest snapshot and freshness. The latest-snapshot parser was corrected to handle Rustic's grouped JSON output and confirmed against the live repository after activation.
- Reports currently go to the `backup now` CLI output and system journal. External notifications are deferred to the future notification center; see [TODOs](../todo/README.md).
- No continuous monitoring service or separate quota automation is needed. Revisit retention or storage capacity only if growth makes it necessary.

See [backup and recovery](../backup-recovery.md).

## 4. Recovery readiness

**Status: Verified**

- A clean-machine recovery exercise successfully accessed the remote Rustic repository and restored backup data.
- The off-host SOPS recovery identity was tested against the encrypted repository payload.
- The maintainer has reconfirmed that the independent credentials, Filen access, and backups work as expected.
- Recovery notes now focus on the few details that are useful to retain: credential locations, repository location, backup contents, and the important restore safety constraint.

The exercise validated file and database-dump restoration. It did not constitute a complete application cutover or prove application startup against the recovered databases; those remain outside the scope of this phase.

## 5. Maintenance documentation

**Status: Complete**

- Routine NixOS, container, backup, rollback, and recovery procedures are documented.
- Recovery documentation avoids repeating obvious setup steps and does not duplicate secret values.
- Significant architectural decisions are recorded in ADRs.
- Deferred notification-center integration is tracked in the dedicated TODO document and linked from the TODO index.

## Completion criteria

- [x] NixOS updates can be reviewed, applied, and rolled back predictably.
- [x] Application and database updates have distinct, documented procedures.
- [x] Application rollback and database upgrade procedures have been tested.
- [x] Backup capacity is understood and does not currently require intervention.
- [x] Backup status correctly reports the latest snapshot from the live Rustic repository.
- [x] Recovery credentials and repository access have been independently verified.
- [x] Clean-machine backup retrieval and restoration have succeeded.
- [x] Operational documentation reflects the implemented workflows and known recovery limits.
- [x] Deferred notification-center work is recorded without introducing a premature notification service.

**Working rule:** No new infrastructure or automation by default. Prefer improving existing workflows and verifying reliability.
