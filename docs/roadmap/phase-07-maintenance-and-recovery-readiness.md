# Phase 7 — Maintenance & Recovery Readiness

**Status: In progress**

**Goal:** Make routine system updates predictable, safe, and reversible, while ensuring the system can be recovered without relying on undocumented knowledge or fragile manual steps.

**Approach:** Audit existing practices first. Implement improvements only where genuine gaps exist.

## 1. NixOS update management

- Establish a regular update cadence.
- Define a procedure for reviewing `flake.lock` changes.
- Document pre-update and post-update checks.
- Verify NixOS generation rollback.
- Ensure updates follow the feature-branch and pull-request workflow.
- Integrate update, build, activation, generation inspection, rollback, and guarded cleanup into the `system` CLI. The implementation is in progress; merge, CI, and host runtime verification remain outstanding.

## 2. Container update management

- Establish a procedure for reviewing upstream image updates.
- Document application update and rollback procedures.
- Verify application rollback in an isolated environment.
- Define a separate procedure for PostgreSQL major-version upgrades.
- Preserve existing database safeguards.

## 3. Backup capacity and maintenance

- Audit current Filen quota usage and backup growth.
- Establish storage capacity thresholds and intervention procedures.
- Review backup retention and integrity-check schedules.
- Determine when storage expansion or retention changes become necessary.

## 4. Recovery readiness

- Repeat the clean-machine recovery exercise.
- Verify independent access to Bitwarden credentials and the SOPS recovery identity.
- Test recovery of backup credentials and repository access.
- Identify fragile or unnecessarily manual recovery steps.
- Improve documentation where necessary.

## 5. Maintenance documentation

- Consolidate routine maintenance procedures.
- Document update, rollback, backup, and recovery workflows.
- Establish a lightweight maintenance checklist.
- Record significant architectural decisions in ADRs.

## Completion criteria

- NixOS updates can be reviewed, applied, and rolled back predictably.
- Application and database updates have distinct, documented procedures.
- Application rollback has been tested.
- Backup capacity is understood, with intervention thresholds established.
- Recovery credentials and repository access have been independently verified.
- Clean-machine recovery has been repeated successfully.
- Operational documentation reflects the actual system.

**Working rule:** No new infrastructure or automation by default. Prefer improving existing workflows and verifying reliability.
