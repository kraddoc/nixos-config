{ config, pkgs, ... }:

{
  imports = [
    ./messengers/default.nix
    ./qbittorrent/default.nix
    ./freetube/default.nix
    ./thunderbird.nix
    ./helium.nix
  ];
}
