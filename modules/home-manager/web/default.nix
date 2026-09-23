{ config, pkgs, ... }:

{
  imports = [
    ./zen/default.nix
    ./messengers/default.nix
    ./qbittorrent/default.nix
    ./freetube/default.nix
    ./thunderbird.nix
  ];
}
