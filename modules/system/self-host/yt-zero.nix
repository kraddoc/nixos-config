{ config, pkgs, ... }:

let
  mainUser = "nergal";
  mainGroup = config.users.users.${mainUser}.group or "users";
in
{
  virtualisation.podman.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";
    containers.ytzero = {
      image = "ghcr.io/pelski/ytzero:latest";
      ports = [ "3001:3001" ];
      pull = "newer";
      volumes = [ "/workspace/services/ytzero/data:/data" ];
      environment = {
        IDLE_TIMEOUT_SECONDS = "120";
        REFRESH_INTERVAL_MINUTES = "5";
        FULL_SYNC_INTERVAL_MINUTES = "15";
        VIDEO_MAINTENANCE_MAX_AGE_DAYS = "90";
        DB_PATH = "/data/db/ytzero.db";
        IMG_CACHE_DIR = "/data/imgcache";
      };
    };
  };

  systemd.tmpfiles.rules = [
    "d /workspace/services                  0755 root     root     - -"
    "d /workspace/services/ytzero           0755 root     root     - -"
    "d /workspace/services/ytzero/data      0775 ${mainUser} ${mainGroup} - -"
  ];
}
