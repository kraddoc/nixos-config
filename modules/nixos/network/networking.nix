{ config, pkgs, ... }:

{
  networking.hostName = "irkalla";
  networking.networkmanager.enable = true;
  networking.wireless.enable = true;
}
