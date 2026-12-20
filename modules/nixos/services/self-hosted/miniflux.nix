{
  config,
  lib,
  pkgs,
  ...
}:

let
  modernfluxSrc = ./miniflux/modernflux/src;

  modernfluxCss =
    pkgs.runCommand "miniflux-modernflux-system-mocha-mauve"
      {
        nativeBuildInputs = [ pkgs.dart-sass ];
      }
      ''
        mkdir -p "$out"

        sass --no-source-map --style=compressed \
          ${modernfluxSrc}/base.scss "$out/base.css"

        sass --no-source-map --style=compressed \
          --load-path=${modernfluxSrc} \
          ${modernfluxSrc}/system-mocha-mauve.scss "$out/theme.css"

        cat "$out/base.css" "$out/theme.css" > "$out/modernflux.css"
      '';
in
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
      ports = [
        "127.0.0.1:3003:8080"
        "${config.my.network.containerIngress.hostIPv4}:3003:8080"
      ];
      pull = "missing";
      podman.sdnotify = "healthy";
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
      extraOptions = [
        "--health-cmd=/usr/bin/miniflux -healthcheck auto"
        "--health-interval=10s"
        "--health-timeout=5s"
        "--health-retries=3"
        "--health-start-period=30s"
      ];
    };

    containers.miniflux-db = {
      image = "docker.io/postgres:18";
      pull = "missing";
      podman.sdnotify = "healthy";
      volumes = [
        "/workspace/services/miniflux/db:/var/lib/postgresql"
        "/run/secrets/miniflux-postgres-password:/run/secrets/postgres-password:ro"
      ];
      environment = {
        POSTGRES_USER = "miniflux";
        POSTGRES_PASSWORD_FILE = "/run/secrets/postgres-password";
        POSTGRES_DB = "miniflux";
      };
      extraOptions = [
        "--health-cmd=pg_isready -h 127.0.0.1 -U miniflux -d miniflux"
        "--health-interval=10s"
        "--health-timeout=5s"
        "--health-retries=10"
        "--health-start-period=30s"
      ];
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
    serviceConfig.TimeoutStartSec = lib.mkForce "300s";
  };

  systemd.services."podman-miniflux-db" = {
    after = [
      "sops-install-secrets.service"
      "workspace.mount"
    ];
    requires = [ "sops-install-secrets.service" ];
    unitConfig = {
      RequiresMountsFor = "/workspace";
      BindsTo = "workspace.mount";
      ConditionPathIsMountPoint = "/workspace";
    };
    serviceConfig.TimeoutStartSec = lib.mkForce "180s";
  };

  systemd.services.miniflux-configure = {
    description = "Apply declarative Miniflux user configuration";
    wantedBy = [ "multi-user.target" ];
    after = [ "podman-miniflux.service" ];
    requires = [ "podman-miniflux.service" ];

    environment = {
      MINIFLUX_API_URL = "http://127.0.0.1:3003";
      MINIFLUX_STYLESHEET_FILE = "${modernfluxCss}/modernflux.css";
      MINIFLUX_CUSTOM_JS_FILE = ./miniflux/custom.js;
    };

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "90s";
      LoadCredential = "api-key:/run/secrets/miniflux-config-api-key";
      ExecStart = "${pkgs.python3}/bin/python3 ${./miniflux/configure.py}";
      User = "root";
      Group = "root";
      UMask = "0077";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
    };
  };
}
