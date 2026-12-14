{ config, pkgs, ... }:

{
  imports = [
    ./zapret.nix
    ./networking.nix
    ./amnezia.nix
  ];
}
