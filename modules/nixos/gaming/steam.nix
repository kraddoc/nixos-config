{ pkgs, ... }:

{
  programs = {
    steam = {
      enable = true;
    };
    gamemode.enable = true;
    gamescope.enable = true;
  };

  environment.systemPackages = with pkgs; [
    protonplus
  ];
}
