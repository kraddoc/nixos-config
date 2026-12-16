# Development and deployment workflows

Run commands from the repository root unless noted. The repository does not define a separate unit-test suite.

## Development tools and formatting

Enter the development shell with:

```sh
nix develop
```

It provides `nixfmt-tree`, `statix`, `deadnix`, `sops`, and `age`. The flake formatter is `nixfmt-tree`.

```sh
nix fmt
nix develop -c statix check
nix develop -c deadnix
```

`nix fmt` writes formatting changes; review the diff afterward. Static analysis does not alter the running system. These tools are available in the shell but are not wired into the flake's `checks` output.

## Evaluation and building

Evaluate the flake and check definitions without building their derivations:

```sh
nix flake check --no-build
```

This does not build or activate the NixOS system. The sole flake check is the `irkalla` system toplevel. To build that check without activating it:

```sh
nix build .#checks.x86_64-linux.nixos-irkalla
```

A successful evaluation is not a successful build; a successful build is not a deployment.

## Updating inputs

To update all locked inputs:

```sh
nix flake update
```

This changes `flake.lock`; inspect and review that change separately. It does not itself activate a system. The `nxupd` alias is different: it asks `nh` to update inputs while switching the host, so it both updates and deploys.

To update only the SOPS integration input, use `nix flake lock --update-input sops-nix` and review both `flake.nix` and `flake.lock`. This changes the dependency lock; it does not deploy. See [secrets](secrets.md) for encrypted secret editing and recipient management.

## Deployment

The Home Manager Zsh aliases are defined in `modules/home-manager/shell/zsh/aliases.nix`:

- `nxsw`: `nh os switch` for the configured flake and host `irkalla`.
- `nxupd`: `nh os switch --update` for that flake and host.

Both commands build and activate a system generation; `nxsw` makes it the boot default. Do not run them without explicit deployment authorization. No deployment was performed during this documentation task.

## Recovery and rollback

The locally installed `nh` exposes `nh os rollback`, which selects a previous system generation. It changes the active system and requires deployment authorization. Review `nh os rollback --help` and the available generations before using it.

The NixOS generation selector at boot is another recovery path when a new generation does not boot. This repository does not define application-level recovery procedures; persistent service data recovery is not documented as automated and is tracked in [operations](operations.md).
