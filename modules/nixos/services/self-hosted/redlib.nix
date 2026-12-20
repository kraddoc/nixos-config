{ config, ... }:

{
  virtualisation.podman.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";
    containers.redlib = {
      image = "ghcr.io/nachtalb/redlib:latest";
      ports = [
        "127.0.0.1:3002:8080"
        "${config.my.network.containerIngress.hostIPv4}:3002:8080"
      ];
      pull = "missing";
      environment = {
        REDLIB_SFW_ONLY = "off";
        REDLIB_ROBOTS_DISABLE_INDEXING = "on";
        REDLIB_DEFAULT_THEME = "system";
        REDLIB_FRONT_PAGE = "default";
        REDLIB_DEFAULT_SUBSCRIPTIONS = "CLI+coolgithubprojects+homelab+linux+Minecraftbuilds+ObsidianMD+printSF+RSbookclub+selfhosted+startpages+TrueLit+tui+unixporn";
        REDLIB_ENABLE_RSS = "off";
      };
    };
  };
}
