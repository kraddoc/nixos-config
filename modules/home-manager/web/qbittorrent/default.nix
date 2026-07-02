{ config, pkgs, ... }:

{
  imports = [
    ./package.nix
    ./autostart.nix
    ./categories.nix
    ./settings.nix
  ];
}
