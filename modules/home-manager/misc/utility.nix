{ config, pkgs, ... }:

{
  home.packages = with pkgs; [
    exercise-timer
  ];
}
