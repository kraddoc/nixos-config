{ config, lib, pkgs, ... }:

let
  cfg = config.services.rusticBackup;

  credentialFiles = [
    "filen-email:/run/secrets/rustic-filen-email"
    "filen-password:/run/secrets/rustic-filen-password"
    "filen-api-key:/run/secrets/rustic-filen-api-key"
    "rustic-password:/run/secrets/rustic-repository-password"
  ];

  runner = pkgs.writeShellScript "rustic-backup-runner" ''
    set -euo pipefail

    mode="''${1:?Expected 'init' or 'backup'}"
    credentials="''${CREDENTIALS_DIRECTORY:?systemd credentials are unavailable}"
    runtime="/run/rustic-backup"
    staging="''${STATE_DIRECTORY:?systemd state directory is unavailable}/staging"

    filen_email="$(<"$credentials/filen-email")"
    filen_password="$(<"$credentials/filen-password")"
    filen_api_key="$(<"$credentials/filen-api-key")"

    if [[ -z "$filen_email" || -z "$filen_password" || -z "$filen_api_key" ]]; then
      echo "Filen credentials are incomplete." >&2
      exit 1
    fi

    install -d -m 0700 "$runtime"
    {
      printf '[filen]\n'
      printf 'type = filen\n'
      printf 'email = %s\n' "$filen_email"
      printf 'password = %s\n' "$(''${pkgs.rclone}/bin/rclone obscure "$filen_password")"
      printf 'api_key = %s\n' "$(''${pkgs.rclone}/bin/rclone obscure "$filen_api_key")"
    } > "$runtime/rclone.conf"
    chmod 0600 "$runtime/rclone.conf"

    case "$mode" in
      init)
        ''${pkgs.rustic}/bin/rustic -P backup init
        ;;
      backup)
        install -d -m 0700 "$staging"
        trap 'rm -f "$staging/bookorbit.sql" "$staging/miniflux.sql"' EXIT

        umask 077
        ''${pkgs.podman}/bin/podman exec --user postgres bookorbit-db \
          pg_dumpall --clean --if-exists --username=bookorbit \
          > "$staging/bookorbit.sql"

        ''${pkgs.podman}/bin/podman exec --user postgres miniflux-db \
          pg_dumpall --clean --if-exists --username=miniflux \
          > "$staging/miniflux.sql"

        ''${pkgs.rustic}/bin/rustic -P backup backup
        ;;
      *)
        echo "Unknown operation: $mode" >&2
        exit 2
        ;;
    esac
  '';

  commonServiceConfig = {
    Type = "oneshot";
    User = "root";
    Group = "root";
    UMask = "0077";
    LoadCredential = credentialFiles;
    RuntimeDirectory = "rustic-backup";
    RuntimeDirectoryMode = "0700";
    StateDirectory = "rustic-backup";
    StateDirectoryMode = "0700";
    CacheDirectory = "rustic";
    CacheDirectoryMode = "0700";
  };
in
{
  options.services.rusticBackup = {
    enable = lib.mkEnableOption "Rustic backups to Filen";

    timer.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable the daily Rustic backup timer after the first restore test.";
    };
  };

  config = lib.mkMerge [
    {
      environment.systemPackages = with pkgs; [
        filen-cli
        rclone
        rustic
      ];
    }

    (lib.mkIf cfg.enable {
      sops.secrets = {
        rustic-filen-email = {
          key = "rustic_filen_email";
          mode = "0400";
        };
        rustic-filen-password = {
          key = "rustic_filen_password";
          mode = "0400";
        };
        rustic-filen-api-key = {
          key = "rustic_filen_api_key";
          mode = "0400";
        };
        rustic-repository-password = {
          key = "rustic_repository_password";
          mode = "0400";
        };
      };

      environment.etc."rustic/backup.toml".source = ./rustic-backup.toml;

      systemd.services.rustic-backup-init = {
        description = "Initialize the Rustic repository on Filen";
        serviceConfig = commonServiceConfig // {
          ExecStart = "''${runner} init";
        };
      };

      systemd.services.rustic-backup = {
        description = "Back up NixOS service data to Filen with Rustic";
        after = [
          "podman-bookorbit-db.service"
          "podman-miniflux-db.service"
        ];
        requires = [
          "podman-bookorbit-db.service"
          "podman-miniflux-db.service"
        ];
        unitConfig = {
          RequiresMountsFor = "/workspace";
          ConditionPathIsMountPoint = "/workspace";
        };
        serviceConfig = commonServiceConfig // {
          ExecStart = "''${runner} backup";
          TimeoutStartSec = "6h";
        };
      };

      systemd.timers.rustic-backup = lib.mkIf cfg.timer.enable {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "*-*-* 03:30:00";
          Persistent = true;
          RandomizedDelaySec = "30m";
          Unit = "rustic-backup.service";
        };
      };
    })
  ];
}
