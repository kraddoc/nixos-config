_:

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
      volumes = [
        "/run/secrets/miniflux-database-url:/run/secrets/database-url:ro"
        "/run/secrets/miniflux-admin-password:/run/secrets/admin-password:ro"
      ];
      environment = {
        TZ = "Europe/Moscow";
        DATABASE_URL_FILE = "/run/secrets/database-url";
        RUN_MIGRATIONS = "1";
        CREATE_ADMIN = "1";
        ADMIN_USERNAME = "admin";
        ADMIN_PASSWORD_FILE = "/run/secrets/admin-password";
      };
    };

    containers.miniflux-db = {
      image = "docker.io/postgres:18";
      volumes = [
        "/workspace/services/miniflux/db:/var/lib/postgresql"
        "/run/secrets/miniflux-postgres-password:/run/secrets/postgres-password:ro"
      ];
      environment = {
        POSTGRES_USER = "miniflux";
        POSTGRES_PASSWORD_FILE = "/run/secrets/postgres-password";
        POSTGRES_DB = "miniflux";
      };
    };
  };

  systemd.tmpfiles.rules = [
    "d /workspace/services                    0755 root          root          - -"
    "d /workspace/services/miniflux           0755 root          root          - -"
    "d /workspace/services/miniflux/db        0700 miniflux-db   miniflux-db   - -"
  ];

  systemd.services."podman-miniflux" = {
    after = [ "sops-install-secrets.service" ];
    requires = [ "sops-install-secrets.service" ];
  };
  systemd.services."podman-miniflux-db" = {
    after = [ "sops-install-secrets.service" ];
    requires = [ "sops-install-secrets.service" ];
  };
}
