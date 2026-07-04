{ config, pkgs, lib, ... }:

{
  imports = [ ./zapret-module.nix ];

  my.zapret = {
    enable = true;
    zapret-discord-youtube = {
      version = "1.9.9c";
      hash = "sha256-AAAAA";
      batFileName = "general (ALT9).bat";
      extraListGeneral = [ "cache.nixos-cuda.org" ];
    };
  };
}
