{ config, pkgs, ... }:

{
  imports = [
    ./package.nix
    ./config.nix
  ];
}
