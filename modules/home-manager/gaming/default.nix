{ config, pkgs, ... }:

{
  imports = [
    ./ckan.nix
    ./hytale.nix
    ./prism.nix
  ];
}
