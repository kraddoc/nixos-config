{ config, pkgs, ... }:

{
  imports = [
    ./messengers/default.nix
    ./qbittorrent/default.nix
    ./thunderbird.nix
    ./helium.nix
  ];
}
