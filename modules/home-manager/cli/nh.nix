{ config, ... }:

{
  programs.nh = {
    enable = true;

    flake = config.xdg.userDirs.extraConfig.SYS_FLAKE;
    osFlake = config.xdg.userDirs.extraConfig.SYS_FLAKE;

    clean.enable = true;
    clean.extraArgs = "--keep-since 4d --keep 5";
  };
}
