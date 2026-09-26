{ config, pkgs, ... }:

{
  # 1. Ensure the Docker runtime is enabled.
  virtualisation.docker.enable = true;

  # 2. Define the Redlib container.
  virtualisation.oci-containers = {
    backend = "docker"; # Or "podman" if you prefer.
    containers.redlib = {
      # The official Redlib image from Quay.io.
      image = "quay.io/redlib/redlib:latest";

      # Map a host port (e.g., 8081) to the container's default port 8080.
      ports = [ "8081:8080" ];

      # Redlib is stateless; no volumes are required for persistent data.

      # Environment variables to customize the instance.
      # These are optional and can be adjusted to your preference.
      environment = {
        # Filter all NSFW content (on/off).
        REDLIB_SFW_ONLY = "off";
        
        # Disable indexing of your instance by search engines (on/off).
        REDLIB_ROBOTS_DISABLE_INDEXING = "on";
        
        # Set the default color theme for the instance.
        # Common options: system, light, dark, black, dracula, nord.
        REDLIB_DEFAULT_THEME = "dark";
        
        # Set the default front page: default, popular, or all.
        REDLIB_FRONT_PAGE = "default";
        
        # Enable RSS feed generation (on/off).
        # Note: You should also set REDLIB_FULL_URL if enabling this.
        REDLIB_ENABLE_RSS = "off";
        
        # If enabling RSS, set this to your instance's public URL.
        # REDLIB_FULL_URL = "https://redlib.example.com";
      };

      # The container will start automatically on boot.
      # autoStart defaults to true for defined containers.
    };
  };
}
