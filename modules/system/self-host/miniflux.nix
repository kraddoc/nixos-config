{ config, pkgs, ... }:

{
  # Dedicated system user/group for the Miniflux PostgreSQL data directory.
  users.users.miniflux-db = {
    isSystemUser = true;
    uid = 999;
    group = "miniflux-db";
    home = "/workspace/services/miniflux/db";
    createHome = false;
  };
  users.groups.miniflux-db = {
    gid = 999;
  };

  virtualisation.podman = {
    enable = true;
    # Enable DNS name resolution for containers on the default network
    defaultNetwork.settings.dns_enabled = true;
  };

  virtualisation.oci-containers = {
    backend = "podman";

    containers.miniflux = {
      image = "docker.io/miniflux/miniflux:latest";
      ports = [ "3003:8080" ];
      pull = "newer";
      dependsOn = [ "miniflux-db" ];
      environment = {
        TZ = "Europe/Moscow";
        DATABASE_URL = "postgres://miniflux:cV4JqbU47XaWeqI8YJBxA6HYfPm84lMi@miniflux-db/miniflux?sslmode=disable";
        RUN_MIGRATIONS = "1";
        CREATE_ADMIN = "1";
        ADMIN_USERNAME = "admin";
        ADMIN_PASSWORD = "15NLjmjlSGbhes5vrJ2lOEIIYeprCtj6";
      };
    };

    containers.miniflux-db = {
      image = "docker.io/postgres:18";
      environment = {
        POSTGRES_USER = "miniflux";
        POSTGRES_PASSWORD = "cV4JqbU47XaWeqI8YJBxA6HYfPm84lMi";
        POSTGRES_DB = "miniflux";
      };
      volumes = [
        "/workspace/services/miniflux/db:/var/lib/postgresql"
      ];
    };
  };

  systemd.tmpfiles.rules = [
    "d /workspace/services                    0755 root          root          - -"
    "d /workspace/services/miniflux           0755 root          root          - -"
    "d /workspace/services/miniflux/db        0700 miniflux-db   miniflux-db   - -"
  ];
}
