{ config, pkgs, ... }:

{
  imports = [
    ./ckan.nix
    #./hytale.nix
    ./prism.nix
    ./proton.nix
  ];
}
