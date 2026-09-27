{ config, pkgs, ... }:

{
  # 1. Ensure the Docker runtime is enabled.
  virtualisation.docker.enable = true;

  # 2. Define the Redlib container.
  virtualisation.oci-containers = {
    backend = "docker"; #
    containers.redlib = {
      # The official Redlib image from Quay.io.
      image = "ghcr.io/nachtalb/redlib:latest";

      # Map a host port (e.g., 8081) to the container's default port 8080.
      ports = [ "3002:8080" ];

      # Environment variables to customize the instance.
      # These are optional and can be adjusted to your preference.
      environment = {
        # Filter all NSFW content (on/off).
        REDLIB_SFW_ONLY = "off";
        
        # Disable indexing of your instance by search engines (on/off).
        REDLIB_ROBOTS_DISABLE_INDEXING = "on";
        
        # Set the default color theme for the instance.
        # Common options: system, light, dark, black, dracula, nord.
        REDLIB_DEFAULT_THEME = "system";
        
        # Set the default front page: default, popular, or all.
        REDLIB_FRONT_PAGE = "default";
        
        # Set the default subscriptions.
        REDLIB_DEFAULT_SUBSCRIPTIONS = "CLI+coolgithubprojects+homelab+linux+Minecraftbuilds+ObsidianMD+printSF+RSbookclub+selfhosted+startpages+TrueLit+tui+unixporn";
        
        # Enable RSS feed generation (on/off).
        # Note: You should also set REDLIB_FULL_URL if enabling this.
        REDLIB_ENABLE_RSS = "off";
        
        # If enabling RSS, set this to your instance's public URL.
        # REDLIB_FULL_URL = "https://redlib.example.com";
      };
    };
  };
}
