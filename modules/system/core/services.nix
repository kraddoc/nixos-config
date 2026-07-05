{ config, pkgs, ... }:

{
  # Enable the X11 windowing system.
  services.xserver.enable = true;
  
  # Disable Gnome desktop (we'll clean up packages later)
  services.desktopManager.gnome.enable = true;
  services.displayManager.gdm.enable = true;
}
