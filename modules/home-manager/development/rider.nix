{ config, pkgs, ... }:

{
  home.packages = [
    pkgs.rider
  ];
}
