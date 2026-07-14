{ config, pkgs, lib, ... }:

{
  imports = [ ./zapret-module.nix ];
  
  my.zapret = {
    enable = true;
    zapret-discord-youtube = {
      version = "1.9.9c";
      hash = "sha256-P+t0M9nJW9I99ZDX9M3LUFGv2vVScF1A6BdjQVXcKNE=";
      batFileName = "general (ALT11).bat";
      #  general (ALT).bat
      #  general (ALT10).bat
      #  general (ALT11).bat
      #  general (ALT12).bat
      #  general (ALT2).bat
      #  general (ALT3).bat
      #  general (ALT4).bat
      #  general (ALT5).bat
      #  general (ALT6).bat
      #  general (ALT7).bat
      #  general (ALT8).bat
      #  general (ALT9).bat
      #  general (FAKE TLS AUTO ALT).bat
      #  general (FAKE TLS AUTO ALT2).bat
      #  general (FAKE TLS AUTO ALT3).bat
      #  general (FAKE TLS AUTO).bat
      #  general (SIMPLE FAKE ALT).bat
      #  general (SIMPLE FAKE ALT2).bat
      #  general (SIMPLE FAKE).bat
      extraListGeneral = [ 
        "cache.nixos-cuda.org"
        "nhentai.net"
        "nyaa.si"
        "googlevideo.com"
        "youtube.com"
        "youtu.be"
        "ytimg.com"
        "inv.zoomerville.com"
        "ntc.party"
        "amnezia.org"
        "x.com"
        "twimg.com"
        "abs.twimg.com"
        "nexusmods.com"
        "4chan.org"
        "4cdn.org"
        "boards.4chan.org"
        "4channel.org"
        "boards.4channel.org"
        "nixos.org"
        "jdpw.wowpic1.store"
        "wowpic1.store"
        "spacedock.info"
        "sarbian.com"
        "ksp.sarbian.com"
        "git.offworld.city"
        "deviantart.com"
        "rutracker.org"
        "mtpro.xyz"
        "capycraft.io"
      ];
    };
  };
}
