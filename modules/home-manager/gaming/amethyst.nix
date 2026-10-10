{ pkgs, inputs, ... }:

{
  home.packages = [
    inputs.amethyst.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
