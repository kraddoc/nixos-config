{ config, pkgs, ... }:

{
  imports = [
    ./mpv.nix
    ./gimp.nix
    ./spotify.nix
    ./misc.nix
    ./photocraft.nix
  ];
}
