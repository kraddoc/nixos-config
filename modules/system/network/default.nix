{ config, pkgs, ... }:

{
  imports = [
    ./zapret.nix
    ./networking.nix
    ./firewall.nix
    ./amnezia.nix
  ];
  
  services.zapret.enable = true;
}
