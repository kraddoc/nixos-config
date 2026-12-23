# Vortex on NixOS

This repository enables Flatpak for the `nergal` Home Manager profile and
documents installing the official Vortex Flatpak. Vortex is a graphical,
per-user mod manager, so its runtime belongs in the user's desktop environment.

## What this configures

- Adds `pkgs.flatpak` to the Home Manager package set.
- Keeps Vortex itself managed by Flatpak, using its upstream Flathub application
  identifier: `com.nexusmods.vortex`.
- Documents first-time setup, update, and game/prefix configuration.

The upstream [Vortex repository](https://github.com/Nexus-Mods/Vortex) currently
has a Nix flake for its **development environment**, not an installable Vortex
package. Its flake provides Node.js, pnpm, build tools, Electron, Flatpak
packaging tools, and .NET for building Vortex from source. It must not be used
as `inputs.vortex.packages...` in Home Manager. Upstream's NixOS guide is also
for source development, not end-user installation.

## Install

After this change is merged and the system configuration is activated, add the
Flathub remote and install Vortex:

```bash
flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
flatpak install flathub com.nexusmods.vortex
```

Launch it with:

```bash
flatpak run com.nexusmods.vortex
```

Update it with:

```bash
flatpak update com.nexusmods.vortex
```

Flatpak application installation is user-scoped by default when invoked
without `--system`. Keep that consistent with the desktop user's Steam
installation and game library where practical.

## Game and mod setup

Vortex primarily targets Windows games and Windows modding workflows. On Linux,
compatibility depends on the game, its Proton/Wine prefix, and the mod's
deployment method.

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
4. Choose a deployment method supported by both the game and its filesystem
   layout. Hardlink deployment requires the mod staging directory and game
   directory to reside on the same filesystem. Symlink deployment can work in
   some layouts, but individual games and anti-cheat systems may reject it.
5. Test one small mod first. Verify that the game still launches, the mod is
   present, and game updates or file validation do not overwrite deployment
   unexpectedly.

Do not assume that installing Vortex makes every Windows modding workflow work
under Proton. Some tools, script extenders, installers, and game launchers need
additional prefix-specific configuration.

## Flatpak access and filesystem considerations

The official Vortex Flatpak manifest requests broad host filesystem access.
Upstream explains that modding workflows scan arbitrary game paths and deploy
files using hardlinks, symlinks, and moves; portals are not sufficient for
those background operations. This is a meaningful permission grant: Vortex can
access files beyond a single game directory.

Use a user-scoped installation and review Flatpak permissions:

```bash
flatpak info --show-permissions com.nexusmods.vortex
```

When Vortex and Steam use different packaging formats (for example, Vortex as
Flatpak and Steam as a native package, or vice versa), sandbox permissions and
filesystem paths may need adjustment. Start by confirming Vortex can access the
Steam library and the relevant `compatdata` directory. Avoid giving access to
more paths than the application requires.

Do not run Vortex with `sudo`: it can create root-owned configuration and mod
files and break access to the user's Steam data.

## Proton prefix access

For Steam games, the compatibility-data directory is managed by Steam. Do not
delete or recreate it while Vortex or the game is running. Back up saves and
the prefix before experimenting with deployment tools or external installers.

Windows-only utilities may need to run inside the game's prefix through
Protontricks or a compatible Wine runner. Installing Protontricks alone does
not configure those tools.

## Troubleshooting

- **Game not detected:** start the game once, verify the library location, and
  check whether the relevant Vortex game extension supports Linux/Proton.
- **Deployment fails:** check directory permissions, filesystem boundaries,
  and the selected deployment method. Hardlinks cannot cross filesystems.
- **Game launches without mods:** confirm the game is launched through the same
  prefix Vortex configured and check whether the mod requires additional
  loaders or launch options.
- **Vortex cannot see Steam files:** inspect its Flatpak permissions and confirm
  the correct host path is exposed to the sandbox.
- **Extension/tool fails:** Windows-only utilities may need to run in the
  game's prefix through Protontricks or a compatible Wine runner.

## Upstream references

- [Vortex repository and release notes](https://github.com/Nexus-Mods/Vortex)
- [Vortex NixOS development instructions](https://github.com/Nexus-Mods/Vortex/blob/master/docs/install-instructions/nixos.md)
- [Vortex shared source-build instructions](https://github.com/Nexus-Mods/Vortex/blob/master/docs/install-instructions/shared.md)
- [Vortex Flatpak packaging guide](https://github.com/Nexus-Mods/Vortex/blob/master/docs/packaging/flatpak.md)
- [Vortex Flatpak technical notes](https://github.com/Nexus-Mods/Vortex/blob/master/docs/flatpak/technical.md)

## Upstream status note

The upstream NixOS guide describes **building Vortex from source** using its
repository dev shell (Nix-provided Node and pnpm, then `pnpm install`,
`pnpm run build`, and `pnpm run start`). It is not an end-user binary
installation guide. Upstream's end-user README points to the Windows installer
and GitHub releases. The upstream Flatpak packaging page currently warns that
its **source-build Flatpak packaging workflow is broken** due to pnpm support.
That warning concerns building the Flatpak from source; it does not by itself
establish whether an already-published Flathub binary is installable. Check
Flathub availability when installing.
