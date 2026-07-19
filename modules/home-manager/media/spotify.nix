{ config, pkgs, ... }:

{
  home.packages = [
    pkgs.spotatui
  ];
}
