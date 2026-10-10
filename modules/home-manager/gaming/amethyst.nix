{ pkgs, amethyst, ... }:

{
  home.packages = [
    amethyst.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
