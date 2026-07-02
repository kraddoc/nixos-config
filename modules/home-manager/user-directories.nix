{ config, pkgs, ... }:

{
  xdg.userDirs = {
    enable = true;                     # Enable XDG user directory management
    createDirectories = true;          # Automatically create the directories

    # ---- Standard XDG User Directories ----
    desktop     = null;    # XDG_DESKTOP_DIR
    documents   = "${config.home.homeDirectory}/documents";  # XDG_DOCUMENTS_DIR
    download    = "${config.home.homeDirectory}/downloads";  # XDG_DOWNLOAD_DIR
    music       = "${config.home.homeDirectory}/audio";      # XDG_MUSIC_DIR
    pictures    = "${config.home.homeDirectory}/pictures";   # XDG_PICTURES_DIR
    videos      = "${config.home.homeDirectory}/videos";     # XDG_VIDEOS_DIR

    # ---- Less Common Standard Directories ----
    templates   = "${config.home.homeDirectory}/templates";  # XDG_TEMPLATES_DIR
    publicShare = "${config.home.homeDirectory}/public";     # XDG_PUBLICSHARE_DIR
    projects = "${config.home.homeDirectory}/projects";      # XDG_PROJECTS_DIR

    # ---- Custom Directories (extraConfig) ----
    extraConfig = {
      XDG_LITERATURE_DIR     = "${config.home.homeDirectory}/literature";
      XDG_GAMES_DIR          = "${config.home.homeDirectory}/games";
      XDG_SYS_FLAKE_DIR      = "${config.home.homeDirectory}/flake";
      XDG_TORRENTS_DIR       = "${config.home.homeDirectory}/torrents";
      XDG_SOFTWARE_DIR      = "${config.home.homeDirectory}/software";
    };

    # ---- Optional Settings ----
    setSessionVariables = true;         # Export variables (XDG_DESKTOP_DIR, etc.)
  };
}
