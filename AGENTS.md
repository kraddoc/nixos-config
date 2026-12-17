# Repository instructions

## Purpose and scope

This repository configures the NixOS workstation `irkalla` and its Home Manager user profile. The implemented configuration has one host; the intended direction is explicit multi-host support through host definitions and reusable modules.

## Read these documents

Before changing configuration, read [README.md](README.md), [architecture](docs/architecture.md), [conventions](docs/conventions.md), and [workflows](docs/workflows.md). Read [operations](docs/operations.md) for storage or service work and [secrets](docs/secrets.md) for any credential-related work.

## Repository conventions

- Follow the actual import graph. Modules are included through explicit `default.nix` aggregators; do not rely on directory discovery.
- Keep host hardware and machine-specific values at the host boundary as multi-host support develops. Put reusable settings in the NixOS or Home Manager module tree according to their responsibility.
- Keep NixOS machine services and system settings separate from Home Manager user programs and settings.
- Follow existing responsibility-based directories and kebab-case module names. Update the appropriate aggregator when adding a module.
- Preserve the intentionally configured `latest` container image policy unless the maintainer changes it.

## Security

- Never add plaintext credentials or copy credential values into docs, logs, issues, or command output.
- Credentials previously exposed in Nix source have been rotated. Rotation does not remove historical copies from Git history, existing clones, backups, or old system generations; consult [secrets](docs/secrets.md) before making credential or history-remediation changes.
- Use the existing SOPS + age + sops-nix pattern for service credentials. Keep private identities outside the repository and Nix store.

## Safe operations

- Do not update flake inputs, switch, activate, update-and-deploy, rewrite Git history, commit, push, or alter persistent user data without explicit authorization.
- Do not run a system rebuild or switch as part of validation.
- Distinguish evaluation, building, and deployment. A successful evaluation or build does not authorize activation.

## Validation and documentation

- Use the formatter and static-analysis commands in [workflows](docs/workflows.md), then evaluate the flake. Build only when appropriate and authorized; never infer that deployment is authorized.
- There is no separate test suite defined in the repository. Report which validation commands ran and their outcomes.
- Update the relevant documentation whenever imports, host behavior, inputs, storage, services, workflows, or security handling changes. Keep this file concise and link to detailed docs rather than duplicating them.
- Do not create agent-specific instruction files such as `CLAUDE.md`, `CODEX.md`, or equivalents.
