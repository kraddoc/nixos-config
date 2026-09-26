{ config, pkgs, lib, ... }:

{
  imports = [ ./zapret-module.nix ];
  
  my.zapret = {
    enable = true;
    zapret-discord-youtube = {
      version = "1.10.3";
      hash = "sha256-7CI4CO85Ggg0w94t3+dreWNYdIJRMTZ72PRRMmHCudk=";
      batFileName = "general (ALT).bat";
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
      #  general (EXP).bat
      extraListGeneral = [ 
        "scdn.co"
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
        "rutracker.cc"
        "mtpro.xyz"
        "capycraft.io"
        "invidious.perennialte.ch"
        "flathub.org"
        "bases-toolbox.vercel.app"
        "ggpht.com"
        "mangadex.org"
        "sourceforge.net"
        "community.obsidian.md"
        "uquiz.com"
        "cache.nixos.org"
        "nixos.org"
        "releases.nixos.org"
        "curseforge.com"
        "media.forgecdn.net"
        "batcave.biz"
        "modrinth.com"
        "fontspace.com"
        "liamrosen.com"
        "playhytale.com"
        "hypixel.net"
        "hypixelstudios.com"
        "api.hytale.com"
        "api.hypixel.net"
        "auth.hytale.com"
        "sessionserver.hytale.com"
        "launcher.hytale.com"
        "cdn.hytale.com"
        "assets.hytale.com"
        "ws.hytale.com"
        "fandom.com"
        "t.co"
        "quintillion.azazeo.games"
        "catbox.moe"
        "imperialspace.net"
        "wiki.imperialspace.net"
        "imperial.space"
        "spellward.net"
        "wiki.spellward.net"
        "imperialconnect.ru"
        "nexar.imperialconnect.ru"
        "manifest.imperialspace.net"
        "ss14.su"
        "spacestation14.io"
        "spacestation14.com"
        "hub.spacestation14.com"
        "auth.spacestation14.com"
        "robust-builds.cdn.spacestation14.com"
        "launcher-data.cdn.spacestation14.com"
        "playss14.com"
        "gelbooru.com"
        "webtoons.com"
        "instagram.com"
        "navidrome.org"
        "audiobookshelf.org"
        "paperless-ngx.com"
        "mealie.io"
        "freshrss.org"
        "wiki.org"
        "fabricmc.net"
        "duplicati.com"
        "helium.computer"
        "patreon.com"
        "global.discourse-cdn.com"
        "omdbapi.com"
        "imdb.com"
        "themoviedb.org"
        "IGDB.com"
        "rawg.io"
        "comicvine.gamespot.com"
        "boardgamegeek.com"
        "omdb.org"
        "civfanatics.com"
        "rule34.paheal.net"
        "assets.zendfesk.com"
        "static.zdassets.com"
        "paradoxplaza.com"
        "reactor.cc"
        "metron.cloud"
        "obsidiancopilot.com"
        "kemono.cr"
        "attachments.f95zone.to"
        "uttu.merui.net"
        "assets.merui.net"
        "merui.net"
        "f95zone.to"
        "voice.merui.net"
        "protondb.com"
        "head.protondb.pages.dev"
        "extensions.gnome.org"
        "ubisoft.com"
        "*.ubisoft.com"
        "archive.4plebs.org"
        "gofile.io"
        "sfmcompile.club"
        "jikan.moe"
        "myanimelist.net"
        "tenrai.org"
        "downdetector.com"
        "cdn3.downdetector.com"
        "store.steampowered.com"
        "steampowered.com"
        "steamcommunity.com"
        "github.com"
        "eddrit.com"
        "safereddit.com"
        "igwiki.lyci.de"
      ];
    };
  };
}
