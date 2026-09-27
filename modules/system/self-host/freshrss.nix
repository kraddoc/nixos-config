{ config, pkgs, ... }:

let
  mainUser = "nergal";
  mainGroup = config.users.users.${mainUser}.group or "users";
in
{
  # 1. Ensure the Docker runtime is enabled (if not already).
  virtualisation.docker.enable = true;
  
  virtualisation.docker.daemon.settings = {
    registry-mirrors = [
      "https://mirror.gcr.io"
      "https://dockerhub.timeweb.cloud"   # Russian mirror, often works
      "https://huecker.io"
    ];
  };


  # 2. Define the FreshRSS container.
  virtualisation.oci-containers = {
    backend = "docker";
    containers.freshrss = {
      image = "freshrss/freshrss:latest";

      # Map host port 8080 to the container's port 80.
      ports = [ "3003:80" ];

      # Map the data directory for persistent storage.
      volumes = [ "/workspace/services/freshrss/data:/var/www/FreshRSS/data" ];

      # Environment variables based on the official Docker README.
      environment = {
        TZ = "Europe/Moscow"; # Set to your local timezone, e.g., "Europe/Paris".
        CRON_MIN = "1,31"; # Refreshes feeds twice per hour.
        # DATA_PATH = "/var/www/FreshRSS/data"; # Optional, defaults to this.
      };

      # The container will start automatically on boot.
    };
  };
  
  systemd.tmpfiles.rules = [
    # FreshRSS service data on the external drive
    "d /workspace/services                  0755 root     root     - -"
    "d /workspace/services/freshrss        0755 root     root     - -"
    "d /workspace/services/freshrss/data   0775 ${mainUser} ${mainGroup} - -"
  ];
}
