{ config, pkgs, ... }:

{
  imports = [
    ./mpv.nix
    ./swayimg/default.nix
  ];
}
