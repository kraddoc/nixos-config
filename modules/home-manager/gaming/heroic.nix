{ pkgs, inputs, ... }:

{
  home.packages = with pkgs; [
    heroic
  ];
}
