{ config, pkgs, ... }:

{
  virtualisation.podman.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";

    # Miniflux application container
    containers.miniflux = {
      image = "docker.io/miniflux/miniflux:latest";
      ports = [ "3003:8080" ];
      dependsOn = [ "miniflux-db" ];
      environment = {
        TZ = "Europe/Moscow";
        DATABASE_URL = "postgres://miniflux:BhMrS7gnf5qk70cJNRM0RNeHfdMep6Gh74GH2FuEZA1z6tMP8c5t0x0ofqWzLwwbSERlmd6yrGXaH2DtOuW7Y4w5aTIDESzD3RHe47OdkbApcrMj5TIeRU5TVkMkWfBF@miniflux-db/miniflux?sslmode=disable";
        RUN_MIGRATIONS = "1";
        CREATE_ADMIN = "1";
        ADMIN_USERNAME = "admin";
        ADMIN_PASSWORD = "n0suP6k0hChDo1V$FSN&7DZ23@JhqwNj57ub8h&xTcRYkhMw3lkktnUeaIdP@zeo^I8G3g*ISfmsaNi7aZwyukrna$rUFV9EbSTMwAzHjL!YR#xBDkMlXZQz$Z0&qzXD";
      };
    };

    # PostgreSQL database container
    containers.miniflux-db = {
      image = "docker.io/postgres:18";
      environment = {
        POSTGRES_USER = "miniflux";
        POSTGRES_PASSWORD = "BhMrS7gnf5qk70cJNRM0RNeHfdMep6Gh74GH2FuEZA1z6tMP8c5t0x0ofqWzLwwbSERlmd6yrGXaH2DtOuW7Y4w5aTIDESzD3RHe47OdkbApcrMj5TIeRU5TVkMkWfBF";
        POSTGRES_DB = "miniflux";
      };
      volumes = [
        "/workspace/services/miniflux/db:/var/lib/postgresql"
      ];
    };
  };

  systemd.tmpfiles.rules = [
    "d /workspace/services                         0755 root     root     - -"
    "d /workspace/services/miniflux                0755 root     root     - -"
    "d /workspace/services/miniflux/db             0700 999      999      - -"
  ];
}
