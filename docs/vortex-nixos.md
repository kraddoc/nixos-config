# Vortex on NixOS

This repository integrates [Nexus Mods Vortex](https://github.com/Nexus-Mods/Vortex)
through its upstream flake as a Home Manager application for the `nergal`
profile.

## What this configures

- Adds `github:Nexus-Mods/Vortex` as the `vortex` flake input, following the
  system's `nixpkgs` input.
- Adds the upstream Linux package to `home.packages` in
  `modules/home-manager/gaming/vortex.nix`.
- Imports that module from the gaming category aggregator.

Vortex is a graphical, per-user mod manager, so Home Manager is the appropriate
place for its application package. This does not install or configure any
particular game, Wine prefix, Proton version, or mod deployment target.

## Install / update

After this change is merged:

```bash
nix flake lock
nix flake check
```

Then activate the configuration using the repository's normal deployment
workflow. The system CLI and rollback procedure are documented in
[operations](operations.md) and [workflows](workflows.md).

Launch Vortex from the application launcher or the `vortex` command, assuming
the upstream flake exports that executable through its default package.

## Game and mod setup

Vortex is primarily designed for Windows games and Windows game modding
workflows. On Linux, compatibility depends on the game, its Proton/Wine prefix,
and the mod's deployment method.

1. Install the target game through Steam (or another supported launcher) and
   ensure it runs before introducing mods.
2. Identify the exact Wine/Proton prefix used by the game. Steam titles commonly
   use a prefix under
   `~/.local/share/Steam/steamapps/compatdata/<APPID>/pfx`; the location can
   differ with native Steam installs, Flatpak Steam, custom library roots, and
   non-Steam launchers.
3. Configure Vortex to manage the game using its game-specific extension and
   point it at the correct game directory and prefix when the extension supports
   that workflow.
4. Prefer a deployment method supported by both the game and its Linux
   filesystem layout. Hardlink deployment requires the mod staging directory
   and game directory to reside on the same filesystem. Symlink deployment can
   be more compatible in some layouts, but individual games and anti-cheat
   systems may reject it.
5. Test one small mod first. Verify that the game still launches, the mod is
   present, and updates or validation do not overwrite deployment unexpectedly.

Do not assume that installing Vortex makes every Windows modding workflow work
under Proton. Some tools, script extenders, installers, and game launchers need
additional prefix-specific configuration.

## Proton prefix access

Run Vortex as the same desktop user that owns Steam and the game's prefix.
Avoid running Vortex with `sudo`: it can create root-owned configuration and
mod files and break access to the user's Steam data.

For Steam games, the compatibility-data directory is managed by Steam. Do not
delete or recreate it while Vortex or the game is running. Back up saves and
the prefix before experimenting with deployment tools or external installers.

When Vortex and Steam use different packaging formats (for example, a native
Vortex package with Flatpak Steam), filesystem permissions and sandbox
boundaries require extra work. The simplest setup is to keep both applications
in the same user environment and ensure Vortex can access the library and
compatdata paths.

## Troubleshooting

- **Game not detected:** start the game once, verify the library location, and
  check whether the relevant Vortex game extension supports Linux/Proton.
- **Deployment fails:** check directory permissions, filesystem boundaries,
  and the selected deployment method. Hardlinks cannot cross filesystems.
- **Game launches without mods:** confirm the game is launched through the same
  prefix Vortex configured and check whether the mod requires additional
  loaders or launch options.
- **Extension/tool fails:** Windows-only utilities may need to run inside the
  game's prefix through Protontricks or a compatible Wine runner. Installing
  Protontricks alone does not configure those tools.

## Upstream references

- [Vortex repository and release notes](https://github.com/Nexus-Mods/Vortex)
- [Vortex NixOS development instructions](https://github.com/Nexus-Mods/Vortex/blob/master/docs/install-instructions/nixos.md)
- [Vortex shared source-build instructions](https://github.com/Nexus-Mods/Vortex/blob/master/docs/install-instructions/shared.md)
- [Vortex Flatpak packaging notes](https://github.com/Nexus-Mods/Vortex/blob/master/docs/packaging/flatpak.md)
- [Vortex technical Flatpak notes](https://github.com/Nexus-Mods/Vortex/blob/master/docs/flatpak/technical.md)

## Important upstream distinction

The upstream NixOS guide describes **building Vortex from source** using its
repository dev shell (Nix-provided Node and pnpm, then `pnpm install`,
`pnpm run build`, and `pnpm run start`). It is not an end-user binary
installation guide. Upstream's README directs end users to its Windows
installer; its Flatpak packaging document currently warns that the Flatpak
build is broken. This system integration uses the upstream flake's package
output instead of reproducing the source-build workflow.

Before relying on the application package, check the upstream flake output and
its runtime packaging assumptions. If the upstream flake only exports a
development shell or build tooling rather than an installable Linux application,
the Home Manager package expression will need to be adapted rather than
assuming `packages.x86_64-linux.default` exists.
