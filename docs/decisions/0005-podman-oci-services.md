# ADR-0005: Podman OCI containers for self-hosted services

- Record created: 2026-12-16
- Historical evidence: service additions during 2026-09 through 2026-10
- Status: Reconstructed historical record

## Context

The active self-hosted modules define YTZero, Redlib, Miniflux, and BookOrbit with NixOS `virtualisation.oci-containers` and the Podman backend. Git history records service additions, including YTZero, Redlib, FreshRSS, and BookOrbit, followed by the Miniflux replacement.

## Decision

- **Confirmed:** the current self-hosted services are declared as Podman-backed OCI containers.
- **Inferred:** Podman is the chosen deployment mechanism for these applications.
- **Unknown:** whether containerization was chosen after comparing NixOS service modules, other runtimes, or manual deployment.

## Alternatives

Not recorded in the available history.

## Consequences

Container images, ports, environment, volumes, Podman networks, and systemd relationships are part of the NixOS configuration. Images currently use the maintainer-confirmed `latest` policy for application services. See [operations](../operations.md).

## Historical evidence

- **Confirmed:** active service modules and service-add/replacement commits `71a3113`, `be70a78`, `a128ac7`, `b2d5aee`, and `5fd9303`.
- **Inferred:** use of Podman as the common service architecture follows from current module definitions.
- **Unknown:** the historical rationale and alternatives considered.
