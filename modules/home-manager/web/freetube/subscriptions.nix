{ config, pkgs, lib, ... }:

{
  imports = [ ./subscriptions-module.nix ];
  
  
  programs.freetube.profiles = [
    {
      _id       = "allChannels"; # internal FreeTube ID; the built-in profile uses "allChannels"
      name      = "All Channels";
      bgColor   = "#BD93F9";     # hex background colour for the profile badge
      textColor = "#000000";     # hex text colour for the profile badge
      subscriptions = [
        # Provide a handle — ID is resolved automatically at switch time
        { handle = "@DistroTube";    name = "DistroTube"; }
        { handle = "@Computerphile"; name = "Computerphile"; }

        # Or supply the channel ID directly (no network call needed)
        {
          id        = "UCVls1GmFKf6WlTraIb_IaJg";
          name      = "DistroTube";
          thumbnail = ""; # optional — FreeTube fetches it if left empty
        }
      ];
    }
  ];
}
