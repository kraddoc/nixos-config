{ pkgs, ... }:

{
  programs = {
    steam = {
      enable = true;
      remotePlay.openFirewall = true;
    };
    gamemode.enable = true;
    gamescope.enable = true;
  };

  # proton settings
  environment.systemPackages = with pkgs ; [
    protonplus
  ];
}
