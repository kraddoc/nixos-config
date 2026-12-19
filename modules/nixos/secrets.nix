{ lib, ... }:

let
  secretsFile = ../../secrets/secrets.yaml;
  # Keep host evaluation possible until the encrypted payload is provisioned.
  encryptedSecretsAvailable = builtins.pathExists secretsFile;
in
lib.mkMerge [
  {
    sops.age.keyFile = "/var/lib/sops-nix/key.txt";
    sops.age.generateKey = false;
    sops.useSystemdActivation = true;

    assertions = [
      {
        assertion = encryptedSecretsAvailable;
        message = "Provision secrets/secrets.yaml before building or activating this host configuration; BookOrbit and Miniflux require SOPS secrets.";
      }
    ];
  }
  (lib.mkIf encryptedSecretsAvailable {
    sops.defaultSopsFile = secretsFile;

    sops.secrets = {
      "bookorbit-postgres-password" = {
        key = "bookorbit_postgres_password";
        uid = 1000;
        gid = 1000;
        mode = "0400";
        restartUnits = [ "podman-bookorbit.service" ];
      };
      "bookorbit-postgres-password-db" = {
        key = "bookorbit_postgres_password";
        uid = 999;
        gid = 999;
        mode = "0400";
        restartUnits = [ "podman-bookorbit-db.service" ];
      };
      "bookorbit-jwt-secret" = {
        key = "bookorbit_jwt_secret";
        uid = 1000;
        gid = 1000;
        mode = "0400";
        restartUnits = [ "podman-bookorbit.service" ];
      };
      "bookorbit-setup-bootstrap-token" = {
        key = "bookorbit_setup_bootstrap_token";
        uid = 1000;
        gid = 1000;
        mode = "0400";
        restartUnits = [ "podman-bookorbit.service" ];
      };
      "miniflux-postgres-password" = {
        key = "miniflux_postgres_password";
        uid = 999;
        gid = 999;
        mode = "0400";
        restartUnits = [ "podman-miniflux-db.service" ];
      };
      "miniflux-admin-password" = {
        key = "miniflux_admin_password";
        uid = 65534;
        gid = 65534;
        mode = "0400";
        restartUnits = [ "podman-miniflux.service" ];
      };
      "miniflux-database-url" = {
        key = "miniflux_database_url";
        uid = 65534;
        gid = 65534;
        mode = "0400";
        restartUnits = [ "podman-miniflux.service" ];
      };
      "miniflux-config-api-key" = {
        key = "miniflux_config_api_key";
        uid = 0;
        gid = 0;
        mode = "0400";
        restartUnits = [ "miniflux-configure.service" ];
      };
    };
  })
]
