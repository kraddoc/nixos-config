{ config, pkgs, ... }:

{
  home.packages = with pkgs; [
    blanket   # Ambient sound player
  ];
}
