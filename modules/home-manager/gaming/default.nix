{ config, pkgs, ... }:

{
  imports = [
    ./mod-managers.nix
    ./hytale.nix
    ./prism.nix
    ./proton.nix
    #./retroarch.nix
    ./mgba.nix
    ./amethyst.nix
    ./quiver-launcher.nix
  ];
}
