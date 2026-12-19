#!/usr/bin/env bash
set -euo pipefail

run_privileged() {
  if [[ "$EUID" -eq 0 ]]; then "$@"; else sudo "$@"; fi
}

format_timestamp() {
  date --date="@$(( $1 / 1000000 ))" '+%a, %d %b %Y at %H:%M:%S'
}

format_duration() {
  local total=$1
  if (( total >= 3600 )); then
    printf '%dh %dm' "$((total / 3600))" "$(((total % 3600) / 60))"
  elif (( total >= 60 )); then
    printf '%dm %ds' "$((total / 60))" "$((total % 60))"
  else
    printf '%ds' "$total"
  fi
}

show_status() {
  local history started_us finished_us result duration i first_index last_index
  local -a runs=()

  echo "BACKUP STATUS"
  echo "============="

  # Completed oneshot units may be unloaded by systemd, clearing ExecMain*
  # properties. The journal is the persistent record of each run.
  history="$(
    run_privileged journalctl -u rustic-backup.service -o json --no-pager |
      jq -sr '
        [
          .[]
          | {timestamp: (.__REALTIME_TIMESTAMP | tonumber), message: (.MESSAGE // "")}
          | if (.message | startswith("Starting Back up NixOS service data to Filen with Rustic")) then
              . + {kind: "start"}
            elif (.message | startswith("Finished Back up NixOS service data to Filen with Rustic")) then
              . + {kind: "success"}
            elif (
              (.message | startswith("Failed to start Back up NixOS service data to Filen with Rustic"))
              or (.message | startswith("rustic-backup.service: Failed with result"))
            ) then
              . + {kind: "failure"}
            else empty end
        ] as $events
        | ($events | map(select(.kind == "start"))) as $starts
        | [
            $starts | to_entries[] as $entry
            | $entry.value as $start
            | ($starts[$entry.key + 1] // null) as $next_start
            | (
                [
                  $events[]
                  | select(
                      .timestamp > $start.timestamp
                      and ($next_start == null or .timestamp < $next_start.timestamp)
                      and (.kind == "success" or .kind == "failure")
                    )
                ]
                | first
              ) as $finish
            | [
                ($start.timestamp | tostring),
                (if $finish == null then "" else ($finish.timestamp | tostring) end),
                (if $finish == null then "INCOMPLETE" else ($finish.kind | ascii_upcase) end)
              ] | @tsv
          ]
        | .[]
      '
  )"

  if [[ -z "$history" ]]; then
    echo "No backup runs found in the system journal."
  else
    mapfile -t runs <<< "$history"
    echo "Recent backups (newest first):"

    first_index=$(printf '%s\n' "${runs[@]}" | wc -l)
    first_index=$((first_index - 1))
    last_index=$((first_index > 4 ? first_index - 4 : 0))

    for ((i = first_index; i >= last_index; i--)); do
      IFS=$'\t' read -r started_us finished_us result <<< "${runs[$i]}"
      printf '  %s  ' "$(format_timestamp "$started_us")"

      case "$result" in
        SUCCESS)
          duration=$(((finished_us - started_us) / 1000000))
          printf 'Successful (%s)\n' "$(format_duration "$duration")"
          ;;
        FAILURE) printf 'FAILED\n' ;;
        INCOMPLETE)
          if run_privileged systemctl is-active --quiet rustic-backup.service 2>/dev/null; then
            printf 'Running\n'
          else
            printf 'Did not complete\n'
          fi
          ;;
      esac
    done

    IFS=$'\t' read -r started_us finished_us result <<< "${runs[$first_index]}"
    echo
    printf 'Last run: %s\n' "$(format_timestamp "$started_us")"
    case "$result" in
      SUCCESS)
        duration=$(((finished_us - started_us) / 1000000))
        printf 'Result:   Successful — completed in %s.\n' "$(format_duration "$duration")"
        ;;
      FAILURE)
        echo "Result:   FAILED — inspect the recent service log below."
        echo
        echo "Recent error details:"
        run_privileged journalctl -u rustic-backup.service -n 20 -o cat --no-pager || true
        ;;
      INCOMPLETE)
        if run_privileged systemctl is-active --quiet rustic-backup.service 2>/dev/null; then
          echo "Result:   Running."
        else
          echo "Result:   Did not complete; the run may have been interrupted."
          echo
          echo "Recent service log:"
          run_privileged journalctl -u rustic-backup.service -n 20 -o cat --no-pager || true
        fi
        ;;
    esac
  fi

  echo
  if run_privileged systemctl is-active --quiet rustic-backup.timer 2>/dev/null; then
    echo "Automatic backups: Enabled (daily, around 03:30)"
  else
    echo "Automatic backups: Disabled"
  fi

  if run_privileged systemctl is-active --quiet rustic-backup-prune.timer 2>/dev/null; then
    echo "Automatic pruning: Enabled (weekly, Sunday around 05:00)"
  else
    echo "Automatic pruning: Disabled"
  fi
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show a simple summary of backup status
  restore   Interactively restore a snapshot into a safe, separate directory
  prune     Preview retention, then confirm snapshot removal and pruning
  delete-all  Remove every snapshot and prune the repository (irreversible)
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    run_privileged systemctl start rustic-backup.service
    echo "Backup command completed."
    echo
    show_status
    ;;
  status) show_status ;;
  restore) run_privileged rustic-backup-restore ;;
  prune) run_privileged rustic-backup-prune ;;
  delete-all) run_privileged rustic-backup-delete-all ;;
  help|-h|--help) show_help ;;
  *)
    echo "Unknown command: $command" >&2
    show_help >&2
    exit 2
    ;;
esac
