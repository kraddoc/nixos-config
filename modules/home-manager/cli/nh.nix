{ config, pkgs, ... }:

{
  programs.nh = {
    enable = true;

    flake = "${config.xdg.userDirs.extraConfig.SYS_FLAKE}#default";
    
    clean.enable = true;
    clean.extraArgs = "--keep-since 4d --keep 5";
  };
}
