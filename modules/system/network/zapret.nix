{ config, pkgs, lib, ... }:

{
  imports = [ ./zapret-module.nix ];
  
  my.zapret = {
    enable = true;
    zapret-discord-youtube = {
      version = "1.9.9c";
      hash = "sha256-P+t0M9nJW9I99ZDX9M3LUFGv2vVScF1A6BdjQVXcKNE=";
      batFileName = "general (ALT).bat";
      extraListGeneral = [ 
        "cache.nixos-cuda.org"
        "nhentai.net"
        "nyaa.si"
        "googlevideo.com"
        "youtube.com"
        "youtu.be"
        "ytimg.com"
      ];
    };
  };
}
