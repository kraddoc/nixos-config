{ config, pkgs, ... }:

let
  bookorbitJwtSecret = "5de2f0d5ecf97f36ab8d4529835b0ea218bcddbb921541db6aa12d4d4715b4b2";
  bookorbitSetupToken = "8b84673e00b61ed728afe5d468313964";
  bookorbitDbPassword = "788fef678f6ba45983fe842f710e2e68d5a5227b7d4b3a54";
in
{
  virtualisation.podman.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";

    containers.bookorbit = {
      image = "ghcr.io/bookorbit/bookorbit:latest";
      autoStart = true;
      ports = [ "3004:3000" ];
      volumes = [
        "/workspace/services/bookorbit/books:/books"
        "/workspace/services/bookorbit/data/app:/data"
      ];
      environment = {
        NODE_ENV = "production";
        PORT = "3000";
        # The database hostname matches the container name defined below.
        POSTGRES_HOST = "bookorbit-db";
        POSTGRES_PORT = "5432";
        POSTGRES_USER = "bookorbit";
        POSTGRES_PASSWORD = bookorbitDbPassword;
        POSTGRES_DB = "bookorbit";
        JWT_SECRET = bookorbitJwtSecret;
        SETUP_BOOTSTRAP_TOKEN = bookorbitSetupToken;
        APP_URL = "http://localhost:3004"; # Change to your public URL if needed
        TZ = "Europe/Moscow";             # Set your timezone
        PUID = "1000";
        PGID = "1000";
      };
      # Make the container join the custom network and give it a network alias.
      extraOptions = [
        "--network=bookorbit"
        "--network-alias=bookorbit-app"
      ];
      # Wait for the database container to be healthy before starting.
      dependsOn = [ "bookorbit-db" ];
    };

    containers.bookorbit-db = {
      image = "pgvector/pgvector:pg18";
      autoStart = true;
      volumes = [
        "/workspace/services/bookorbit/data/postgres:/var/lib/postgresql/data"
      ];
      environment = {
        POSTGRES_USER = "bookorbit";
        POSTGRES_PASSWORD = bookorbitDbPassword;
        POSTGRES_DB = "bookorbit";
        PGDATA = "/var/lib/postgresql/data/pgdata";
      };
      extraOptions = [
        "--network=bookorbit"
        "--network-alias=bookorbit-db"
      ];
    };

    # Optional: Kokoro TTS container (uncomment to enable text-to-speech)
    # containers.bookorbit-kokoro = {
    #   image = "ghcr.io/remsky/kokoro-fastapi-cpu:v0.8.0";
    #   autoStart = true;
    #   extraOptions = [ "--network=bookorbit" ];
    #   environment = {
    #     TZ = "Europe/Moscow";
    #   };
    # };
  };

  # Create the required host directories with the correct ownership.
  systemd.tmpfiles.rules = [
    "d /workspace/services                   0755 root root - -"
    "d /workspace/services/bookorbit         0755 root root - -"
    "d /workspace/services/bookorbit/books   0775 1000 1000 - -"
    "d /workspace/services/bookorbit/data    0755 root root - -"
    "d /workspace/services/bookorbit/data/app 0775 1000 1000 - -"
    "d /workspace/services/bookorbit/data/postgres 0775 1000 1000 - -"
  ];

  # Create the Podman network on activation if it doesn't already exist.
  system.activationScripts.createBookorbitNetwork = ''
    if ! ${pkgs.podman}/bin/podman network exists bookorbit; then
      ${pkgs.podman}/bin/podman network create bookorbit
    fi
  '';
}
