{ pkgs, inputs, ... }:

{
  home.packages = with pkgs; [
    quiver-launcher
  ];
}
