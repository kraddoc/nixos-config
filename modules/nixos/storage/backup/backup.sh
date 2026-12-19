#!/usr/bin/env bash
set -euo pipefail

run_privileged() {
  if [[ "$EUID" -eq 0 ]]; then
    "$@"
  else
    sudo "$@"
  fi
}

service_value() {
  run_privileged systemctl show rustic-backup.service --property="$1" --value --no-pager
}

show_status() {
  local result started finished exit_status

  echo "BACKUP STATUS"
  echo "============="

  result="$(service_value Result)"
  started="$(service_value ExecMainStartTimestamp)"
  finished="$(service_value ExecMainExitTimestamp)"
  exit_status="$(service_value ExecMainStatus)"

  if [[ -z "$started" ]]; then
    echo "Last backup: No backup run has been recorded yet."
  else
    echo "Last backup: $started"
    if [[ "$result" == "success" && "$exit_status" == "0" ]]; then
      echo "Result:      SUCCESS — backup finished without errors."
    else
      echo "Result:      FAILED — the backup did not finish successfully."
      [[ -n "$finished" ]] && echo "Finished:    $finished"
      echo
      echo "Recent error details:"
      run_privileged journalctl -u rustic-backup.service -n 15 -o cat --no-pager || true
    fi
  fi

  echo
  if run_privileged systemctl is-active --quiet rustic-backup.timer 2>/dev/null; then
    echo "Automatic backups: ENABLED (daily, around 03:30)"
  else
    echo "Automatic backups: DISABLED"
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
    echo "Backup finished."
    echo
    show_status
    ;;
  status)
    show_status
    ;;
  restore)
    run_privileged rustic-backup-restore
    ;;
  prune)
    run_privileged rustic-backup-prune
    ;;
  delete-all)
    run_privileged rustic-backup-delete-all
    ;;
  help|-h|--help)
    show_help
    ;;
  *)
    echo "Unknown command: $command" >&2
    show_help >&2
    exit 2
    ;;
esac
