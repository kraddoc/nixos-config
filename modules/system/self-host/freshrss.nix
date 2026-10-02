{ config, pkgs, ... }:

{
  virtualisation.podman.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";
    containers.freshrss = {
      image = "docker.io/freshrss/freshrss:latest";
      ports = [ "3003:80" ];
      volumes = [ "/workspace/services/freshrss/data:/var/www/FreshRSS/data" ];
      environment = {
        TZ = "Europe/Moscow";
        CRON_MIN = "1,31";
      };
    };
  };

  systemd.tmpfiles.rules = [
    "d /workspace/services                  0755 root     root     - -"
    "d /workspace/services/freshrss         0755 root     root     - -"
    "d /workspace/services/freshrss/data    0775 33 33 - -"
  ];
}
