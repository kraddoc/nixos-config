{ config, pkgs, ... }:

{
  programs.swayimg = {
    enable = true;
    settings = import ./config.nix;
  };
}
