{ config, pkgs, ... }:

{
  imports = [
    ./package.nix
    ./config.nix
    ./subscriptions.nix
  ];
}
