{ config, pkgs, ... }:

{
  home.packages = with pkgs; [
    ckan
    deadlock-mod-manager
  ];
}
