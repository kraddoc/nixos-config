{ config, pkgs, ... }:

{
  imports = [
    ./core/default.nix
    ./network/default.nix
    ./gaming/default.nix
    ./storage/default.nix
  ];
}
