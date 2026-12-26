# Configuration conventions

This guide distinguishes patterns visible in the active configuration from the multi-host direction. Exceptions are called out rather than treated as examples to copy.

## Host-specific and reusable configuration

**Current pattern:** `hosts/irkalla/default.nix` combines the generated hardware file, `modules/nixos/default.nix`, and Home Manager. The module roots are explicitly imported.

**Direction:** as additional hosts are introduced, put hardware and host-only choices in `hosts/<hostname>/`; keep genuinely shared settings in reusable module groups. Pass host-specific values into modules rather than hard-coding them in shared modules.

**Current exceptions:** `modules/nixos/network/networking.nix` sets `irkalla`; user identity and workspace ownership use `nergal`; Zsh rebuild aliases specify `irkalla`. The repository currently has only one host, so these are technical debt for multi-host support.

## NixOS and Home Manager boundaries

- Use NixOS modules for machine-wide settings, system services, hardware, filesystems, system packages, networking, and systemd units.
- Use Home Manager for the user's programs, home files, session settings, and user applications.
- Home Manager is integrated through the host's NixOS configuration, uses the global package set, and receives `inputs` via `extraSpecialArgs`.
- Keep `system.stateVersion` and `home.stateVersion` in their respective module systems; do not change them as a way to select newer packages.

## Imports, directories, and names

- Imports are explicit. Root and category `default.nix` files act as aggregators; add a leaf to the correct aggregator when it should be active.
- Organize by responsibility under `modules/nixos/` or `modules/home-manager/`.
- Use descriptive kebab-case file names, with one coherent responsibility per leaf module where practical.
- Do not assume a file is active because it exists. Verify the import path from the host entry point.
- Keep host construction and hardware imports in `hosts/<hostname>/`.

## Packages and customizations

- Declare system packages through NixOS `environment.systemPackages` or the relevant NixOS program module.
- Declare user applications through Home Manager program modules or `home.packages`.
- Reuse nixpkgs packages where possible. Current customizations use inline `override` for Prism Launcher and mpv, `mkDerivation`/fetch logic for Zapret, and `appimageTools.wrapType2` for the prebuilt Meitou Launcher AppImage. The Meitou package pins an upstream release and hash; update it by bumping both rather than compiling from source.
- There is no overlay convention in the current repository; do not invent one for a one-off change.
- `nixpkgs.config.allowUnfree = true` is currently set system-wide.

## Services and containers

- Machine services belong in NixOS modules. The self-hosted apps are grouped under `modules/nixos/services/self-hosted/`.
- The existing container pattern uses `virtualisation.oci-containers` with Podman, explicit ports/environment/volumes, and tmpfiles rules for host data directories.
- Add explicit systemd dependencies or a custom Podman network only when required, following the BookOrbit/Miniflux examples.
- Application image tags intentionally use `latest`; preserve that policy unless the maintainer changes it. Current pull behavior and implications are documented in [operations](operations.md).
- Never place plaintext credentials in a service module. Declare service credentials through `modules/nixos/secrets.nix`, set runtime ownership and permissions, and mount secret paths read-only. See [secrets](secrets.md).

## Storage

- Hardware filesystem UUIDs and generated mount details belong with the host hardware configuration.
- Shared machine storage behavior currently lives in `modules/nixos/storage/workspace.nix`; service-specific persistent paths and ownership are declared with the service.
- Treat paths under `/workspace` as dependent on the separate workspace mount. Keep persistent service data distinct from temporary build/cache trees.
- Verify ownership, mount ordering, and cleanup behavior when changing tmpfiles rules.

## Dependencies

- Declare flake inputs in `flake.nix` and commit the corresponding `flake.lock` change.
- Use `follows = "nixpkgs"` where appropriate to avoid independent nixpkgs instances.
- Updating inputs is a separate, reviewable change. It can change the package set broadly.
- No automatic module discovery or generated overlay registry is used.
