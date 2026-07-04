{ config, pkgs, lib, ... }:

{
  imports = [ ./zapret-module.nix ];
  
  my.zapret = {
    enable = true;
    zapret-discord-youtube = {
      version = "1.9.9c";
      hash = "sha256:1l98vial2qqpx105sw2jypdaylahrg6z9mwhylyx4ny9v4rp9srz";
      batFileName = "general (ALT).bat";
      extraListGeneral = [ "cache.nixos-cuda.org" ];
    };
  };
}
