{ config, pkgs, lib, ... }:

let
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

  # All category names (as they appear in the sidebar)
  categoryNames = [
    "Assets"
    "Assets/3D-Models"
    "Assets/Cliparts"
    "Assets/Fonts"
    "Assets/Plugins"
    "Assets/Stock-Photos"
    "Assets/Wallpapers"

    "Audio"
    "Audio/Audiobooks"
    "Audio/Music"
    "Audio/Podcasts"

    "Games"
    "Games/Native"
    "Games/ROMs"
    "Games/Windows"
    "Games/Repacks"
    "Games/Mods"

    "Literature"
    "Literature/Academic"
    "Literature/Comics"
    "Literature/Fiction"
    "Literature/Magazines"
    "Literature/Manga"

    "Software"

    "Video"
    "Video/Anime"
    "Video/Anime-Movies"
    "Video/Cartoons"
    "Video/Documentaries"
    "Video/Educational"
    "Video/Movies"
    "Video/TV-Shows"
    "Video/NSFW"
  ];

  # Map top‑level category → XDG base directory
  topLevelBase = {
    Assets    = "${userDirs.pictures}/assets";
    Audio     = userDirs.music;
    Games     = extra.GAMES;
    Literature = extra.LITERATURE;
    Software  = extra.SOFTWARE;
    Video     = userDirs.videos;
  };

  # Build a category entry: name → JSON object
  makeCategory = name:
    let
      parts = lib.splitString "/" name;
      top = lib.head parts;
      rest = lib.tail parts;          # everything after the first slash
      base = topLevelBase.${top} or (throw "Unknown top-level category: ${top}");
      # For top‑level categories: relative = "" → save_path is just the base.
      # For sub‑categories: drop the top‑level part and lowercase the rest.
      relative = if rest == [] then "" else lib.toLower (lib.concatStringsSep "/" rest);
      savePath = if relative == "" then base else "${base}/${relative}";
    in
      { name = name; value = mkCategory savePath; };

in
{
  # Write the JSON file
  xdg.configFile."qBittorrent/categories.json".text =
    builtins.toJSON (builtins.listToAttrs (map makeCategory categoryNames));
}
