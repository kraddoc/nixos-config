{ pkgs, inputs, ... }:

{
  home.packages = with pkgs; [
    amethyst-mod-manager-unfree
  ];
}
