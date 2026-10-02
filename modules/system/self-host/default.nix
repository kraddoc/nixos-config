{ config, pkgs, ... }:

{
  imports = [
    ./yt-zero.nix
    ./redlib.nix
    ./freshrss.nix
    ./bookorbit.nix
  ];
}
