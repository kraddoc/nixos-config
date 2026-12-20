# Development and deployment workflows

Run commands from the repository root unless noted. The repository does not define a separate unit-test suite.

## Validation

Enter the development shell with:

    nix develop

The shell provides `nixfmt-tree`, `statix`, `deadnix`, `sops`, and `age`. The flake formatter is `nixfmt-tree`; it also provides the `treefmt` command.

### Format and inspect locally

Apply formatting:

    nix fmt

Check formatting without modifying files, then run static analysis:

    nix develop -c treefmt --ci
    nix develop -c statix check
    nix develop -c deadnix --fail .

These commands do not build or activate the NixOS system. Fix findings deliberately and review the diff; do not treat automated lint suggestions as permission to make broad or unrelated changes.

Statix has one project-level exception: the `repeated_keys` rule is disabled in `statix.toml` because it flags intentional dotted NixOS module option paths. All other Statix rules remain enabled.

### Canonical validation

Run all declared checks:

    nix flake check

The flake exposes four checks:

- `formatting`: runs `treefmt --ci` with the pinned `nixfmt-tree` formatter.
- `statix`: runs Statix against the repository's Nix source.
- `deadnix`: fails when unused Nix code is found.
- `nixos-irkalla`: builds the NixOS system toplevel for `irkalla`.

To evaluate the flake and check definitions without building their derivations:

    nix flake check --no-build

To build one check independently:

    nix build .#checks.x86_64-linux.formatting
    nix build .#checks.x86_64-linux.statix
    nix build .#checks.x86_64-linux.deadnix
    nix build .#checks.x86_64-linux.nixos-irkalla

A successful evaluation is not a successful build; a successful build is not a deployment. Neither nix flake check nor nix build activates the system.

### GitHub Actions

`.github/workflows/ci.yml` runs `nix flake check --print-build-logs` on every pull request, every push to `main`, and manual dispatch. The workflow uses a hosted ubuntu-24.04 runner, read-only repository permissions, and commit-pinned GitHub Actions. It uses the repository's locked flake inputs and their nixpkgs package versions. The only credential is the ephemeral read-only GITHUB_TOKEN used for GitHub fetches; no custom secrets or deployment credentials are configured.

The workflow builds the same four checks as the local canonical command. The GitHub Actions job is named `Nix flake checks`. It passed on PR #8 and again after the PR was merged to `main` (2026-12-20). The active repository `Default` ruleset applies to the default branch and requires `Nix flake checks` before merging. The workflow does not deploy, switch, or activate the host.

`nix flake check --no-build` is useful for a quick evaluation, but it is not a substitute for the full CI build.

## Updating inputs

To update all locked inputs:

```sh
nix flake update
```

This changes `flake.lock`; inspect and review that change separately. It does not itself activate a system. The `nxupd` alias is different: it asks `nh` to update inputs while switching the host, so it both updates and deploys.

To update only the SOPS integration input, use `nix flake lock --update-input sops-nix` and review both `flake.nix` and `flake.lock`. This changes the dependency lock; it does not deploy. See [secrets](secrets.md) for encrypted secret editing and recipient management.

## Service image updates

Container image updates are separate from NixOS and flake updates. The **nxupd** alias updates flake inputs and switches the NixOS system; it does not serve as the routine application-image update command.

Use the **services** CLI for container lifecycle operations:

~~~sh
services status
services check
sudo services update miniflux
sudo services update --all
sudo services rollback miniflux
sudo services update --database miniflux-db
~~~

Application updates and rollbacks create a Rustic backup before restarting a container. **update --all** updates applications only. Database updates require the explicit **--database** selector and an interactive confirmation; database image rollback is not automated. See [System operations — Service lifecycle and image management](operations.md#service-lifecycle-and-image-management) for behavior, limitations, and recovery guidance.

The service CLI does not change the NixOS configuration or activate a system generation. Its image manifest is generated from the evaluated OCI container configuration. Container tags remain **latest**, but their pull policy is **missing** so ordinary restarts reuse the local image; explicit pulls happen through the CLI.

## Deployment

The Home Manager Zsh aliases are defined in `modules/home-manager/shell/zsh/aliases.nix`:

- `nxsw`: `nh os switch` for the configured flake and host `irkalla`.
- `nxupd`: `nh os switch --update` for that flake and host.

Both commands build and activate a system generation; `nxsw` makes it the boot default. Do not run them without explicit deployment authorization. No deployment was performed during this documentation task.

## Recovery and rollback

The locally installed `nh` exposes `nh os rollback`, which selects a previous system generation. It changes the active system and requires deployment authorization. Review `nh os rollback --help` and the available generations before using it.

The NixOS generation selector at boot is another recovery path when a new generation does not boot. This repository does not define application-level recovery procedures; persistent service data recovery is not documented as automated and is tracked in [operations](operations.md).
