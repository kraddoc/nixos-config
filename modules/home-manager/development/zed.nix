{ config, pkgs, ... }:

{
  home.packages = [
    pkgs.zed-editor
  ];
}
