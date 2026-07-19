{ config, pkgs, ... }:

{
  imports = [
    ./mpv.nix
    #./swayimg.nix
    #./qimgv.nix
    ./gimp.nix
    ./spotify.nix
  ];
}
