# NixOS configuration

This repository declaratively configures the NixOS workstation `irkalla` and the `nergal` Home Manager profile. The current configuration has one host. The intended direction is to support additional hosts through explicit host definitions and shared modules; this repository has not yet completed that refactoring.

Start with:

- [Roadmap](docs/roadmap.md): persistent status, completion criteria, deferred considerations, and next system-improvement phases.
- [Architecture](docs/architecture.md): active flake composition, module graph, inputs, and intended multi-host shape.
- [Conventions](docs/conventions.md): where changes belong and how modules are composed.
- [Workflows](docs/workflows.md): formatting, static analysis, evaluation, builds, updates, deployment, and rollback.
- [Operations](docs/operations.md): storage, container services, network exposure, and data persistence.
- [Backup and recovery](docs/backup-recovery.md): Rustic-to-Filen backup scope, schedule, retention, commands, and recovery procedure.
- [Secrets](docs/secrets.md): SOPS + age setup, runtime delivery, and credential handling.
- [Decision records](docs/decisions/README.md): historical evidence and confidence labels.

Repository-wide instructions for coding agents and contributors are in [AGENTS.md](AGENTS.md).

## Quick commands

From the repository root:

```sh
nix develop
nix fmt
nix develop -c statix check
nix develop -c deadnix
nix flake check --no-build
nix build .#checks.x86_64-linux.nixos-irkalla
```

These commands have different effects: formatting changes files; static analysis and `nix flake check --no-build` do not build or activate the system; `nix build` builds the system check without activating it. Deployment and rollback are covered in [workflows](docs/workflows.md). Do not run a switch or update-and-switch command unless the maintainer has authorized deployment.

The configuration intentionally uses `latest` tags for application containers. BookOrbit and Miniflux credentials are stored in the encrypted `secrets/secrets.yaml` file and provisioned at runtime by sops-nix. Credentials that were previously exposed in Nix source have been rotated. Rotation does not remove historical copies from Git history, existing clones, backups, or old system generations; see [secrets](docs/secrets.md) for the remaining considerations. No secret values belong in documentation.
