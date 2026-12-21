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

# Respect NO_COLOR and disable ANSI styling when stdout is not a terminal.
if [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != "dumb" ]]; then
  BOLD=

show_timer_status() {
  local unit label state last_trigger next_trigger
  unit=$1
  label=$2
  state="$(run_privileged systemctl show "$unit" -p ActiveState --value 2>/dev/null || printf 'unknown')"
  last_trigger="$(run_privileged systemctl show "$unit" -p LastTriggerUSec --value 2>/dev/null || printf 'never')"
  next_trigger="$(run_privileged systemctl show "$unit" -p NextElapseUSecRealtime --value 2>/dev/null || printf 'not scheduled')"
  printf '%-18s %s; last: %s; next: %s\n' "$label" "$state" "${last_trigger:-never}" "${next_trigger:-not scheduled}"
}

show_unit_result() {
  local unit label event timestamp message
  unit=$1
  label=$2
  event="$(
    run_privileged journalctl -u "$unit" -o json --no-pager 2>/dev/null |
      jq -sr '
        [
          .[]
          | {
              timestamp: (.__REALTIME_TIMESTAMP // "0"),
              message: (.MESSAGE // "")
            }
          | select(
              (.message | startswith("Finished "))
              or (.message | startswith("Failed to start "))
              or (.message | contains(".service: Failed with result"))
            )
        ]
        | last // empty
        | [.timestamp, .message] | @tsv
      ' || true
  )"
  if [[ -z "$event" ]]; then
    printf '%-20s No recorded result\n' "$label"
    return
  fi
  IFS=$'\t' read -r timestamp message <<< "$event"
  if [[ "$message" == Finished* ]]; then
    printf '%-20s SUCCESS at %s\n' "$label" "$(format_timestamp "$timestamp")"
  else
    printf '%-20s FAILED at %s\n' "$label" "$(format_timestamp "$timestamp")"
  fi
}

show_repository_status() {
  local cursor log summary busy=0 unit
  for unit in rustic-backup.service rustic-backup-prune.service rustic-backup-check.service rustic-backup-status.service; do
    if run_privileged systemctl is-active --quiet "$unit" 2>/dev/null; then
      busy=1
    fi
  done
  if (( busy )); then
    echo "Repository:       Not queried (another Rustic operation is running)."
    return
  fi

  cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"
  if [[ -z "$cursor" ]]; then
    echo "Repository:       Status unavailable (could not establish journal cursor)."
    return
  fi
  if ! run_privileged systemctl start rustic-backup-status.service; then
    echo "Repository:       Unavailable (snapshot query failed)."
    return
  fi
  log="$(run_privileged journalctl -u rustic-backup-status.service --after-cursor="$cursor" -o cat --no-pager 2>/dev/null || true)"
  summary="$(sed -n 's/^SNAPSHOT_SUMMARY //p' <<< "$log" | tail -n 1)"
  capacity="$(sed -n 's/^Filen capacity (status): //p' <<< "$log" | tail -n 1)"
  repository_size="$(sed -n 's/^Filen backup repository: //p' <<< "$log" | tail -n 1)"
  warnings="$(grep -E '^(WARNING|NOTICE|CRITICAL):' <<< "$log" || true)"
  if [[ -n "$capacity" ]]; then
    if [[ "$capacity" =~ \\(([0-9]+)%\\ free\\) ]]; then
      free_percent="${BASH_REMATCH[1]}"
      if (( free_percent < 10 )); then state=critical
      elif (( free_percent < 20 )); then state=failed
      elif (( free_percent < 50 )); then state=notice
      else state=healthy
      fi
    else
      state=unknown
    fi
    print_status "$state" "Filen account" "$capacity"
  else
    print_status warning "Filen account" "Capacity unavailable"
  fi
  if [[ -n "$repository_size" ]]; then
    print_status healthy "Rustic repository" "$repository_size"
  else
    print_status warning "Rustic repository" "Size unavailable"
  fi
  if [[ -n "$warnings" ]]; then
    while IFS= read -r warning; do
      [[ -n "$warning" ]] && printf '  %s%s%s\\n' "$YELLOW" "$warning" "$RESET"
    done <<< "$warnings"
  fi
  if [[ -z "$summary" ]] || ! jq -e 'has("count") and has("latest_id") and has("latest_time")' <<< "$summary" >/dev/null 2>&1; then
    echo "Repository:       Status unavailable (could not read snapshot summary)."
    return
  fi
  printf 'Repository:       Available\n'
  printf 'Snapshots:        %s\n' "$(jq -r '.count' <<< "$summary")"
  printf 'Latest snapshot:  %s (%s)\n' "$(jq -r '.latest_id' <<< "$summary")" "$(jq -r '.latest_time' <<< "$summary")"
}

show_status() {
  local history started_us finished_us result duration i first_index last_index last_success_us now_seconds age_seconds
  local -a runs=()

  printf '%s%s%s\\n' "$BOLD" "BACKUP STATUS" "$RESET"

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
    section "RECENT RUNS"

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

  last_success_us=""
  for ((i = ${#runs[@]} - 1; i >= 0; i--)); do
    IFS=$'\t' read -r started_us finished_us result <<< "${runs[$i]}"
    if [[ "$result" == SUCCESS ]]; then
      last_success_us=$finished_us
      break
    fi
  done
  if [[ -n "$last_success_us" ]]; then
    now_seconds="$(date +%s)"
    age_seconds=$((now_seconds - last_success_us / 1000000))
    if (( age_seconds > 26 * 3600 )); then
      printf 'Freshness: OVERDUE — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    else
      printf 'Freshness: OK — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    fi
  else
    echo "Freshness: No successful backup is recorded."
  fi

  echo
  section "SCHEDULE"
  show_timer_status rustic-backup.timer "Backup timer"
  show_timer_status rustic-backup-prune.timer "Prune timer"
  show_timer_status rustic-backup-check.timer "Check timer"

  echo
  section "MAINTENANCE"
  show_unit_result rustic-backup-prune.service "Last prune"
  show_unit_result rustic-backup-check.service "Last integrity check"

  section "STORAGE"
  show_repository_status
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show backup history, schedule, repository, and integrity status
  restore   Interactively restore a snapshot into a safe, separate directory
  prune     Preview retention, then confirm snapshot removal and pruning
  delete-all  Remove every snapshot and prune the repository (irreversible)
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    journal_cursor=""
    quota_report=""
    backup_result=0
    journal_cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"

    if run_privileged systemctl start rustic-backup.service; then
      :
    else
      backup_result=$?
    fi

    if [[ -n "$journal_cursor" ]]; then
      quota_report="$(
        run_privileged journalctl -u rustic-backup.service --after-cursor="$journal_cursor" -o cat --no-pager 2>/dev/null |
          grep -E '^(Filen capacity|Filen backup repository|NOTICE: Filen|WARNING: (Could not query Filen|Filen returned|Could not measure the Rustic)|CRITICAL: Filen|ERROR: Rustic backup)' || true
      )"
      if [[ -n "$quota_report" ]]; then
        echo
        echo "FILEN STORAGE"
        printf '%s\n' "$quota_report"
      fi
    fi

    if (( backup_result != 0 )); then
      echo
      echo "Backup command failed. Recent service log:"
      run_privileged journalctl -u rustic-backup.service -n 30 -o cat --no-pager || true
      exit "$backup_result"
    fi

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
\033[1m'; DIM=

show_timer_status() {
  local unit label state last_trigger next_trigger
  unit=$1
  label=$2
  state="$(run_privileged systemctl show "$unit" -p ActiveState --value 2>/dev/null || printf 'unknown')"
  last_trigger="$(run_privileged systemctl show "$unit" -p LastTriggerUSec --value 2>/dev/null || printf 'never')"
  next_trigger="$(run_privileged systemctl show "$unit" -p NextElapseUSecRealtime --value 2>/dev/null || printf 'not scheduled')"
  printf '%-18s %s; last: %s; next: %s\n' "$label" "$state" "${last_trigger:-never}" "${next_trigger:-not scheduled}"
}

show_unit_result() {
  local unit label event timestamp message
  unit=$1
  label=$2
  event="$(
    run_privileged journalctl -u "$unit" -o json --no-pager 2>/dev/null |
      jq -sr '
        [
          .[]
          | {
              timestamp: (.__REALTIME_TIMESTAMP // "0"),
              message: (.MESSAGE // "")
            }
          | select(
              (.message | startswith("Finished "))
              or (.message | startswith("Failed to start "))
              or (.message | contains(".service: Failed with result"))
            )
        ]
        | last // empty
        | [.timestamp, .message] | @tsv
      ' || true
  )"
  if [[ -z "$event" ]]; then
    printf '%-20s No recorded result\n' "$label"
    return
  fi
  IFS=$'\t' read -r timestamp message <<< "$event"
  if [[ "$message" == Finished* ]]; then
    printf '%-20s SUCCESS at %s\n' "$label" "$(format_timestamp "$timestamp")"
  else
    printf '%-20s FAILED at %s\n' "$label" "$(format_timestamp "$timestamp")"
  fi
}

show_repository_status() {
  local cursor log summary busy=0 unit
  for unit in rustic-backup.service rustic-backup-prune.service rustic-backup-check.service; do
    if run_privileged systemctl is-active --quiet "$unit" 2>/dev/null; then
      busy=1
    fi
  done
  if (( busy )); then
    echo "Repository:       Not queried (another Rustic operation is running)."
    return
  fi

  cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"
  if [[ -z "$cursor" ]]; then
    echo "Repository:       Status unavailable (could not establish journal cursor)."
    return
  fi
  if ! run_privileged systemctl start rustic-backup-status.service; then
    echo "Repository:       Unavailable (snapshot query failed)."
    return
  fi
  log="$(run_privileged journalctl -u rustic-backup-status.service --after-cursor="$cursor" -o cat --no-pager 2>/dev/null || true)"
  summary="$(sed -n 's/^SNAPSHOT_SUMMARY //p' <<< "$log" | tail -n 1)"
  if [[ -z "$summary" ]] || ! jq -e 'has("count") and has("latest_id") and has("latest_time")' <<< "$summary" >/dev/null 2>&1; then
    echo "Repository:       Status unavailable (could not read snapshot summary)."
    return
  fi
  printf 'Repository:       Available\n'
  printf 'Snapshots:        %s\n' "$(jq -r '.count' <<< "$summary")"
  printf 'Latest snapshot:  %s (%s)\n' "$(jq -r '.latest_id' <<< "$summary")" "$(jq -r '.latest_time' <<< "$summary")"
}

show_status() {
  local history started_us finished_us result duration i first_index last_index last_success_us now_seconds age_seconds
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

  last_success_us=""
  for ((i = ${#runs[@]} - 1; i >= 0; i--)); do
    IFS=$'\t' read -r started_us finished_us result <<< "${runs[$i]}"
    if [[ "$result" == SUCCESS ]]; then
      last_success_us=$finished_us
      break
    fi
  done
  if [[ -n "$last_success_us" ]]; then
    now_seconds="$(date +%s)"
    age_seconds=$((now_seconds - last_success_us / 1000000))
    if (( age_seconds > 26 * 3600 )); then
      printf 'Freshness: OVERDUE — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    else
      printf 'Freshness: OK — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    fi
  else
    echo "Freshness: No successful backup is recorded."
  fi

  section "SCHEDULE"
  show_timer_status rustic-backup.timer "Backup timer"
  show_timer_status rustic-backup-prune.timer "Prune timer"
  show_timer_status rustic-backup-check.timer "Check timer"

  echo
  echo "RECENT OPERATIONS"
  show_unit_result rustic-backup-prune.service "Last prune"
  show_unit_result rustic-backup-check.service "Last integrity check"

  echo
  echo "REPOSITORY"
  show_repository_status
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show backup history, schedule, repository, and integrity status
  restore   Interactively restore a snapshot into a safe, separate directory
  prune     Preview retention, then confirm snapshot removal and pruning
  delete-all  Remove every snapshot and prune the repository (irreversible)
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    journal_cursor=""
    quota_report=""
    backup_result=0
    journal_cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"

    if run_privileged systemctl start rustic-backup.service; then
      :
    else
      backup_result=$?
    fi

    if [[ -n "$journal_cursor" ]]; then
      quota_report="$(
        run_privileged journalctl -u rustic-backup.service --after-cursor="$journal_cursor" -o cat --no-pager 2>/dev/null |
          grep -E '^(Filen capacity|Filen backup repository|NOTICE: Filen|WARNING: (Could not query Filen|Filen returned|Could not measure the Rustic)|CRITICAL: Filen|ERROR: Rustic backup)' || true
      )"
      if [[ -n "$quota_report" ]]; then
        echo
        echo "FILEN STORAGE"
        printf '%s\n' "$quota_report"
      fi
    fi

    if (( backup_result != 0 )); then
      echo
      echo "Backup command failed. Recent service log:"
      run_privileged journalctl -u rustic-backup.service -n 30 -o cat --no-pager || true
      exit "$backup_result"
    fi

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
\033[2m'; RESET=

show_timer_status() {
  local unit label state last_trigger next_trigger
  unit=$1
  label=$2
  state="$(run_privileged systemctl show "$unit" -p ActiveState --value 2>/dev/null || printf 'unknown')"
  last_trigger="$(run_privileged systemctl show "$unit" -p LastTriggerUSec --value 2>/dev/null || printf 'never')"
  next_trigger="$(run_privileged systemctl show "$unit" -p NextElapseUSecRealtime --value 2>/dev/null || printf 'not scheduled')"
  printf '%-18s %s; last: %s; next: %s\n' "$label" "$state" "${last_trigger:-never}" "${next_trigger:-not scheduled}"
}

show_unit_result() {
  local unit label event timestamp message
  unit=$1
  label=$2
  event="$(
    run_privileged journalctl -u "$unit" -o json --no-pager 2>/dev/null |
      jq -sr '
        [
          .[]
          | {
              timestamp: (.__REALTIME_TIMESTAMP // "0"),
              message: (.MESSAGE // "")
            }
          | select(
              (.message | startswith("Finished "))
              or (.message | startswith("Failed to start "))
              or (.message | contains(".service: Failed with result"))
            )
        ]
        | last // empty
        | [.timestamp, .message] | @tsv
      ' || true
  )"
  if [[ -z "$event" ]]; then
    printf '%-20s No recorded result\n' "$label"
    return
  fi
  IFS=$'\t' read -r timestamp message <<< "$event"
  if [[ "$message" == Finished* ]]; then
    printf '%-20s SUCCESS at %s\n' "$label" "$(format_timestamp "$timestamp")"
  else
    printf '%-20s FAILED at %s\n' "$label" "$(format_timestamp "$timestamp")"
  fi
}

show_repository_status() {
  local cursor log summary busy=0 unit
  for unit in rustic-backup.service rustic-backup-prune.service rustic-backup-check.service; do
    if run_privileged systemctl is-active --quiet "$unit" 2>/dev/null; then
      busy=1
    fi
  done
  if (( busy )); then
    echo "Repository:       Not queried (another Rustic operation is running)."
    return
  fi

  cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"
  if [[ -z "$cursor" ]]; then
    echo "Repository:       Status unavailable (could not establish journal cursor)."
    return
  fi
  if ! run_privileged systemctl start rustic-backup-status.service; then
    echo "Repository:       Unavailable (snapshot query failed)."
    return
  fi
  log="$(run_privileged journalctl -u rustic-backup-status.service --after-cursor="$cursor" -o cat --no-pager 2>/dev/null || true)"
  summary="$(sed -n 's/^SNAPSHOT_SUMMARY //p' <<< "$log" | tail -n 1)"
  if [[ -z "$summary" ]] || ! jq -e 'has("count") and has("latest_id") and has("latest_time")' <<< "$summary" >/dev/null 2>&1; then
    echo "Repository:       Status unavailable (could not read snapshot summary)."
    return
  fi
  printf 'Repository:       Available\n'
  printf 'Snapshots:        %s\n' "$(jq -r '.count' <<< "$summary")"
  printf 'Latest snapshot:  %s (%s)\n' "$(jq -r '.latest_id' <<< "$summary")" "$(jq -r '.latest_time' <<< "$summary")"
}

show_status() {
  local history started_us finished_us result duration i first_index last_index last_success_us now_seconds age_seconds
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

  last_success_us=""
  for ((i = ${#runs[@]} - 1; i >= 0; i--)); do
    IFS=$'\t' read -r started_us finished_us result <<< "${runs[$i]}"
    if [[ "$result" == SUCCESS ]]; then
      last_success_us=$finished_us
      break
    fi
  done
  if [[ -n "$last_success_us" ]]; then
    now_seconds="$(date +%s)"
    age_seconds=$((now_seconds - last_success_us / 1000000))
    if (( age_seconds > 26 * 3600 )); then
      printf 'Freshness: OVERDUE — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    else
      printf 'Freshness: OK — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    fi
  else
    echo "Freshness: No successful backup is recorded."
  fi

  echo
  echo "SCHEDULE"
  show_timer_status rustic-backup.timer "Backup timer"
  show_timer_status rustic-backup-prune.timer "Prune timer"
  show_timer_status rustic-backup-check.timer "Check timer"

  echo
  echo "RECENT OPERATIONS"
  show_unit_result rustic-backup-prune.service "Last prune"
  show_unit_result rustic-backup-check.service "Last integrity check"

  echo
  echo "REPOSITORY"
  show_repository_status
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show backup history, schedule, repository, and integrity status
  restore   Interactively restore a snapshot into a safe, separate directory
  prune     Preview retention, then confirm snapshot removal and pruning
  delete-all  Remove every snapshot and prune the repository (irreversible)
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    journal_cursor=""
    quota_report=""
    backup_result=0
    journal_cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"

    if run_privileged systemctl start rustic-backup.service; then
      :
    else
      backup_result=$?
    fi

    if [[ -n "$journal_cursor" ]]; then
      quota_report="$(
        run_privileged journalctl -u rustic-backup.service --after-cursor="$journal_cursor" -o cat --no-pager 2>/dev/null |
          grep -E '^(Filen capacity|Filen backup repository|NOTICE: Filen|WARNING: (Could not query Filen|Filen returned|Could not measure the Rustic)|CRITICAL: Filen|ERROR: Rustic backup)' || true
      )"
      if [[ -n "$quota_report" ]]; then
        echo
        echo "FILEN STORAGE"
        printf '%s\n' "$quota_report"
      fi
    fi

    if (( backup_result != 0 )); then
      echo
      echo "Backup command failed. Recent service log:"
      run_privileged journalctl -u rustic-backup.service -n 30 -o cat --no-pager || true
      exit "$backup_result"
    fi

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
\033[0m'
  GREEN=

show_timer_status() {
  local unit label state last_trigger next_trigger
  unit=$1
  label=$2
  state="$(run_privileged systemctl show "$unit" -p ActiveState --value 2>/dev/null || printf 'unknown')"
  last_trigger="$(run_privileged systemctl show "$unit" -p LastTriggerUSec --value 2>/dev/null || printf 'never')"
  next_trigger="$(run_privileged systemctl show "$unit" -p NextElapseUSecRealtime --value 2>/dev/null || printf 'not scheduled')"
  printf '%-18s %s; last: %s; next: %s\n' "$label" "$state" "${last_trigger:-never}" "${next_trigger:-not scheduled}"
}

show_unit_result() {
  local unit label event timestamp message
  unit=$1
  label=$2
  event="$(
    run_privileged journalctl -u "$unit" -o json --no-pager 2>/dev/null |
      jq -sr '
        [
          .[]
          | {
              timestamp: (.__REALTIME_TIMESTAMP // "0"),
              message: (.MESSAGE // "")
            }
          | select(
              (.message | startswith("Finished "))
              or (.message | startswith("Failed to start "))
              or (.message | contains(".service: Failed with result"))
            )
        ]
        | last // empty
        | [.timestamp, .message] | @tsv
      ' || true
  )"
  if [[ -z "$event" ]]; then
    printf '%-20s No recorded result\n' "$label"
    return
  fi
  IFS=$'\t' read -r timestamp message <<< "$event"
  if [[ "$message" == Finished* ]]; then
    printf '%-20s SUCCESS at %s\n' "$label" "$(format_timestamp "$timestamp")"
  else
    printf '%-20s FAILED at %s\n' "$label" "$(format_timestamp "$timestamp")"
  fi
}

show_repository_status() {
  local cursor log summary busy=0 unit
  for unit in rustic-backup.service rustic-backup-prune.service rustic-backup-check.service; do
    if run_privileged systemctl is-active --quiet "$unit" 2>/dev/null; then
      busy=1
    fi
  done
  if (( busy )); then
    echo "Repository:       Not queried (another Rustic operation is running)."
    return
  fi

  cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"
  if [[ -z "$cursor" ]]; then
    echo "Repository:       Status unavailable (could not establish journal cursor)."
    return
  fi
  if ! run_privileged systemctl start rustic-backup-status.service; then
    echo "Repository:       Unavailable (snapshot query failed)."
    return
  fi
  log="$(run_privileged journalctl -u rustic-backup-status.service --after-cursor="$cursor" -o cat --no-pager 2>/dev/null || true)"
  summary="$(sed -n 's/^SNAPSHOT_SUMMARY //p' <<< "$log" | tail -n 1)"
  if [[ -z "$summary" ]] || ! jq -e 'has("count") and has("latest_id") and has("latest_time")' <<< "$summary" >/dev/null 2>&1; then
    echo "Repository:       Status unavailable (could not read snapshot summary)."
    return
  fi
  printf 'Repository:       Available\n'
  printf 'Snapshots:        %s\n' "$(jq -r '.count' <<< "$summary")"
  printf 'Latest snapshot:  %s (%s)\n' "$(jq -r '.latest_id' <<< "$summary")" "$(jq -r '.latest_time' <<< "$summary")"
}

show_status() {
  local history started_us finished_us result duration i first_index last_index last_success_us now_seconds age_seconds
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

  last_success_us=""
  for ((i = ${#runs[@]} - 1; i >= 0; i--)); do
    IFS=$'\t' read -r started_us finished_us result <<< "${runs[$i]}"
    if [[ "$result" == SUCCESS ]]; then
      last_success_us=$finished_us
      break
    fi
  done
  if [[ -n "$last_success_us" ]]; then
    now_seconds="$(date +%s)"
    age_seconds=$((now_seconds - last_success_us / 1000000))
    if (( age_seconds > 26 * 3600 )); then
      printf 'Freshness: OVERDUE — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    else
      printf 'Freshness: OK — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    fi
  else
    echo "Freshness: No successful backup is recorded."
  fi

  echo
  echo "SCHEDULE"
  show_timer_status rustic-backup.timer "Backup timer"
  show_timer_status rustic-backup-prune.timer "Prune timer"
  show_timer_status rustic-backup-check.timer "Check timer"

  echo
  echo "RECENT OPERATIONS"
  show_unit_result rustic-backup-prune.service "Last prune"
  show_unit_result rustic-backup-check.service "Last integrity check"

  echo
  echo "REPOSITORY"
  show_repository_status
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show backup history, schedule, repository, and integrity status
  restore   Interactively restore a snapshot into a safe, separate directory
  prune     Preview retention, then confirm snapshot removal and pruning
  delete-all  Remove every snapshot and prune the repository (irreversible)
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    journal_cursor=""
    quota_report=""
    backup_result=0
    journal_cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"

    if run_privileged systemctl start rustic-backup.service; then
      :
    else
      backup_result=$?
    fi

    if [[ -n "$journal_cursor" ]]; then
      quota_report="$(
        run_privileged journalctl -u rustic-backup.service --after-cursor="$journal_cursor" -o cat --no-pager 2>/dev/null |
          grep -E '^(Filen capacity|Filen backup repository|NOTICE: Filen|WARNING: (Could not query Filen|Filen returned|Could not measure the Rustic)|CRITICAL: Filen|ERROR: Rustic backup)' || true
      )"
      if [[ -n "$quota_report" ]]; then
        echo
        echo "FILEN STORAGE"
        printf '%s\n' "$quota_report"
      fi
    fi

    if (( backup_result != 0 )); then
      echo
      echo "Backup command failed. Recent service log:"
      run_privileged journalctl -u rustic-backup.service -n 30 -o cat --no-pager || true
      exit "$backup_result"
    fi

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
\033[32m'; YELLOW=

show_timer_status() {
  local unit label state last_trigger next_trigger
  unit=$1
  label=$2
  state="$(run_privileged systemctl show "$unit" -p ActiveState --value 2>/dev/null || printf 'unknown')"
  last_trigger="$(run_privileged systemctl show "$unit" -p LastTriggerUSec --value 2>/dev/null || printf 'never')"
  next_trigger="$(run_privileged systemctl show "$unit" -p NextElapseUSecRealtime --value 2>/dev/null || printf 'not scheduled')"
  printf '%-18s %s; last: %s; next: %s\n' "$label" "$state" "${last_trigger:-never}" "${next_trigger:-not scheduled}"
}

show_unit_result() {
  local unit label event timestamp message
  unit=$1
  label=$2
  event="$(
    run_privileged journalctl -u "$unit" -o json --no-pager 2>/dev/null |
      jq -sr '
        [
          .[]
          | {
              timestamp: (.__REALTIME_TIMESTAMP // "0"),
              message: (.MESSAGE // "")
            }
          | select(
              (.message | startswith("Finished "))
              or (.message | startswith("Failed to start "))
              or (.message | contains(".service: Failed with result"))
            )
        ]
        | last // empty
        | [.timestamp, .message] | @tsv
      ' || true
  )"
  if [[ -z "$event" ]]; then
    printf '%-20s No recorded result\n' "$label"
    return
  fi
  IFS=$'\t' read -r timestamp message <<< "$event"
  if [[ "$message" == Finished* ]]; then
    printf '%-20s SUCCESS at %s\n' "$label" "$(format_timestamp "$timestamp")"
  else
    printf '%-20s FAILED at %s\n' "$label" "$(format_timestamp "$timestamp")"
  fi
}

show_repository_status() {
  local cursor log summary busy=0 unit
  for unit in rustic-backup.service rustic-backup-prune.service rustic-backup-check.service; do
    if run_privileged systemctl is-active --quiet "$unit" 2>/dev/null; then
      busy=1
    fi
  done
  if (( busy )); then
    echo "Repository:       Not queried (another Rustic operation is running)."
    return
  fi

  cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"
  if [[ -z "$cursor" ]]; then
    echo "Repository:       Status unavailable (could not establish journal cursor)."
    return
  fi
  if ! run_privileged systemctl start rustic-backup-status.service; then
    echo "Repository:       Unavailable (snapshot query failed)."
    return
  fi
  log="$(run_privileged journalctl -u rustic-backup-status.service --after-cursor="$cursor" -o cat --no-pager 2>/dev/null || true)"
  summary="$(sed -n 's/^SNAPSHOT_SUMMARY //p' <<< "$log" | tail -n 1)"
  if [[ -z "$summary" ]] || ! jq -e 'has("count") and has("latest_id") and has("latest_time")' <<< "$summary" >/dev/null 2>&1; then
    echo "Repository:       Status unavailable (could not read snapshot summary)."
    return
  fi
  printf 'Repository:       Available\n'
  printf 'Snapshots:        %s\n' "$(jq -r '.count' <<< "$summary")"
  printf 'Latest snapshot:  %s (%s)\n' "$(jq -r '.latest_id' <<< "$summary")" "$(jq -r '.latest_time' <<< "$summary")"
}

show_status() {
  local history started_us finished_us result duration i first_index last_index last_success_us now_seconds age_seconds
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

  last_success_us=""
  for ((i = ${#runs[@]} - 1; i >= 0; i--)); do
    IFS=$'\t' read -r started_us finished_us result <<< "${runs[$i]}"
    if [[ "$result" == SUCCESS ]]; then
      last_success_us=$finished_us
      break
    fi
  done
  if [[ -n "$last_success_us" ]]; then
    now_seconds="$(date +%s)"
    age_seconds=$((now_seconds - last_success_us / 1000000))
    if (( age_seconds > 26 * 3600 )); then
      printf 'Freshness: OVERDUE — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    else
      printf 'Freshness: OK — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    fi
  else
    echo "Freshness: No successful backup is recorded."
  fi

  echo
  echo "SCHEDULE"
  show_timer_status rustic-backup.timer "Backup timer"
  show_timer_status rustic-backup-prune.timer "Prune timer"
  show_timer_status rustic-backup-check.timer "Check timer"

  echo
  echo "RECENT OPERATIONS"
  show_unit_result rustic-backup-prune.service "Last prune"
  show_unit_result rustic-backup-check.service "Last integrity check"

  echo
  echo "REPOSITORY"
  show_repository_status
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show backup history, schedule, repository, and integrity status
  restore   Interactively restore a snapshot into a safe, separate directory
  prune     Preview retention, then confirm snapshot removal and pruning
  delete-all  Remove every snapshot and prune the repository (irreversible)
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    journal_cursor=""
    quota_report=""
    backup_result=0
    journal_cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"

    if run_privileged systemctl start rustic-backup.service; then
      :
    else
      backup_result=$?
    fi

    if [[ -n "$journal_cursor" ]]; then
      quota_report="$(
        run_privileged journalctl -u rustic-backup.service --after-cursor="$journal_cursor" -o cat --no-pager 2>/dev/null |
          grep -E '^(Filen capacity|Filen backup repository|NOTICE: Filen|WARNING: (Could not query Filen|Filen returned|Could not measure the Rustic)|CRITICAL: Filen|ERROR: Rustic backup)' || true
      )"
      if [[ -n "$quota_report" ]]; then
        echo
        echo "FILEN STORAGE"
        printf '%s\n' "$quota_report"
      fi
    fi

    if (( backup_result != 0 )); then
      echo
      echo "Backup command failed. Recent service log:"
      run_privileged journalctl -u rustic-backup.service -n 30 -o cat --no-pager || true
      exit "$backup_result"
    fi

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
\033[33m'; RED=

show_timer_status() {
  local unit label state last_trigger next_trigger
  unit=$1
  label=$2
  state="$(run_privileged systemctl show "$unit" -p ActiveState --value 2>/dev/null || printf 'unknown')"
  last_trigger="$(run_privileged systemctl show "$unit" -p LastTriggerUSec --value 2>/dev/null || printf 'never')"
  next_trigger="$(run_privileged systemctl show "$unit" -p NextElapseUSecRealtime --value 2>/dev/null || printf 'not scheduled')"
  printf '%-18s %s; last: %s; next: %s\n' "$label" "$state" "${last_trigger:-never}" "${next_trigger:-not scheduled}"
}

show_unit_result() {
  local unit label event timestamp message
  unit=$1
  label=$2
  event="$(
    run_privileged journalctl -u "$unit" -o json --no-pager 2>/dev/null |
      jq -sr '
        [
          .[]
          | {
              timestamp: (.__REALTIME_TIMESTAMP // "0"),
              message: (.MESSAGE // "")
            }
          | select(
              (.message | startswith("Finished "))
              or (.message | startswith("Failed to start "))
              or (.message | contains(".service: Failed with result"))
            )
        ]
        | last // empty
        | [.timestamp, .message] | @tsv
      ' || true
  )"
  if [[ -z "$event" ]]; then
    printf '%-20s No recorded result\n' "$label"
    return
  fi
  IFS=$'\t' read -r timestamp message <<< "$event"
  if [[ "$message" == Finished* ]]; then
    printf '%-20s SUCCESS at %s\n' "$label" "$(format_timestamp "$timestamp")"
  else
    printf '%-20s FAILED at %s\n' "$label" "$(format_timestamp "$timestamp")"
  fi
}

show_repository_status() {
  local cursor log summary busy=0 unit
  for unit in rustic-backup.service rustic-backup-prune.service rustic-backup-check.service; do
    if run_privileged systemctl is-active --quiet "$unit" 2>/dev/null; then
      busy=1
    fi
  done
  if (( busy )); then
    echo "Repository:       Not queried (another Rustic operation is running)."
    return
  fi

  cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"
  if [[ -z "$cursor" ]]; then
    echo "Repository:       Status unavailable (could not establish journal cursor)."
    return
  fi
  if ! run_privileged systemctl start rustic-backup-status.service; then
    echo "Repository:       Unavailable (snapshot query failed)."
    return
  fi
  log="$(run_privileged journalctl -u rustic-backup-status.service --after-cursor="$cursor" -o cat --no-pager 2>/dev/null || true)"
  summary="$(sed -n 's/^SNAPSHOT_SUMMARY //p' <<< "$log" | tail -n 1)"
  if [[ -z "$summary" ]] || ! jq -e 'has("count") and has("latest_id") and has("latest_time")' <<< "$summary" >/dev/null 2>&1; then
    echo "Repository:       Status unavailable (could not read snapshot summary)."
    return
  fi
  printf 'Repository:       Available\n'
  printf 'Snapshots:        %s\n' "$(jq -r '.count' <<< "$summary")"
  printf 'Latest snapshot:  %s (%s)\n' "$(jq -r '.latest_id' <<< "$summary")" "$(jq -r '.latest_time' <<< "$summary")"
}

show_status() {
  local history started_us finished_us result duration i first_index last_index last_success_us now_seconds age_seconds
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

  last_success_us=""
  for ((i = ${#runs[@]} - 1; i >= 0; i--)); do
    IFS=$'\t' read -r started_us finished_us result <<< "${runs[$i]}"
    if [[ "$result" == SUCCESS ]]; then
      last_success_us=$finished_us
      break
    fi
  done
  if [[ -n "$last_success_us" ]]; then
    now_seconds="$(date +%s)"
    age_seconds=$((now_seconds - last_success_us / 1000000))
    if (( age_seconds > 26 * 3600 )); then
      printf 'Freshness: OVERDUE — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    else
      printf 'Freshness: OK — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    fi
  else
    echo "Freshness: No successful backup is recorded."
  fi

  echo
  echo "SCHEDULE"
  show_timer_status rustic-backup.timer "Backup timer"
  show_timer_status rustic-backup-prune.timer "Prune timer"
  show_timer_status rustic-backup-check.timer "Check timer"

  echo
  echo "RECENT OPERATIONS"
  show_unit_result rustic-backup-prune.service "Last prune"
  show_unit_result rustic-backup-check.service "Last integrity check"

  echo
  echo "REPOSITORY"
  show_repository_status
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show backup history, schedule, repository, and integrity status
  restore   Interactively restore a snapshot into a safe, separate directory
  prune     Preview retention, then confirm snapshot removal and pruning
  delete-all  Remove every snapshot and prune the repository (irreversible)
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    journal_cursor=""
    quota_report=""
    backup_result=0
    journal_cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"

    if run_privileged systemctl start rustic-backup.service; then
      :
    else
      backup_result=$?
    fi

    if [[ -n "$journal_cursor" ]]; then
      quota_report="$(
        run_privileged journalctl -u rustic-backup.service --after-cursor="$journal_cursor" -o cat --no-pager 2>/dev/null |
          grep -E '^(Filen capacity|Filen backup repository|NOTICE: Filen|WARNING: (Could not query Filen|Filen returned|Could not measure the Rustic)|CRITICAL: Filen|ERROR: Rustic backup)' || true
      )"
      if [[ -n "$quota_report" ]]; then
        echo
        echo "FILEN STORAGE"
        printf '%s\n' "$quota_report"
      fi
    fi

    if (( backup_result != 0 )); then
      echo
      echo "Backup command failed. Recent service log:"
      run_privileged journalctl -u rustic-backup.service -n 30 -o cat --no-pager || true
      exit "$backup_result"
    fi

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
\033[31m'; CYAN=

show_timer_status() {
  local unit label state last_trigger next_trigger
  unit=$1
  label=$2
  state="$(run_privileged systemctl show "$unit" -p ActiveState --value 2>/dev/null || printf 'unknown')"
  last_trigger="$(run_privileged systemctl show "$unit" -p LastTriggerUSec --value 2>/dev/null || printf 'never')"
  next_trigger="$(run_privileged systemctl show "$unit" -p NextElapseUSecRealtime --value 2>/dev/null || printf 'not scheduled')"
  printf '%-18s %s; last: %s; next: %s\n' "$label" "$state" "${last_trigger:-never}" "${next_trigger:-not scheduled}"
}

show_unit_result() {
  local unit label event timestamp message
  unit=$1
  label=$2
  event="$(
    run_privileged journalctl -u "$unit" -o json --no-pager 2>/dev/null |
      jq -sr '
        [
          .[]
          | {
              timestamp: (.__REALTIME_TIMESTAMP // "0"),
              message: (.MESSAGE // "")
            }
          | select(
              (.message | startswith("Finished "))
              or (.message | startswith("Failed to start "))
              or (.message | contains(".service: Failed with result"))
            )
        ]
        | last // empty
        | [.timestamp, .message] | @tsv
      ' || true
  )"
  if [[ -z "$event" ]]; then
    printf '%-20s No recorded result\n' "$label"
    return
  fi
  IFS=$'\t' read -r timestamp message <<< "$event"
  if [[ "$message" == Finished* ]]; then
    printf '%-20s SUCCESS at %s\n' "$label" "$(format_timestamp "$timestamp")"
  else
    printf '%-20s FAILED at %s\n' "$label" "$(format_timestamp "$timestamp")"
  fi
}

show_repository_status() {
  local cursor log summary busy=0 unit
  for unit in rustic-backup.service rustic-backup-prune.service rustic-backup-check.service; do
    if run_privileged systemctl is-active --quiet "$unit" 2>/dev/null; then
      busy=1
    fi
  done
  if (( busy )); then
    echo "Repository:       Not queried (another Rustic operation is running)."
    return
  fi

  cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"
  if [[ -z "$cursor" ]]; then
    echo "Repository:       Status unavailable (could not establish journal cursor)."
    return
  fi
  if ! run_privileged systemctl start rustic-backup-status.service; then
    echo "Repository:       Unavailable (snapshot query failed)."
    return
  fi
  log="$(run_privileged journalctl -u rustic-backup-status.service --after-cursor="$cursor" -o cat --no-pager 2>/dev/null || true)"
  summary="$(sed -n 's/^SNAPSHOT_SUMMARY //p' <<< "$log" | tail -n 1)"
  if [[ -z "$summary" ]] || ! jq -e 'has("count") and has("latest_id") and has("latest_time")' <<< "$summary" >/dev/null 2>&1; then
    echo "Repository:       Status unavailable (could not read snapshot summary)."
    return
  fi
  printf 'Repository:       Available\n'
  printf 'Snapshots:        %s\n' "$(jq -r '.count' <<< "$summary")"
  printf 'Latest snapshot:  %s (%s)\n' "$(jq -r '.latest_id' <<< "$summary")" "$(jq -r '.latest_time' <<< "$summary")"
}

show_status() {
  local history started_us finished_us result duration i first_index last_index last_success_us now_seconds age_seconds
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

  last_success_us=""
  for ((i = ${#runs[@]} - 1; i >= 0; i--)); do
    IFS=$'\t' read -r started_us finished_us result <<< "${runs[$i]}"
    if [[ "$result" == SUCCESS ]]; then
      last_success_us=$finished_us
      break
    fi
  done
  if [[ -n "$last_success_us" ]]; then
    now_seconds="$(date +%s)"
    age_seconds=$((now_seconds - last_success_us / 1000000))
    if (( age_seconds > 26 * 3600 )); then
      printf 'Freshness: OVERDUE — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    else
      printf 'Freshness: OK — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    fi
  else
    echo "Freshness: No successful backup is recorded."
  fi

  echo
  echo "SCHEDULE"
  show_timer_status rustic-backup.timer "Backup timer"
  show_timer_status rustic-backup-prune.timer "Prune timer"
  show_timer_status rustic-backup-check.timer "Check timer"

  echo
  echo "RECENT OPERATIONS"
  show_unit_result rustic-backup-prune.service "Last prune"
  show_unit_result rustic-backup-check.service "Last integrity check"

  echo
  echo "REPOSITORY"
  show_repository_status
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show backup history, schedule, repository, and integrity status
  restore   Interactively restore a snapshot into a safe, separate directory
  prune     Preview retention, then confirm snapshot removal and pruning
  delete-all  Remove every snapshot and prune the repository (irreversible)
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    journal_cursor=""
    quota_report=""
    backup_result=0
    journal_cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"

    if run_privileged systemctl start rustic-backup.service; then
      :
    else
      backup_result=$?
    fi

    if [[ -n "$journal_cursor" ]]; then
      quota_report="$(
        run_privileged journalctl -u rustic-backup.service --after-cursor="$journal_cursor" -o cat --no-pager 2>/dev/null |
          grep -E '^(Filen capacity|Filen backup repository|NOTICE: Filen|WARNING: (Could not query Filen|Filen returned|Could not measure the Rustic)|CRITICAL: Filen|ERROR: Rustic backup)' || true
      )"
      if [[ -n "$quota_report" ]]; then
        echo
        echo "FILEN STORAGE"
        printf '%s\n' "$quota_report"
      fi
    fi

    if (( backup_result != 0 )); then
      echo
      echo "Backup command failed. Recent service log:"
      run_privileged journalctl -u rustic-backup.service -n 30 -o cat --no-pager || true
      exit "$backup_result"
    fi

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
\033[36m'
else
  BOLD=""; DIM=""; RESET=""; GREEN=""; YELLOW=""; RED=""; CYAN=""
fi

section() {
  printf '\n%s%s%s\n' "$BOLD" "$1" "$RESET"
}

print_status() {
  local state="$1" label="$2" detail="${3:-}" color mark
  case "$state" in
    success|ok|healthy|active) color="$GREEN"; mark="✓" ;;
    warning|notice|overdue|inactive|unknown) color="$YELLOW"; mark="!" ;;
    failure|failed|critical) color="$RED"; mark="✗" ;;
    *) color="$CYAN"; mark="•" ;;
  esac
  printf '  %s%-2s%s %-18s %s\n' "$color" "$mark" "$RESET" "$label" "$detail"
}


show_timer_status() {
  local unit label state last_trigger next_trigger
  unit=$1
  label=$2
  state="$(run_privileged systemctl show "$unit" -p ActiveState --value 2>/dev/null || printf 'unknown')"
  last_trigger="$(run_privileged systemctl show "$unit" -p LastTriggerUSec --value 2>/dev/null || printf 'never')"
  next_trigger="$(run_privileged systemctl show "$unit" -p NextElapseUSecRealtime --value 2>/dev/null || printf 'not scheduled')"
  printf '%-18s %s; last: %s; next: %s\n' "$label" "$state" "${last_trigger:-never}" "${next_trigger:-not scheduled}"
}

show_unit_result() {
  local unit label event timestamp message
  unit=$1
  label=$2
  event="$(
    run_privileged journalctl -u "$unit" -o json --no-pager 2>/dev/null |
      jq -sr '
        [
          .[]
          | {
              timestamp: (.__REALTIME_TIMESTAMP // "0"),
              message: (.MESSAGE // "")
            }
          | select(
              (.message | startswith("Finished "))
              or (.message | startswith("Failed to start "))
              or (.message | contains(".service: Failed with result"))
            )
        ]
        | last // empty
        | [.timestamp, .message] | @tsv
      ' || true
  )"
  if [[ -z "$event" ]]; then
    printf '%-20s No recorded result\n' "$label"
    return
  fi
  IFS=$'\t' read -r timestamp message <<< "$event"
  if [[ "$message" == Finished* ]]; then
    printf '%-20s SUCCESS at %s\n' "$label" "$(format_timestamp "$timestamp")"
  else
    printf '%-20s FAILED at %s\n' "$label" "$(format_timestamp "$timestamp")"
  fi
}

show_repository_status() {
  local cursor log summary busy=0 unit
  for unit in rustic-backup.service rustic-backup-prune.service rustic-backup-check.service; do
    if run_privileged systemctl is-active --quiet "$unit" 2>/dev/null; then
      busy=1
    fi
  done
  if (( busy )); then
    echo "Repository:       Not queried (another Rustic operation is running)."
    return
  fi

  cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"
  if [[ -z "$cursor" ]]; then
    echo "Repository:       Status unavailable (could not establish journal cursor)."
    return
  fi
  if ! run_privileged systemctl start rustic-backup-status.service; then
    echo "Repository:       Unavailable (snapshot query failed)."
    return
  fi
  log="$(run_privileged journalctl -u rustic-backup-status.service --after-cursor="$cursor" -o cat --no-pager 2>/dev/null || true)"
  summary="$(sed -n 's/^SNAPSHOT_SUMMARY //p' <<< "$log" | tail -n 1)"
  if [[ -z "$summary" ]] || ! jq -e 'has("count") and has("latest_id") and has("latest_time")' <<< "$summary" >/dev/null 2>&1; then
    echo "Repository:       Status unavailable (could not read snapshot summary)."
    return
  fi
  printf 'Repository:       Available\n'
  printf 'Snapshots:        %s\n' "$(jq -r '.count' <<< "$summary")"
  printf 'Latest snapshot:  %s (%s)\n' "$(jq -r '.latest_id' <<< "$summary")" "$(jq -r '.latest_time' <<< "$summary")"
}

show_status() {
  local history started_us finished_us result duration i first_index last_index last_success_us now_seconds age_seconds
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

  last_success_us=""
  for ((i = ${#runs[@]} - 1; i >= 0; i--)); do
    IFS=$'\t' read -r started_us finished_us result <<< "${runs[$i]}"
    if [[ "$result" == SUCCESS ]]; then
      last_success_us=$finished_us
      break
    fi
  done
  if [[ -n "$last_success_us" ]]; then
    now_seconds="$(date +%s)"
    age_seconds=$((now_seconds - last_success_us / 1000000))
    if (( age_seconds > 26 * 3600 )); then
      printf 'Freshness: OVERDUE — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    else
      printf 'Freshness: OK — last successful backup was %s ago.\n' "$(format_duration "$age_seconds")"
    fi
  else
    echo "Freshness: No successful backup is recorded."
  fi

  echo
  echo "SCHEDULE"
  show_timer_status rustic-backup.timer "Backup timer"
  show_timer_status rustic-backup-prune.timer "Prune timer"
  show_timer_status rustic-backup-check.timer "Check timer"

  echo
  echo "RECENT OPERATIONS"
  show_unit_result rustic-backup-prune.service "Last prune"
  show_unit_result rustic-backup-check.service "Last integrity check"

  echo
  echo "REPOSITORY"
  show_repository_status
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show backup history, schedule, repository, and integrity status
  restore   Interactively restore a snapshot into a safe, separate directory
  prune     Preview retention, then confirm snapshot removal and pruning
  delete-all  Remove every snapshot and prune the repository (irreversible)
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    journal_cursor=""
    quota_report=""
    backup_result=0
    journal_cursor="$(run_privileged journalctl -n 0 --show-cursor --no-pager 2>/dev/null | sed -n 's/^-- cursor: //p')"

    if run_privileged systemctl start rustic-backup.service; then
      :
    else
      backup_result=$?
    fi

    if [[ -n "$journal_cursor" ]]; then
      quota_report="$(
        run_privileged journalctl -u rustic-backup.service --after-cursor="$journal_cursor" -o cat --no-pager 2>/dev/null |
          grep -E '^(Filen capacity|Filen backup repository|NOTICE: Filen|WARNING: (Could not query Filen|Filen returned|Could not measure the Rustic)|CRITICAL: Filen|ERROR: Rustic backup)' || true
      )"
      if [[ -n "$quota_report" ]]; then
        echo
        echo "FILEN STORAGE"
        printf '%s\n' "$quota_report"
      fi
    fi

    if (( backup_result != 0 )); then
      echo
      echo "Backup command failed. Recent service log:"
      run_privileged journalctl -u rustic-backup.service -n 30 -o cat --no-pager || true
      exit "$backup_result"
    fi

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
