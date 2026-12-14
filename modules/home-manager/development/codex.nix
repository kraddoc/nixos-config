{ config, pkgs, ... }:

{
  home.packages = [
    pkgs.codex
  ];
}
