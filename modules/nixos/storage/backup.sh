#!/usr/bin/env bash
set -euo pipefail

run_privileged() {
  if [[ "$EUID" -eq 0 ]]; then
    "$@"
  else
    sudo "$@"
  fi
}

show_status() {
  echo "Backup status"
  echo "-------------"
  run_privileged systemctl show rustic-backup.service \
    --property=Result \
    --property=ExecMainStartTimestamp \
    --property=ExecMainExitTimestamp \
    --property=ExecMainStatus \
    --no-pager
  if run_privileged systemctl is-active --quiet rustic-backup.timer; then
    echo "Schedule: active"
  else
    echo "Schedule: not active"
  fi
  echo
  echo "Recent backup log:"
  run_privileged journalctl -u rustic-backup.service -n 8 --no-pager
}

show_help() {
  cat <<'HELP'
Usage: backup <command>

Commands:
  now       Run a backup now and show its result
  status    Show the last backup result and recent log
  restore   Interactively restore a snapshot into a safe, separate directory
  help      Show this help
HELP
}

command="${1:-help}"
case "$command" in
  now)
    run_privileged systemctl start rustic-backup.service
    echo "Backup completed."
    show_status
    ;;
  status)
    show_status
    ;;
  restore)
    exec run_privileged rustic-backup-restore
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
