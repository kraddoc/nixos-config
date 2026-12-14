# Nergal's NixOS configuration

A flake-based, modular NixOS configuration for the `irkalla` host. NixOS manages the machine and services; Home Manager manages the `nergal` user environment.

## Common commands

Run these from the repository root:

```sh
nix develop                         # enter the formatting and linting shell
nix fmt                             # format Nix files
nix flake check --no-build          # evaluate flake outputs and checks
nix build .#checks.x86_64-linux.nixos-irkalla
nh os switch                        # rebuild and activate; configured for #default
```

`nixosConfigurations.irkalla` is the descriptive host output. `nixosConfigurations.default` remains as a compatibility alias used by the configured `nh` workflow and existing commands.

See [docs/architecture.md](docs/architecture.md) for the module layout, flake-parts structure, dependency policy, and validation details.
