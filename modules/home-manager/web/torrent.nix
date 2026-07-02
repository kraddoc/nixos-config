{ config, pkgs, ... }:

{
  # Install qBittorrent
  home.packages = with pkgs; [ qbittorrent ];

  # Create a .desktop entry in ~/.config/autostart/
  xdg.autostart.entries = {
    qbittorrent = {
      name = "qBittorrent";
      comment = "Start qBittorrent in system tray";
      exec = ''${pkgs.qbittorrent}/bin/qbittorrent --minimized'';
      icon = "qbittorrent";
    };
  };
}
