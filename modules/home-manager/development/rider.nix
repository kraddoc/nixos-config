{ config, pkgs, ... }:

{
  home.packages = [
    pkgs.rider
    pkgs.mono
    pkgs.msbuild
  ];
}
