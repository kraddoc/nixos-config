# My NixOS configuration

This repository is how I configure my personal NixOS machine, `irkalla`, and my desktop environment. I use Nix to describe the operating system, services, packages, and user applications together, so I can review changes and rebuild the machine from one versioned configuration.

## What I use

The base system runs GNOME with GDM, NetworkManager, PipeWire, and Steam. Home Manager configures my `nergal` account: Zsh and Starship, Ghostty and Zellij, Neovim, and the command-line tools and desktop applications I use for development, media, gaming, communication, and office work.

I also run a small set of self-hosted services as containers. The configuration includes a dedicated workspace for model data and development caches. The individual modules are grouped by what they configure; see [the architecture guide](docs/architecture.md) for the full map and notable details.

## How I approach the configuration

I prefer small, explicit modules organized by responsibility. Host-specific hardware and machine choices stay with the host; reusable operating-system and user settings live in separate module trees. Flake inputs are pinned in `flake.lock`, and modules are imported deliberately rather than discovered automatically. That keeps it clear which settings make up the active system.

I keep the setup personal rather than aiming for a universal desktop profile. When a feature is disabled or no longer used, I remove its inactive module instead of leaving commented package lists around. I try to keep the running configuration reproducible while making changes easy to inspect before I switch generations.

## Rebuild and maintain

Run these from the repository root:

```sh
nix develop                         # formatting and linting tools
nix fmt                             # format Nix files
nix flake check --no-build          # evaluate flake outputs and checks
nix build .#checks.x86_64-linux.nixos-irkalla
nxsw                                # build and activate irkalla
nxupd                               # update inputs, then build and activate
```

`nxsw` and `nxupd` are Zsh aliases configured to pass this flake directory and the `irkalla` host name explicitly to `nh`. See [the architecture guide](docs/architecture.md) for how the flake is assembled, how dependencies are pinned, and what the checks cover.
