# Architecture

## Status and direction

**Implemented:** one NixOS host, `irkalla`, on `x86_64-linux`; Home Manager manages the `nergal` user profile through the NixOS module.

**Intended direction:** support multiple hosts by keeping hardware and machine-specific choices in each `hosts/<hostname>/` definition and composing reusable NixOS and Home Manager modules explicitly. The current tree is not fully host-neutral: the network module sets the hostname to `irkalla`, several paths and aliases name `nergal` or `irkalla`, and the root module trees are currently composed as one profile. No broad multi-host refactor is included here.

## Flake composition

`flake.nix` uses Flake Parts and explicitly imports:

- `flake/parts/hosts.nix`: constructs `nixosConfigurations.irkalla` using `nixpkgs.lib.nixosSystem`, passes `inputs` in `specialArgs`, and loads `hosts/irkalla/default.nix`.
- `flake/parts/checks.nix`: exposes the host's `system.build.toplevel` as `checks.nixos-irkalla`.
- `flake/parts/devshell.nix`: defines the `nixfmt-tree` formatter and a shell containing `nixfmt-tree`, `statix`, `deadnix`, `sops`, and `age`.

The per-system output is limited to `x86_64-linux`. The active check is a system toplevel derivation; `nix flake check --no-build` evaluates the check without building it.

## Host and module graph

The active host file imports generated hardware settings, the NixOS module root, and Home Manager's NixOS integration. It passes `inputs` to Home Manager and configures `home-manager.users.nergal` from the Home Manager root. Home Manager uses the global package set and NixOS user packages.

The actual imports are:

```text
flake.nix
├── flake/parts/hosts.nix
│   └── hosts/irkalla/default.nix
│       ├── hosts/irkalla/hardware-configuration.nix
│       │   └── NixOS installer scan module
│       ├── modules/nixos/default.nix
│       │   ├── core/default.nix
│       │   │   ├── boot.nix
│       │   │   ├── fonts.nix
│       │   │   ├── hardware.nix
│       │   │   ├── input.nix
│       │   │   ├── locale.nix
│       │   │   ├── nix.nix
│       │   │   ├── packages.nix
│       │   │   ├── services.nix
│       │   │   ├── sound.nix
│       │   │   ├── swapfile.nix
│       │   │   ├── time.nix
│       │   │   ├── users.nix
│       │   │   └── version.nix
│       │   ├── network/default.nix
│       │   │   ├── zapret.nix ── zapret-module.nix
│       │   │   ├── networking.nix
│       │   │   ├── amnezia.nix
│       │   │   └── container-ingress.nix
│       │   │   └── container-ingress.nix
│       │   ├── gaming/default.nix ── steam.nix
│       │   ├── storage/default.nix
│       │   │   ├── workspace.nix
│       │   │   └── backup/default.nix ── backup.nix (Rustic-to-Filen backups)
│       │   ├── services/self-hosted/default.nix
│       │   │   ├── redlib.nix
│       │   │   ├── miniflux.nix
│       │   │   └── bookorbit.nix
│       │   └── secrets.nix
│       ├── sops-nix NixOS module
│       └── Home Manager NixOS module
│           └── modules/home-manager/default.nix
│               ├── users/nergal.nix
│               ├── home-manager.nix
│               ├── user-directories.nix
│               ├── cli/default.nix
│               │   ├── nh.nix, git.nix, utility.nix
│               │   └── fastfetch.nix, yt-dlp.nix
│               ├── shell/default.nix
│               │   ├── starship.nix
│               │   └── zsh/default.nix
│               │       └── core.nix, aliases.nix, functions.nix
│               │           history.nix, plugins.nix
│               ├── terminal/default.nix ── ghostty.nix
│               ├── web/default.nix
│               │   ├── messengers/default.nix ── telegram.nix
│               │   ├── qbittorrent/default.nix
│               │   │   └── package.nix, autostart.nix
│               │   │       categories.nix, config.nix
│               │   ├── thunderbird.nix
│               │   └── helium.nix
│               ├── misc/default.nix ── cheatsheet.nix, utility.nix
│               ├── tui/default.nix
│               │   ├── yazi.nix
│               │   └── nvim/default.nix ── nvim.nix
│               ├── office/default.nix ── onlyoffice.nix, obsidian.nix
│               ├── media/default.nix
│               │   └── mpv.nix, gimp.nix, spotify.nix
│               │       misc.nix, photocraft.nix
│               ├── gaming/default.nix ── prism.nix, proton.nix
│               └── development/default.nix
│                   └── godot.nix, dotnet.nix, zed.nix, codex.nix
├── flake/parts/checks.nix
└── flake/parts/devshell.nix
```

The paths shown for Home Manager are the active category aggregators. Each aggregator explicitly imports its leaf modules. No AI-specific module group is active; general AI/ML cache paths remain in the workspace configuration.

## Responsibilities

- **Host definition:** selects generated hardware and the module roots for the machine; integrates Home Manager.
- **NixOS modules:** configure boot, hardware defaults, GNOME/GDM, audio, networking, Steam, storage, self-hosted Podman containers, runtime SOPS secret provisioning, and the host-side ingress policy for published containers.
- **Home Manager modules:** configure user identity and directories, shell and terminal, CLI/TUI tools, desktop apps, and development applications.
- **Hardware configuration:** generated device/kernel/filesystem setup for this machine. Shared policy belongs in the NixOS module tree; the generated file itself has a stale comment referring to `/etc/nixos/configuration.nix`.

The host's `system.stateVersion` and the Home Manager `home.stateVersion` are separately declared. Neither is a package version selector.

## Inputs and actual use

`flake.lock` pins flake inputs. The declarations and module references show these uses:

| Input | Use |
|---|---|
| `nixpkgs` | NixOS constructor and package set; follows `nixos-unstable`. |
| `flake-parts` | Flake output composition. |
| `home-manager` | NixOS integration for the `nergal` profile. |
| `sops-nix` | NixOS runtime provisioning of age-encrypted SOPS secrets. |
| `helium-flake` | Home Manager module for Helium. |
| `nvf` | Home Manager module for Neovim. |
| `spicetify-nix` | Home Manager Spotify module and extension packages. |
| `modern-glass` | Non-flake source providing mpv scripts and fonts. |

Home Manager, sops-nix and the application flakes follow the main nixpkgs input where declared; Flake Parts' nixpkgs library follows it as well. There are no declared overlays. Inline package overrides and a custom Zapret derivation are described in [conventions](conventions.md).

## Storage and service relationships

The generated host configuration mounts Btrfs for root, home, and Nix, and a VFAT EFI partition. The NixOS storage module mounts a separate XFS filesystem at `/workspace`. Nix build directories, temporary paths, general AI/ML caches, and service data are placed below that mount. The exact persistent paths and mount dependency are in [operations](operations.md).

Self-hosted applications run as Podman OCI containers. BookOrbit uses a dedicated Podman network and PostgreSQL-compatible pgvector database; Miniflux uses PostgreSQL on the default Podman network. The NixOS `secrets.nix` module declares runtime files from the tracked encrypted `secrets/secrets.yaml` payload. The configured post-quantum age recipients are in `secrets/.sops.yaml`; the host identity is expected at `/var/lib/sops-nix/key.txt`. BookOrbit and Miniflux container units require the sops-nix systemd installation unit before starting. The Rustic backup module uses the same SOPS mechanism for Filen credentials and a separate Rustic repository password. Its reusable options default to disabled, but the storage composition enables it and its timers for `irkalla`. See [operations](operations.md), [secrets](secrets.md), and [backup and recovery](backup-recovery.md) for ports, secret mounts, update behavior, and backup status.

## Multi-host target

For a future host, the intended boundary is a distinct `hosts/<hostname>/default.nix` that imports that host's hardware configuration and explicitly selects reusable modules. Host-specific identifiers, storage UUIDs, and machine-dependent service choices should be supplied at that boundary or through narrowly scoped host modules. Shared modules should not silently assume a particular hostname. The current implementation still contains such assumptions; this describes direction, not implemented behavior.
