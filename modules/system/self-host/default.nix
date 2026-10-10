{ config, pkgs, ... }:

{
  imports = [
    ./yt-zero.nix
    ./redlib.nix
    ./miniflux.nix
    ./bookorbit.nix
  ];
}
