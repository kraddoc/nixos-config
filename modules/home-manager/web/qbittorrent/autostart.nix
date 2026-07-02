{ config, pkgs, ... }:

{
  # Create a .desktop entry in ~/.config/autostart/
  xdg.autostart.enable = true;
  xdg.configFile."autostart/qbittorrent.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=qBittorrent
    Comment=Start qBittorrent in system tray
    Exec=${pkgs.qbittorrent}/bin/qbittorrent
    Icon=qbittorrent
    X-GNOME-Autostart-enabled=true
  '';
}
