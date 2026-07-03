{ config, pkgs, ... }:

{
  swapDevices = [{
    device = "/var/lib/swapfile";
    size = 16*1024; # 16 GiB
  }];
  
  boot.zswap = { # see https://wiki.nixos.org/wiki/Swap#Zswap_swap_cache
    enable = true; 
  };
}
