# Architecture

## Configuration flow

`flake.nix` declares external flake inputs and invokes `flake-parts`. It imports the output definitions under `flake/parts/`:

- `hosts.nix` defines the NixOS host outputs.
- `checks.nix` exposes a build check for the complete `irkalla` system.
- `devshell.nix` provides the formatter and local Nix maintenance tools.

`flake/parts/hosts.nix` constructs `nixosConfigurations.irkalla` using `hosts/irkalla/default.nix`. The host module combines its generated hardware configuration, reusable NixOS modules, and Home Manager integration. `inputs` are passed to both the NixOS and Home Manager module systems for modules that consume flake inputs.

## Directory layout

```text
flake.nix
flake/
  parts/                 flake-parts output definitions
hosts/
  irkalla/
    default.nix          host module composition
    hardware-configuration.nix
modules/
  nixos/                 reusable NixOS modules
    core/
    network/
    gaming/
    storage/
    services/self-hosted/
    ai/
  home-manager/          reusable Home Manager modules for nergal
    cli/ shell/ terminal/ web/ media/ gaming/ development/ ...
docs/
  architecture.md
```

Each module tree has a `default.nix` at its root and in feature directories to assemble that area with explicit imports. The module system merges the resulting option definitions. Hardware and host identity stay under `hosts/`; shared behavior belongs under `modules/`.

The NixOS `ai` directory is currently not imported by `modules/nixos/default.nix`. The workspace module under `storage/` configures the `/workspace` mount, build caches, and model paths. The Home Manager AI module remains independently imported. Keep this distinction in mind before changing Ollama enablement or moving service settings; those would affect runtime behavior.

## Dependencies

Nix flakes are the dependency manager. Inputs are declared in `flake.nix` and pinned by `flake.lock`; application packages are selected from the shared nixpkgs instance where inputs support `follows`. Home Manager follows the same nixpkgs input as NixOS, and is integrated as a NixOS module so user and system package sets stay aligned.

Some inputs provide modules or source assets instead of packages: `nvf` configures Neovim, `helium-flake` provides the browser module, `spicetify-nix` configures Spotify, and `modern-glass` supplies mpv scripts and fonts. The Hytale launcher input and other disabled game/development modules were removed because they were only referenced by commented-out imports.

Update locked dependencies with `nix flake update`, then review `flake.lock` and run the checks before switching the system.

## Build and validation

The development shell includes `nixfmt-tree`, `statix`, and `deadnix`. The flake formatter is `nixfmt-tree`, which formats the flake's Nix files when run through `nix fmt`.

- `nix develop` enters the tool shell.
- `nix fmt` formats Nix files.
- `nix flake check --no-build` evaluates the flake outputs and checks without building their derivations.
- `nix build .#checks.x86_64-linux.nixos-irkalla` builds the complete system closure check.
- `nix build .#nixosConfigurations.irkalla.config.system.build.toplevel` builds the system directly.
- `nxsw` builds and activates the `irkalla` host with an explicit flake path and hostname. `nxupd` uses the same target and updates flake inputs.

There is no separate application test suite: this repository describes system state. Nix evaluation and building the NixOS toplevel are its main correctness checks. `statix` and `deadnix` are available for manual linting and dead-code review.
