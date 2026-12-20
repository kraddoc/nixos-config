{ config, lib, ... }:
{
  virtualisation.podman.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";

    containers.bookorbit = {
      image = "ghcr.io/bookorbit/bookorbit:latest";
      autoStart = true;
      ports = [
        "127.0.0.1:3004:3000"
        "${config.my.network.containerIngress.hostIPv4}:3004:3000"
      ];
      pull = "missing";
      podman.sdnotify = "healthy";
      volumes = [
        "/workspace/services/bookorbit/books:/books"
        "/workspace/services/bookorbit/data/app:/data"
        "/run/secrets/bookorbit-postgres-password:/run/secrets/postgres-password:ro"
        "/run/secrets/bookorbit-jwt-secret:/run/secrets/jwt-secret:ro"
        "/run/secrets/bookorbit-setup-bootstrap-token:/run/secrets/setup-bootstrap-token:ro"
      ];
      environment = {
        NODE_ENV = "production";
        PORT = "3000";
        POSTGRES_HOST = "bookorbit-db";
        POSTGRES_PORT = "5432";
        POSTGRES_USER = "bookorbit";
        POSTGRES_PASSWORD = "";
        POSTGRES_PASSWORD_FILE = "/run/secrets/postgres-password";
        POSTGRES_DB = "bookorbit";
        JWT_SECRET = "";
        JWT_SECRET_FILE = "/run/secrets/jwt-secret";
        SETUP_BOOTSTRAP_TOKEN = "";
        SETUP_BOOTSTRAP_TOKEN_FILE = "/run/secrets/setup-bootstrap-token";
        APP_URL = "http://localhost:3004";
        TZ = "Europe/Moscow";
        PUID = "1000";
        PGID = "1000";
      };
      extraOptions = [
        "--network=bookorbit"
        "--network-alias=bookorbit-app"
        "--health-cmd=wget -q --spider http://127.0.0.1:3000/api/v1/health || exit 1"
        "--health-interval=30s"
        "--health-timeout=5s"
        "--health-retries=3"
        "--health-start-period=60s"
      ];
      dependsOn = [ "bookorbit-db" ];
    };

    containers.bookorbit-db = {
      image = "docker.io/pgvector/pgvector:pg16";
      pull = "missing";
      autoStart = true;
      podman.sdnotify = "healthy";
      volumes = [
        "/workspace/services/bookorbit/data/postgres:/var/lib/postgresql/data"
        "/run/secrets/bookorbit-postgres-password-db:/run/secrets/postgres-password:ro"
      ];
      environment = {
        POSTGRES_USER = "bookorbit";
        POSTGRES_PASSWORD_FILE = "/run/secrets/postgres-password";
        POSTGRES_DB = "bookorbit";
        PGDATA = "/var/lib/postgresql/data/pgdata";
      };
      extraOptions = [
        "--network=bookorbit"
        "--network-alias=bookorbit-db"
        "--health-cmd=pg_isready -h 127.0.0.1 -U bookorbit -d bookorbit"
        "--health-interval=10s"
        "--health-timeout=5s"
        "--health-retries=10"
        "--health-start-period=20s"
      ];
    };

    # Optional: Kokoro TTS container (uncomment to enable text-to-speech)
    # containers.bookorbit-kokoro = {
    #   image = "ghcr.io/remsky/kokoro-fastapi-cpu:v0.8.0";
    #   autoStart = true;
    #   extraOptions = [ "--network=bookorbit" ];
    #   environment = { TZ = "Europe/Moscow"; };
    # };
  };

  # Create the required host directories with the correct ownership.
  # Postgres data directory is owned by UID/GID 999 (the "postgres" user
  # inside the official Postgres image), not 1000.
  systemd.tmpfiles.rules = [
    "d /workspace/services                          0755 root root - -"
    "d /workspace/services/bookorbit                0755 root root - -"
    "d /workspace/services/bookorbit/books          0775 1000 1000 - -"
    "d /workspace/services/bookorbit/data           0755 root root - -"
    "d /workspace/services/bookorbit/data/app       0775 1000 1000 - -"
    "d /workspace/services/bookorbit/data/postgres  0775 999 999 - -"
  ];

  # Containers require the runtime secret installation unit, so they cannot
  # start before SOPS has materialized their mounted credential files.
  systemd.services."podman-bookorbit" = {
    after = [
      "sops-install-secrets.service"
      "create-bookorbit-network.service"
      "workspace.mount"
    ];
    requires = [
      "sops-install-secrets.service"
      "create-bookorbit-network.service"
    ];
    unitConfig = {
      RequiresMountsFor = "/workspace";
      BindsTo = "workspace.mount";
      ConditionPathIsMountPoint = "/workspace";
    };
    serviceConfig.TimeoutStartSec = lib.mkForce "300s";
  };

  systemd.services."podman-bookorbit-db" = {
    after = [
      "sops-install-secrets.service"
      "create-bookorbit-network.service"
      "workspace.mount"
    ];
    requires = [
      "sops-install-secrets.service"
      "create-bookorbit-network.service"
    ];
    unitConfig = {
      RequiresMountsFor = "/workspace";
      BindsTo = "workspace.mount";
      ConditionPathIsMountPoint = "/workspace";
    };
    serviceConfig.TimeoutStartSec = lib.mkForce "180s";
  };

  # Create the Podman network only after the Podman socket is ready.
  systemd.services.create-bookorbit-network = {
    description = "Create Podman network for BookOrbit";
    wantedBy = [ "multi-user.target" ];
    before = [
      "podman-bookorbit.service"
      "podman-bookorbit-db.service"
    ];
    after = [ "podman.socket" ];
    requires = [ "podman.socket" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      Restart = "no";
    };
    path = [ config.virtualisation.podman.package ];
    script = ''
      if ! podman network exists bookorbit; then
        podman network create bookorbit
      fi
    '';
  };
}
