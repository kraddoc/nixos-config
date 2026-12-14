{ config, pkgs, ... }:

{
  imports = [
    #./hytale.nix
    ./prism.nix
    ./proton.nix
    #./mgba.nix
    #./amethyst.nix
    #./quiver-launcher.nix
    #./heroic.nix
  ];
}
