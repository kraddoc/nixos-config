# ADR-0011: Explicit container image updates and guarded rollback

- Record created: 2026-12-20
- Status: Accepted; implemented on a feature branch; host activation and runtime verification pending

## Context

The self-hosted containers intentionally use mutable image tags, primarily `latest`. BookOrbit, Miniflux, and Redlib previously used the OCI module's `pull = "newer"` policy. A systemd restart could therefore check the registry and replace a local image as a side effect of ordinary service lifecycle operations.

That behavior also makes a deterministic image rollback difficult: restoring an older image under the configured tag and restarting the unit can immediately pull the newer registry image again. Application startup may also apply database migrations, while database image changes can affect persistent on-disk state.

The system already has a Rustic backup service that produces pre-change backups of BookOrbit data and logical PostgreSQL dumps for BookOrbit and Miniflux.

## Decision

- Preserve floating application and database image tags. Do not introduce digest pinning as part of this change.
- Set all five OCI containers to `pull = "missing"`. A normal restart or NixOS activation reuses the locally available image. A first start still pulls an image if it is absent.
- Provide a root-capable `services` CLI whose service manifest is generated from the evaluated `virtualisation.oci-containers.containers` configuration. Do not maintain a second independent list of image references or systemd unit names.
- Provide read-only `status` and active `check` commands, explicit application updates, batch application updates, and application image rollback.
- Create a Rustic backup before every update or rollback. Verify a new systemd journal completion record before changing a container; abort if the backup fails or a successful completion cannot be confirmed.
- Keep database updates separate from application updates. They require the explicit `--database` selector and an interactive confirmation, stop only dependent applications that were active before the update, then attempt to restart every one after database readiness returns. Report all failed restarts rather than skipping later dependents; intentionally stopped dependents remain stopped. Intentionally stopped dependents remain stopped.
- Retain the previous application image locally and expose a guarded rollback command. Keep only the most recent rollback image per application.
- Do not automate database image rollback. Restoring an older database image cannot reverse on-disk format changes; database recovery must use the pre-change backup and an explicit restore procedure.
- Keep `nxupd` dedicated to flake/NixOS update-and-switch operations. The `services` CLI does not update flake inputs or activate NixOS.

## Alternatives

- **Keep `pull = "newer"` and rely on systemd restarts:** rejected because routine restarts could fetch and activate upstream images without an explicit service-update operation, and a rollback could be immediately undone by the next restart.
- **Pin image digests:** not selected because the maintainer's floating-tag policy is intentional.
- **Temporarily override generated systemd ExecStart commands during rollback:** rejected as brittle and duplicative of the evaluated OCI configuration.
- **Automatically roll back database images:** rejected because the CLI cannot infer PostgreSQL on-disk compatibility or reverse application schema migrations.

## Consequences

- Image acquisition becomes an explicit operator action through `services update`; ordinary systemd restarts reuse local images.
- A missing local image is still pulled on first start. The pull policy does not provide immutable reproducibility because tags remain mutable.
- Application updates may migrate databases. The pre-change backup provides a recovery point but does not guarantee that an older application binary can use a newer schema.
- The CLI retains one previous image per application under `/var/lib/services-cli/rollback`. A successful subsequent update replaces that rollback point.
- Batch application updates are sequential and non-atomic. They continue after individual failures and report updated and failed services; successful updates are not automatically reverted.
- Database updates are deliberately more conservative and require explicit confirmation. If a database fails to return healthy, dependent applications remain stopped until the operator restores or verifies the database. If the database is healthy but a dependent fails to restart, the CLI attempts the remaining dependents and reports every failed unit.
- Redlib has no native health check in the installed Nachtalb image; `services check` can verify only its systemd and container running state.
- The CLI and pull-policy change are implemented in a feature branch. Host activation, live image updates, and rollback operations have not been performed as part of this decision.

## Evidence

- **Confirmed:** the active NixOS OCI configuration declares five containers: BookOrbit, BookOrbit PostgreSQL, Miniflux, Miniflux PostgreSQL, and Redlib.
- **Confirmed:** the BookOrbit and Miniflux application containers declare database dependencies through `dependsOn`.
- **Confirmed:** the Rustic backup unit requires the PostgreSQL containers and the `/workspace` mount, and backs up BookOrbit data plus logical dumps of both databases.
- **Confirmed:** the exact installed Nachtalb Redlib image has no native health check and is based on a distroless static image.
- **Confirmed in isolated command-mock tests:** the CLI's status/check paths, application update path, rollback-state creation, and application rollback path behaved as expected. These tests did not invoke production Podman, systemd, Rustic, or application containers.
