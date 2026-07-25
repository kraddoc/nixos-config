{ config, pkgs, ... }:

{
  home.packages = [
    pkgs.jetbrains.rider
  ];
}
