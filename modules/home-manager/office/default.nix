{ config, pkgs, ... }:

{
  imports = [
    ./onlyoffice.nix
    ./obsidian.nix
  ];
}
