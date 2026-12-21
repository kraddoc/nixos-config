#!/usr/bin/env bash
set -euo pipefail

SYSTEM_FLAKE_DIR="${SYSTEM_FLAKE_DIR:-/home/nergal/projects/nixos-config}"
SYSTEM_PROFILE=/nix/var/nix/profiles/system
SUDO_WRAPPER=/run/wrappers/bin/sudo
NIXOS_REBUILD=/run/current-system/sw/bin/nixos-rebuild
export PATH="/run/current-system/sw/bin:$PATH"

usage() {
  cat <<'HELP'
Usage:
  system status
  system update
  system build
  system switch
  system generations
  system rollback [GENERATION]
  system clean [--apply]

Updating inputs changes flake.lock only. Building and activation are separate;
no command updates inputs implicitly.

Commands:
  status                 Show failed units, storage, containers, backups, and journal usage
  update                 Update flake inputs on a non-main Git branch
  build                  Build the checked-out irkalla configuration without activation
  switch                 Build and activate the checked-out irkalla configuration
  generations            List installed NixOS system generations
  rollback [GENERATION]  Activate the previous or a selected system generation
  clean                  Preview cleanup using the configured retention policy
  clean --apply          Confirm and execute cleanup

Cleanup targets all profiles, retaining five generations per profile and all generations newer than four days.
HELP
}

fail() { printf 'system: %s\n' "$*" >&2; exit 1; }
section() {
  printf '\n%s\n' "$1"
  printf '%s\n' "$(printf '%*s' "${#1}" '' | tr ' ' '-')"
}
require_flake() {
  [[ -d "$SYSTEM_FLAKE_DIR" && -f "$SYSTEM_FLAKE_DIR/flake.nix" ]] ||
    fail "configuration flake not found at $SYSTEM_FLAKE_DIR (set SYSTEM_FLAKE_DIR to override)."
}
run_root() {
  if [[ "$EUID" -ne 0 ]]; then
    [[ -x "$SUDO_WRAPPER" ]] || fail "NixOS sudo wrapper is unavailable; run as root or enable sudo."
    "$SUDO_WRAPPER" -v
    exec "$SUDO_WRAPPER" --preserve-env=SYSTEM_FLAKE_DIR -- "$0" "$@"
  fi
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
show_generations() {
  [[ -e "$SYSTEM_PROFILE" ]] || fail "system profile not found: $SYSTEM_PROFILE"
  echo "Installed system profile generations:"
  nix-env --profile "$SYSTEM_PROFILE" --list-generations
  echo
  echo "Profile generations do not prove that systemd-boot entries or ESP files remain bootable."
}
confirm_exact() {
  local expected=$1 answer
  [[ -t 0 ]] || fail "this operation requires an interactive terminal."
  printf 'Type exactly "%s" to continue: ' "$expected"
  IFS= read -r answer
  [[ "$answer" == "$expected" ]] || { echo "Cancelled. No changes were made."; exit 0; }
}
update_inputs() {
  require_flake
  command -v git >/dev/null 2>&1 || fail "git is unavailable."
  local branch
  branch="$(git -C "$SYSTEM_FLAKE_DIR" branch --show-current)" || fail "cannot determine the current Git branch."
  [[ -n "$branch" ]] || fail "detached HEAD; create a feature branch before updating inputs."
  [[ "$branch" != main ]] || fail "refusing to update flake.lock on main; create a feature branch first."
  git -C "$SYSTEM_FLAKE_DIR" diff --quiet -- flake.lock || fail "flake.lock has unstaged changes; review or commit them first."
  git -C "$SYSTEM_FLAKE_DIR" diff --cached --quiet -- flake.lock || fail "flake.lock has staged changes; commit them first."
  printf 'Flake directory: %s\nBranch: %s\n' "$SYSTEM_FLAKE_DIR" "$branch"
  echo "Updating inputs. This modifies flake.lock only; it does not build or activate the system."
  (cd "$SYSTEM_FLAKE_DIR" && nix flake update)
  echo "Input update completed. Review the resulting lockfile diff:"
  git -C "$SYSTEM_FLAKE_DIR" --no-pager diff -- flake.lock
}
build_system() {
  require_flake
  [[ -x "$NIXOS_REBUILD" ]] || fail "nixos-rebuild is unavailable at $NIXOS_REBUILD."
  echo "Building $SYSTEM_FLAKE_DIR#irkalla without activation..."
  "$NIXOS_REBUILD" build --flake "$SYSTEM_FLAKE_DIR#irkalla"
  echo "Build completed. The running system was not changed."
}
switch_system() {
  require_flake
  run_root switch
  [[ -x "$NIXOS_REBUILD" ]] || fail "nixos-rebuild is unavailable at $NIXOS_REBUILD."
  echo "Activating checked-out configuration $SYSTEM_FLAKE_DIR#irkalla. Flake inputs will not be updated."
  "$NIXOS_REBUILD" switch --flake "$SYSTEM_FLAKE_DIR#irkalla"
  echo "System activation completed. Verify the active generation and service health."
}
rollback_system() {
  local generation="${1:-}" rows current confirmation
  run_root rollback "$generation"
  [[ -e "$SYSTEM_PROFILE" ]] || fail "system profile not found: $SYSTEM_PROFILE"

  rows="$(nix-env --profile "$SYSTEM_PROFILE" --list-generations)"
  current="$(awk '$4 == "(current)" { print $1 }' <<<"$rows")"
  [[ -n "$current" ]] || fail "cannot determine the current system generation."

  if [[ -z "$generation" ]]; then
    generation="$(awk -v current="$current" '
      $1 ~ /^[0-9]+$/ {
        if ($1 == current) { print previous; exit }
        previous = $1
      }
    ' <<<"$rows")"
    [[ -n "$generation" ]] || fail "no previous installed system generation is available."
    confirmation="ROLLBACK PREVIOUS"
    echo "Previous installed generation $generation will be activated and made the boot default."
  else
    [[ "$generation" =~ ^[0-9]+$ ]] || fail "generation must be a positive integer."
    confirmation="ROLLBACK GENERATION $generation"
    echo "System generation $generation will be activated and made the boot default."
  fi

  grep -Eq "^[[:space:]]*${generation}[[:space:]]" <<<"$rows" || fail "system generation $generation is not installed."
  [[ -x "$SYSTEM_PROFILE-${generation}-link/bin/switch-to-configuration" ]] ||
    fail "generation $generation does not have a usable system closure."
  [[ "$generation" != "$current" ]] || fail "generation $generation is already current."

  show_generations
  confirm_exact "$confirmation"
  nix-env --profile "$SYSTEM_PROFILE" --switch-generation "$generation"
  "$SYSTEM_PROFILE/bin/switch-to-configuration" switch

  echo "Rollback command completed. Verify the active generation and system health."
}
clean_system() {
  local apply=false
  if [[ "${1:-}" == --apply ]]; then
    [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }
    apply=true
  elif [[ "$#" -ne 0 ]]; then
    usage >&2
    exit 2
  fi
  if [[ "$apply" == true ]]; then run_root clean --apply; else run_root clean; fi
  if [[ "$apply" == false ]]; then
    echo "Cleanup preview: all profiles; retain five generations per profile and all generations newer than four days."
    nh clean all --keep-since 4d --keep 5 --dry
    echo "No changes made. Run 'system clean --apply' after reviewing the preview."
    return
  fi
  echo "Cleanup removes generations outside the retention policy and collects unreachable store paths."
  echo "Stale GC roots may include old result links and direnv environments."
  confirm_exact "CLEAN NIX STORE"
  nh clean all --keep-since 4d --keep 5
  echo "Cleanup completed."
}

command_name="${1:-status}"
case "$command_name" in
  status)
    [[ "$#" -le 1 ]] || { usage >&2; exit 2; }
    run_root status
    echo "SYSTEM STATUS"
    echo "============="
    section "FAILED SYSTEMD UNITS"; show_failed_units
    section "STORAGE"; show_storage
    section "CONTAINERS"; services status
    section "BACKUPS"; backup status
    section "JOURNAL"; journalctl --disk-usage --no-pager
    ;;
  update) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; update_inputs ;;
  build) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; build_system ;;
  switch) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; switch_system ;;
  generations|list-generations) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; run_root generations; show_generations ;;
  rollback) [[ "$#" -le 2 ]] || { usage >&2; exit 2; }; shift; rollback_system "${1:-}" ;;
  clean) shift; clean_system "$@" ;;
  help|-h|--help) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; usage ;;
  *) printf 'system: unknown command: %s\n' "$command_name" >&2; usage >&2; exit 2 ;;
esac
