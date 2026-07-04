{ config, pkgs, ... }:

{
  programs.freetube.settings = {
    checkForUpdates = false;
  };
}
