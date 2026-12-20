# ADR-0010: Container readiness and persistent-service dependencies

- Record created: 2026-12-20
- Status: Accepted; implemented on a feature branch; controlled runtime verification completed on Irkalla; failure-injection verification pending

## Context

The self-hosted applications run as NixOS OCI containers managed by Podman and systemd. The pinned NixOS OCI module defaults to `podman.sdnotify = "conmon"`, which reports the container monitor's startup rather than application readiness. Its `dependsOn` option creates systemd `Requires` and `After` dependencies, but a database unit reporting that its container started does not establish that PostgreSQL is accepting connections.

BookOrbit and Miniflux depend on PostgreSQL. BookOrbit also uses a dedicated Podman network and stores application and database data under the separately mounted `/workspace` filesystem. Miniflux's PostgreSQL data is also stored there. A missing workspace mount must not allow a container to write into the otherwise empty mount-point directory on the root filesystem.

## Decision

- **Confirmed:** configure Podman health checks for BookOrbit, BookOrbit PostgreSQL, Miniflux, and Miniflux PostgreSQL.
- **Confirmed:** use `podman.sdnotify = "healthy"` for those four containers so their systemd units report initial readiness only after their health checks pass.
- **Confirmed:** use BookOrbit's `/api/v1/health` endpoint, which reports database health; use Miniflux's documented `/usr/bin/miniflux -healthcheck auto` command; use TCP `pg_isready` probes for the PostgreSQL containers.
- **Confirmed:** give the health-gated application units a 300-second systemd start timeout and the database units 180 seconds, overriding the OCI module's unbounded startup timeout.
- **Confirmed:** do not configure Podman's `--health-on-failure` action for these containers initially. A running but unhealthy service is reported for diagnosis; systemd's existing `Restart=on-failure` remains responsible for processes that exit unsuccessfully.
- **Confirmed:** require the `/workspace` mount, order after `workspace.mount`, bind to it with `BindsTo=workspace.mount`, and retain a mount-point condition for BookOrbit, BookOrbit PostgreSQL, and Miniflux PostgreSQL units. This stops those container units if the mount unit becomes inactive; after remounting, the containers must be started explicitly. It cannot detect every possible failure of a mounted filesystem.
- **Confirmed:** make both BookOrbit container units explicitly require and follow `create-bookorbit-network.service`. If the network is manually removed while the oneshot remains active, operators must restart the oneshot to rerun its creation script, then restart the database and application containers.
- **Confirmed:** leave Redlib on conmon-based readiness for now. Do not invent a health command for the exact `ghcr.io/nachtalb/redlib` image until its health-check interface has been verified.
- **Confirmed:** preserve image tags, pull policies, persistent paths, secret mounts, ingress dependencies, and Miniflux's existing API configuration polling.

## Alternatives

- **Keep conmon readiness for all containers:** not selected for the database-backed services because it allows dependent applications to start before their database is accepting connections.
- **Kill or restart every unhealthy container automatically:** not selected initially. Application health may depend on a database; automatically terminating dependent applications during a database outage could create unnecessary restart loops and obscure the root cause.
- **Add a separate monitoring stack:** not part of this decision. The immediate requirement is correct startup ordering and useful local diagnostics, not a new monitoring service.
- **Change image tags or pull policies:** explicitly excluded from this readiness change.

## Consequences

- BookOrbit and Miniflux systemd startup now waits for the relevant container health checks, and dependent application units wait for database readiness through their existing `dependsOn` relationships.
- A health check can become unhealthy after startup, but this policy does not automatically restart the container. Operators should inspect Podman's health status and the systemd journal.
- Health-based startup can take longer than conmon-based startup; finite systemd timeouts bound the wait and make a failed readiness transition visible.
- Persistent containers cannot start unless the separate workspace filesystem is mounted, and their units are stopped if `workspace.mount` becomes inactive. They do not automatically restart when the mount returns, so operators must start them after verifying the filesystem. This does not protect against a hung or degraded filesystem whose mount unit remains active.
- Manual deletion of the BookOrbit network requires restarting its `RemainAfterExit` oneshot and then restarting the dependent containers.
- Redlib's application readiness remains less precise until its image's health-check contract is verified.
- **Confirmed on Irkalla (2026-12-20):** after a controlled `nixos-rebuild test` activation, all four containers reported healthy, all four systemd units were active/running with `Type=notify`, `NotifyAccess=all`, and finite start timeouts, and the generated persistent units contained `BindsTo=workspace.mount`, `RequiresMountsFor=/workspace`, and `ConditionPathIsMountPoint=/workspace`.
- **Confirmed on Irkalla:** the four container image IDs and digests were unchanged across the test activation. Temporary, uncommitted `pull = "never"` overrides were used only for the three containers whose committed policy is `pull = "newer"`; those overrides were restored afterward.
- **Confirmed on Irkalla:** Miniflux reported its schema current (`137/137`) and its configuration oneshot authenticated successfully. This verifies the existing database's migration state, not first-time initialization against an empty database.
- **Pending:** failure-injection tests for delayed database readiness, unhealthy containers, process exit, and workspace mount deactivation. These were not performed against live services.

## Evidence

- **Confirmed:** the repository's `flake.lock` pins nixpkgs revision `a349d4b3ce421fa2a68b233bf13609665ebf0884`.
- **Confirmed:** that revision's NixOS OCI module supports `podman.sdnotify = "healthy"`; its `dependsOn` option creates both `After` and `Requires`; its generated Podman units default to `Restart=on-failure` and `TimeoutStartSec=0`.
- **Confirmed:** the same locked nixpkgs revision packages Podman 6.2.1.
- **Confirmed:** the BookOrbit health controller includes a database check, and its image Dockerfile uses the `/api/v1/health` route.
- **Confirmed:** Miniflux documents `/usr/bin/miniflux -healthcheck auto` as its container health-check command.
- **Confirmed:** the Rustic backup unit already uses `RequiresMountsFor=/workspace` and `ConditionPathIsMountPoint=/workspace`; the persistent container units follow the same systemd mount-guard pattern.
- **Confirmed on Irkalla:** validation against the currently installed container images; all four health checks passed during the controlled test activation. Failure-injection scenarios remain pending.
