{ config, pkgs, ... }:

{
  xdg.userDirs = {
    enable = true;
    createDirectories = true;          # creates folders if missing
    setSessionVariables = true;        # exports XDG_* env vars

    # ---- Standard directories (custom paths) ----
    desktop       = "${config.home.homeDirectory}/desktop";
    documents     = "${config.home.homeDirectory}/documents";
    download      = "${config.home.homeDirectory}/downloads";
    music         = "${config.home.homeDirectory}/audio";
    pictures      = "${config.home.homeDirectory}/pictures";
    videos        = "${config.home.homeDirectory}/videos";
    templates     = "${config.home.homeDirectory}/templates";
    publicShare   = "${config.home.homeDirectory}/public";
    projects      = "${config.home.homeDirectory}/projects";

    # ---- Custom non‑standard directories ----
    extraConfig = {
      LITERATURE  = "${config.home.homeDirectory}/literature";
      GAMES       = "${config.home.homeDirectory}/games";
      SYS_FLAKE   = "${config.xdg.userDirs.projects}/nixos-config";
      TORRENTS    = "${config.xdg.userDirs.download}/torrents";
      SOFTWARE    = "${config.home.homeDirectory}/software";
      SCREENSHOTS = "${config.xdg.userDirs.pictures}/screenshots";
    };
  };
}
