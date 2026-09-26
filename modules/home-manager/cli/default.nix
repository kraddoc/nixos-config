{ config, pkgs, ... }:

{
  imports = [
    ./nh.nix
    ./git.nix
    ./utility.nix
    ./fastfetch.nix
    ./yt-dlp.nix
  ];
}
