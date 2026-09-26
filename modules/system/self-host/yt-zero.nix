{ config, pkgs, ... }:

let
  mainUser = "nergal";
  mainGroup = config.users.users.${mainUser}.group or "users";
in
{
  # 1. Ensure the Docker runtime is enabled.
  virtualisation.docker.enable = true;

  # 2. Define the YT Zero container.
  virtualisation.oci-containers = {
    backend = "docker"; # Or "podman" if you prefer.
    containers.ytzero = {
      image = "ghcr.io/pelski/ytzero:latest";
      
      # Map host port 3001 to the container's port 3001.
      ports = [ "3001:3001" ];

      # The Docker Compose file uses a relative volume (./data).
      # In NixOS, you must use an absolute path. Choose a suitable
      # location for persistent data, for example:
      volumes = [ "/workspace/services/ytzero/data:/data" ];

      # Environment variables from the official Docker Compose example.
      environment = {
        IDLE_TIMEOUT_SECONDS = "120";
        REFRESH_INTERVAL_MINUTES = "5";
        FULL_SYNC_INTERVAL_MINUTES = "15";
        VIDEO_MAINTENANCE_MAX_AGE_DAYS = "90";
        DB_PATH = "/data/db/ytzero.db";
        IMG_CACHE_DIR = "/data/imgcache";
      };

      # The container will start automatically on boot.
      # autoStart defaults to true for defined containers.
    };
  };
  
  systemd.tmpfiles.rules = [
    # YT Zero service data on the external drive
    "d /workspace/services                  0755 root     root     - -"
    "d /workspace/services/ytzero           0755 root     root     - -"
    "d /workspace/services/ytzero/data      0775 ${mainUser} ${mainGroup} - -"
  ];
}
