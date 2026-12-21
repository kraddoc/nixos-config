{
  config,
  lib,
  pkgs,
  ...
}:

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

    mode="''${1:?Expected init, test, restore-test, snapshots, status, check, or backup}"
    exec 9>/run/lock/rustic-backup.lock
    if ! ${pkgs.util-linux}/bin/flock -n 9; then
      echo "Another Rustic operation is already running; wait for it to finish." >&2
      exit 1
    fi

    credentials="''${CREDENTIALS_DIRECTORY:?systemd credentials are unavailable}"
    runtime="/run/rustic-backup-$mode-$BASHPID"
    staging="/workspace/backup-staging/rustic"
    test_staging="/var/lib/rustic-backup-test"
    restore_dir=""

    cleanup() {
      rm -rf "$runtime"
      if [[ "$mode" == "backup" && -d "$staging" ]]; then
        rm -f "$staging/bookorbit.sql" "$staging/miniflux.sql"
      fi
      if [[ "$mode" == "test" ]]; then
        rm -rf "$test_staging"
      fi
      if [[ -n "$restore_dir" ]]; then
        rm -rf "$restore_dir"
      fi
    }
    trap cleanup EXIT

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
      printf 'upload_concurrency = 4\n'
      printf 'password = %s\n' "$(printf '%s' "$filen_password" | ${pkgs.rclone}/bin/rclone obscure -)"
      printf 'api_key = %s\n' "$(printf '%s' "$filen_api_key" | ${pkgs.rclone}/bin/rclone obscure -)"
    } > "$runtime/rclone.conf"
    chmod 0600 "$runtime/rclone.conf"

    export RCLONE_CONFIG="$runtime/rclone.conf"
    export RUSTIC_PASSWORD_FILE="$credentials/rustic-password"
    export RUSTIC_CACHE_DIR="/var/cache/rustic"

    check_filen_storage() {
      local stage="$1" include_repository_size="''${2:-false}"
      local quota_json total used free free_percent repository_json repository_bytes repository_count

      # This measures the entire Filen account, including files unrelated to
      # Rustic. Quota lookup is informational and must never block a backup.
      if ! quota_json="$("${pkgs.rclone}/bin/rclone" about filen: --json 2>/dev/null)"; then
        echo "WARNING: Could not query Filen account capacity during the ''${stage} check." >&2
        return 0
      fi

      if ! printf '%s\n' "$quota_json" | "${pkgs.jq}/bin/jq" -e '
        (.total | type == "number" and . > 0)
        and (.used | type == "number" and . >= 0)
        and (.free | type == "number" and . >= 0)
      ' >/dev/null 2>&1; then
        echo "WARNING: Filen returned an invalid account-capacity response during the ''${stage} check." >&2
        return 0
      fi

      read -r total used free < <(
        printf '%s\n' "$quota_json" | "${pkgs.jq}/bin/jq" -r '[.total, .used, .free] | @tsv'
      )
      free_percent=$((free * 100 / total))

      printf 'Filen capacity (%s): %s free / %s total (%s%% free); %s used.\n' \
        "$stage" \
        "$("${pkgs.coreutils}/bin/numfmt" --to=iec-i --suffix=B "$free")" \
        "$("${pkgs.coreutils}/bin/numfmt" --to=iec-i --suffix=B "$total")" \
        "$free_percent" \
        "$("${pkgs.coreutils}/bin/numfmt" --to=iec-i --suffix=B "$used")"

      if (( free * 100 < total * 10 )); then
        echo "CRITICAL: Less than 10% of the Filen account quota is free." >&2
      elif (( free * 100 < total * 20 )); then
        echo "WARNING: Less than 20% of the Filen account quota is free." >&2
      elif (( free * 100 < total * 50 )); then
        echo "NOTICE: Less than 50% of the Filen account quota is free." >&2
      fi

      if [[ "$include_repository_size" == "true" ]]; then
        # Measure only the Rustic repository separately. This does not affect
        # capacity thresholds, which always use account-wide free space.
        if ! repository_json="$("${pkgs.rclone}/bin/rclone" size filen:Backups/irkalla --json 2>/dev/null)"; then
          echo "WARNING: Could not measure the Rustic backup repository size." >&2
        elif printf '%s\n' "$repository_json" | "${pkgs.jq}/bin/jq" -e '
          (.bytes | type == "number" and . >= 0)
          and (.count | type == "number" and . >= 0)
        ' >/dev/null 2>&1; then
          read -r repository_bytes repository_count < <(
            printf '%s\n' "$repository_json" | "${pkgs.jq}/bin/jq" -r '[.bytes, .count] | @tsv'
          )
          printf 'Filen backup repository: %s across %s objects.\n' \
            "$("${pkgs.coreutils}/bin/numfmt" --to=iec-i --suffix=B "$repository_bytes")" \
            "$repository_count"
        else
          echo "WARNING: Filen returned an invalid backup-repository size response." >&2
        fi
      fi
    }

    case "$mode" in
      init)
        ${pkgs.rustic}/bin/rustic -P backup init
        ;;
      test)
        install -d -m 0700 "$test_staging"
        cat /etc/hostname > "$test_staging/hostname"
        chmod 0600 "$test_staging/hostname"
        ${pkgs.rustic}/bin/rustic -P test backup
        ;;
      restore-test)
        restore_dir="$(mktemp -d /var/tmp/rustic-restore.XXXXXX)"
        ${pkgs.rustic}/bin/rustic -P test restore \
          latest:/var/lib/rustic-backup-test/ "$restore_dir/" \
          --filter-paths /var/lib/rustic-backup-test
        cmp /etc/hostname "$restore_dir/hostname"
        echo "Rustic test snapshot restored and verified."
        ;;
      snapshots)
        ${pkgs.rustic}/bin/rustic -P backup snapshots --all
        ;;
      status)
        # Capacity is independent of Rustic snapshot metadata: report it even
        # when the repository query fails.
        check_filen_storage "status" true
        snapshot_json="$("${pkgs.rustic}/bin/rustic" -P backup snapshots --json)"
        summary="$(printf '%s\n' "$snapshot_json" | "${pkgs.jq}/bin/jq" -cs '
          # Rustic emits either a plain snapshot array (when ungrouped) or
          # an array of groups, each containing its own snapshots array.
          # Unwrap both levels before selecting the newest snapshot.
          [
            .[]
            | if type == "array" then .[] else . end
            | if type == "object" and (.snapshots | type) == "array" then .snapshots[] else . end
          ]
          | sort_by(.time // .timestamp // "")
          | . as $items
          | {
              count: ($items | length),
              latest_id: (($items | last // {}).id // ($items | last // {}).snapshot_id // ($items | last // {}).short_id // "none"),
              latest_time: (($items | last // {}).time // ($items | last // {}).timestamp // "unknown")
            }
        ')"
        printf 'SNAPSHOT_SUMMARY %s\n' "$summary"
        ;;
      check)
        ${pkgs.rustic}/bin/rustic -P backup check
        ;;
      backup)
        # Preflight is informational: attempt the backup even when capacity is low
        # or the quota endpoint is unavailable.
        check_filen_storage "before backup"
        install -d -m 0700 "$staging"

        umask 077
        ${config.virtualisation.podman.package}/bin/podman exec --user postgres bookorbit-db \
          pg_dumpall --clean --if-exists --username=bookorbit \
          > "$staging/bookorbit.sql"

        ${config.virtualisation.podman.package}/bin/podman exec --user postgres miniflux-db \
          pg_dumpall --clean --if-exists --username=miniflux \
          > "$staging/miniflux.sql"

        if ${pkgs.rustic}/bin/rustic -P backup backup; then
          check_filen_storage "after backup" true
        else
          backup_status=$?
          echo "ERROR: Rustic backup failed; checking Filen capacity after the failed attempt." >&2
          check_filen_storage "after failed backup" true
          exit "$backup_status"
        fi
        ;;
      *)
        echo "Unknown operation: $mode" >&2
        exit 2
        ;;
    esac
  '';

  pruneScript = pkgs.writeShellScriptBin "rustic-backup-prune" (
    builtins.readFile ./rustic-backup-prune.sh
  );

  commonServiceConfig = {
    Type = "oneshot";
    User = "root";
    Group = "root";
    UMask = "0077";
    LoadCredential = credentialFiles;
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
      description = "Enable scheduled backups, pruning, and integrity checks after a successful restore test.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      filen-cli
      jq
      rclone
      rustic
      util-linux
      (writeShellScriptBin "backup" (builtins.readFile ./backup.sh))
      (writeShellScriptBin "rustic-backup-restore" (builtins.readFile ./rustic-backup-restore.sh))
      pruneScript
      (writeShellScriptBin "rustic-backup-delete-all" (builtins.readFile ./rustic-backup-delete-all.sh))
    ];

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

    environment.etc."rustic/backup.toml".source = ./backup.toml;
    environment.etc."rustic/test.toml".source = ./test.toml;
    environment.etc."rustic/retention.toml".source = ./retention.toml;

    systemd.services.rustic-backup-init = {
      description = "Initialize the Rustic repository on Filen";
      after = [ "sops-install-secrets.service" ];
      requires = [ "sops-install-secrets.service" ];
      path = [
        pkgs.coreutils
        pkgs.diffutils
        pkgs.rclone
      ];
      serviceConfig = commonServiceConfig // {
        ExecStart = "${runner} init";
      };
    };

    systemd.services.rustic-backup-test = {
      description = "Test Rustic upload using /etc/hostname";
      after = [ "sops-install-secrets.service" ];
      requires = [ "sops-install-secrets.service" ];
      path = [
        pkgs.coreutils
        pkgs.diffutils
        pkgs.rclone
      ];
      serviceConfig = commonServiceConfig // {
        ExecStart = "${runner} test";
      };
    };

    systemd.services.rustic-backup-restore-test = {
      description = "Restore and verify the Rustic connectivity test snapshot";
      after = [ "sops-install-secrets.service" ];
      requires = [ "sops-install-secrets.service" ];
      path = [
        pkgs.coreutils
        pkgs.diffutils
        pkgs.rclone
      ];
      serviceConfig = commonServiceConfig // {
        ExecStart = "${runner} restore-test";
      };
    };

    systemd.services.rustic-backup-snapshots = {
      description = "List Rustic backup snapshots";
      after = [ "sops-install-secrets.service" ];
      requires = [ "sops-install-secrets.service" ];
      path = [
        pkgs.coreutils
        pkgs.diffutils
        pkgs.rclone
      ];
      serviceConfig = commonServiceConfig // {
        ExecStart = "${runner} snapshots";
      };
    };

    systemd.services.rustic-backup-status = {
      description = "Query Filen storage and Rustic repository status";
      after = [ "sops-install-secrets.service" ];
      requires = [ "sops-install-secrets.service" ];
      path = [
        pkgs.coreutils
        pkgs.diffutils
        pkgs.jq
        pkgs.rclone
      ];
      serviceConfig = commonServiceConfig // {
        ExecStart = "${runner} status";
        TimeoutStartSec = "10min";
      };
    };

    systemd.services.rustic-backup-check = {
      description = "Check Rustic backup repository integrity";
      after = [ "sops-install-secrets.service" ];
      requires = [ "sops-install-secrets.service" ];
      path = [
        pkgs.coreutils
        pkgs.diffutils
        pkgs.rclone
      ];
      serviceConfig = commonServiceConfig // {
        ExecStart = "${runner} check";
        TimeoutStartSec = "6h";
      };
    };

    systemd.services.rustic-backup = {
      description = "Back up NixOS service data to Filen with Rustic";
      after = [
        "sops-install-secrets.service"
        "podman-bookorbit-db.service"
        "podman-miniflux-db.service"
      ];
      requires = [
        "sops-install-secrets.service"
        "podman-bookorbit-db.service"
        "podman-miniflux-db.service"
      ];
      path = [
        pkgs.coreutils
        pkgs.diffutils
        pkgs.rclone
      ];
      unitConfig = {
        RequiresMountsFor = "/workspace";
        ConditionPathIsMountPoint = "/workspace";
      };
      serviceConfig = commonServiceConfig // {
        ExecStart = "${runner} backup";
        TimeoutStartSec = "6h";
      };
    };

    systemd.services.rustic-backup-prune = {
      description = "Apply Rustic backup retention and prune the Filen repository";
      after = [ "sops-install-secrets.service" ];
      requires = [ "sops-install-secrets.service" ];
      path = [
        pkgs.coreutils
        pkgs.jq
        pkgs.rclone
        pkgs.rustic
        pkgs.util-linux
      ];
      serviceConfig = commonServiceConfig // {
        ExecStart = "${pruneScript}/bin/rustic-backup-prune --scheduled";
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

    systemd.timers.rustic-backup-check = lib.mkIf cfg.timer.enable {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "Sat *-*-* 06:00:00";
        Persistent = true;
        RandomizedDelaySec = "30m";
        Unit = "rustic-backup-check.service";
      };
    };

    systemd.timers.rustic-backup-prune = lib.mkIf cfg.timer.enable {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "Sun *-*-* 05:00:00";
        Persistent = true;
        RandomizedDelaySec = "30m";
        Unit = "rustic-backup-prune.service";
      };
    };
  };
}
