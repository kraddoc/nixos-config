{ config, pkgs, lib, ... }:

let
  # Alias for convenience
  userDirs = config.xdg.userDirs;
  extra = userDirs.extraConfig;

  # Helper: build a category object with default values
  mkCategory = savePath: {
    download_path = null;
    inactive_seeding_time_limit = -2;
    ratio_limit = -2;
    save_path = savePath;
    seeding_time_limit = -2;
    share_limit_action = "Default";
  };

  # Category hierarchy – paths come from xdg.userDirs
  categories = {
    # -------- Assets --------
    Assets = mkCategory userDirs.pictures;
    "Assets/3D-Models" = mkCategory "";
    "Assets/Cliparts" = mkCategory "";
    "Assets/Fonts" = mkCategory "";
    "Assets/Plugins" = mkCategory "";
    "Assets/Stock-Photos" = mkCategory "";
    "Assets/Wallpapers" = mkCategory "";

    # -------- Audio --------
    Audio = mkCategory userDirs.music;
    "audiobooks" = mkCategory "";
    "music" = mkCategory "";
    "podcasts" = mkCategory "";

    # -------- Games --------
    Games = mkCategory extra.XDG_GAMES_DIR;
    "Games/Native" = mkCategory "";
    "Games/ROMs" = mkCategory "";
    "Games/Windows" = mkCategory "";

    # -------- Literature --------
    Literature = mkCategory extra.XDG_LITERATURE_DIR;
    "Literature/Academic" = mkCategory "";
    "Literature/Comics" = mkCategory "";
    "Literature/Fiction" = mkCategory "";
    "Literature/Magazines" = mkCategory "";
    "Literature/Manga" = mkCategory "";

    # -------- Software --------
    Software = mkCategory extra.XDG_SOFTWARE_DIRE;   # note: you spelled it "XDG_SOFTWARE_DIRE"
    # If you want to fix the typo, change the key in user-directories.nix to XDG_SOFTWARE_DIR

    # -------- Video --------
    Video = mkCategory userDirs.videos;
    "Video/Anime" = mkCategory "";
    "Video/Anime-Movies" = mkCategory "";
    "Video/Cartoons" = mkCategory "";
    "Video/Documentaries" = mkCategory "";
    "Video/Educational" = mkCategory "";
    "Video/Movies" = mkCategory "";
    "Video/TV-Shows" = mkCategory "";
  };

in
{
  # Write the JSON file declaratively
  xdg.configFile."qBittorrent/categories.json".text = builtins.toJSON categories;
}
