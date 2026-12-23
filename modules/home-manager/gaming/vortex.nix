{ pkgs, ... }:

{
  # Vortex is distributed to end users as a Flatpak; the upstream Nix flake
  # currently defines a development shell rather than an application package.
  home.packages = with pkgs; [
    flatpak
  ];
}
