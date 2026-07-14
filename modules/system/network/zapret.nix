{ config, pkgs, lib, ... }:

{
  services.zapret = {
    enable = true;
    configureFirewall = true;
    params = [
      "--dpi-desync=fake,disorder2"
      "--dpi-desync-ttl=1"
      "--dpi-desync-autottl=2"
    ];
    updPorts = [
      "50000:50099"
      "1234"
    ];
    updSupport = false;
    whitelist = [
      "rutracker.org"
    ];
  };
}
