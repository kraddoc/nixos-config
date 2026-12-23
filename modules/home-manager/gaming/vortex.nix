{ pkgs, ... }:

{
  # The upstream Vortex flake currently provides a development shell, not
  # an installable application package. Use the supported Flathub build instead.
  home.packages = with pkgs; [
    flatpak
  ];
}
