#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'HELP'
Usage: system status

Show a read-only overview of failed units, storage, containers, backups,
and journal usage. Detailed lifecycle operations remain in the services
and backup commands.
HELP
}

section() {
  printf '\n%s\n' "$1"
  printf '%s\n' "$(printf '%*s' "${#1}" '' | tr ' ' '-')"
}

show_failed_units() {
  local failed
  failed="$(systemctl --failed --no-legend --no-pager --plain 2>/dev/null || true)"
  if [[ -z "$failed" ]]; then
    echo "None"
  else
    printf '%s\n' "$failed"
  fi
}

show_storage() {
  local path details
  for path in / /workspace; do
    if mountpoint -q -- "$path"; then
      details="$(findmnt --noheadings --output SOURCE,FSTYPE --target "$path" 2>/dev/null || true)"
      printf '%-12s %s\n' "$path" "${details:-mounted; source unavailable}"
      df -hP -- "$path" | tail -n 1
    else
      printf '%-12s NOT MOUNTED\n' "$path"
    fi
  done
}

command_name="${1:-status}"
case "$command_name" in
  status)
    [[ "$#" -le 1 ]] || { usage >&2; exit 2; }
    if [[ "$EUID" -ne 0 ]]; then
      # Use NixOS's setuid wrapper, not the unprivileged sudo binary in the Nix store.
      sudo_wrapper=/run/wrappers/bin/sudo
      if [[ ! -x "$sudo_wrapper" ]]; then
        echo "system: NixOS sudo wrapper is unavailable; run this command as root or enable sudo." >&2
        exit 1
      fi
      "$sudo_wrapper" -v
      exec "$sudo_wrapper" -- "$0" status
    fi

    export PATH="/run/current-system/sw/bin:$PATH"

    echo "SYSTEM STATUS"
    echo "============="

    section "FAILED SYSTEMD UNITS"
    show_failed_units

    section "STORAGE"
    show_storage

    section "CONTAINERS"
    services status

    section "BACKUPS"
    backup status

    section "JOURNAL"
    journalctl --disk-usage --no-pager
    ;;
  help|-h|--help)
    usage
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
