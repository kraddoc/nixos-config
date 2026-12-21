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
  system update --lock-only
  system build
  system switch
  system generations
  system rollback [GENERATION]
  system clean [--apply]

Updating inputs changes flake.lock only. The default update workflow validates
and pushes a feature branch; building and activation remain separate.

Commands:
  status                 Show failed units, storage, containers, backups, and journal usage
  update                 Prepare and push a validated flake-input update branch
  update --lock-only     Update flake inputs on an existing non-main Git branch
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

update_workflow() {
  require_flake
  command -v git >/dev/null 2>&1 || fail "git is unavailable."
  command -v nix >/dev/null 2>&1 || fail "nix is unavailable."
  command -v nh >/dev/null 2>&1 || fail "nh is unavailable."

  local branch status counts ahead behind remote_branch compare_branch build_dir answer
  branch="$(git -C "$SYSTEM_FLAKE_DIR" branch --show-current)" ||
    fail "cannot determine the current Git branch."
  [[ "$branch" == main ]] ||
    fail "system update starts from main; switch to main before running it. Use 'system update --lock-only' for the previous manual workflow."

  status="$(git -C "$SYSTEM_FLAKE_DIR" status --porcelain --untracked-files=all)"
  [[ -z "$status" ]] ||
    fail "working tree is not clean. Commit or move all changes, including untracked files, before updating."

  git -C "$SYSTEM_FLAKE_DIR" remote get-url origin >/dev/null 2>&1 ||
    fail "Git remote 'origin' is not configured."
  git -C "$SYSTEM_FLAKE_DIR" fetch origin +refs/heads/main:refs/remotes/origin/main ||
    fail "could not fetch origin/main; no branch or lockfile changes were made."
  git -C "$SYSTEM_FLAKE_DIR" show-ref --verify --quiet refs/remotes/origin/main ||
    fail "origin/main was not found after fetching."

  counts="$(git -C "$SYSTEM_FLAKE_DIR" rev-list --left-right --count main...origin/main)"
  read -r ahead behind <<<"$counts"
  [[ "$ahead" == 0 ]] ||
    fail "local main contains commits not present on origin/main. Reconcile main manually before updating."
  if [[ "$behind" != 0 ]]; then
    echo "Fast-forwarding local main to origin/main..."
    git -C "$SYSTEM_FLAKE_DIR" merge --ff-only origin/main ||
      fail "could not fast-forward main safely."
  fi

  git -C "$SYSTEM_FLAKE_DIR" var GIT_AUTHOR_IDENT >/dev/null 2>&1 ||
    fail "Git author identity is not configured."
  git -C "$SYSTEM_FLAKE_DIR" var GIT_COMMITTER_IDENT >/dev/null 2>&1 ||
    fail "Git committer identity is not configured."

  branch="update/flake-inputs-$(date -u +%Y%m%d-%H%M%S)"
  git check-ref-format --branch "$branch" >/dev/null ||
    fail "generated branch name is invalid."
  if git -C "$SYSTEM_FLAKE_DIR" show-ref --verify --quiet "refs/heads/$branch"; then
    fail "local branch $branch already exists; refusing to overwrite it."
  fi
  remote_branch="$(git -C "$SYSTEM_FLAKE_DIR" ls-remote --heads origin "refs/heads/$branch")" ||
    fail "could not check whether remote branch $branch already exists."
  [[ -z "$remote_branch" ]] ||
    fail "remote branch $branch already exists; refusing to overwrite it."

  echo "Creating $branch from the updated origin/main..."
  git -C "$SYSTEM_FLAKE_DIR" switch --create "$branch" origin/main ||
    fail "could not create the update branch."

  echo "Updating flake inputs..."
  if ! (cd "$SYSTEM_FLAKE_DIR" && nix flake update); then
    echo "Input update failed. The branch is preserved for inspection: $branch" >&2
    return 1
  fi

  status="$(git -C "$SYSTEM_FLAKE_DIR" status --porcelain --untracked-files=all)"
  if [[ -z "$status" ]]; then
    echo "Flake inputs are already current; no commit or pull request is needed."
    git -C "$SYSTEM_FLAKE_DIR" switch main
    git -C "$SYSTEM_FLAKE_DIR" branch -D "$branch"
    return 0
  fi
  if [[ "$(git -C "$SYSTEM_FLAKE_DIR" diff --name-only)" != "flake.lock" ]] ||
    ! git -C "$SYSTEM_FLAKE_DIR" diff --cached --quiet ||
    [[ -n "$(git -C "$SYSTEM_FLAKE_DIR" ls-files --others --exclude-standard)" ]]; then
    echo "Unexpected changes were produced. Nothing was committed or pushed." >&2
    echo "The branch is preserved for inspection: $branch" >&2
    git -C "$SYSTEM_FLAKE_DIR" status --short >&2
    return 1
  fi

  echo "Running the same generated-container checks used by CI..."
  if ! (cd "$SYSTEM_FLAKE_DIR" && bash scripts/check-generated-container-units.sh); then
    echo "Generated-container checks failed. The branch and lockfile are preserved: $branch" >&2
    return 1
  fi

  echo "Running all flake checks (formatting, lint, evaluation, and host build)..."
  if ! (cd "$SYSTEM_FLAKE_DIR" && nix flake check --print-build-logs); then
    echo "Flake checks failed. The branch and lockfile are preserved: $branch" >&2
    return 1
  fi

  [[ -e /run/current-system ]] || {
    echo "/run/current-system is unavailable; cannot compare against the installed system." >&2
    echo "The branch and lockfile are preserved: $branch" >&2
    return 1
  }

  section "PACKAGE CHANGES: INSTALLED SYSTEM -> PROPOSED SYSTEM"
  echo "Building the proposed Irkalla system and comparing packages with the installed generation..."
  build_dir="$(mktemp -d "${TMPDIR:-/tmp}/system-update-build.XXXXXX")" || {
    echo "Could not create a temporary build directory. The branch and lockfile are preserved: $branch" >&2
    return 1
  }
  if ! (
    trap 'rm -rf -- "$build_dir"' EXIT
    cd "$build_dir"
    nh os build "$SYSTEM_FLAKE_DIR" -H irkalla --diff always
  ); then
    echo "System build or package comparison failed. The branch and lockfile are preserved: $branch" >&2
    return 1
  fi

  git -C "$SYSTEM_FLAKE_DIR" diff --check ||
    fail "whitespace validation failed; the branch is preserved: $branch"

  echo
  echo "Validated flake.lock update:"
  git -C "$SYSTEM_FLAKE_DIR" --no-pager diff --stat -- flake.lock
  git -C "$SYSTEM_FLAKE_DIR" --no-pager diff -- flake.lock

  [[ -t 0 ]] || {
    echo "An interactive terminal is required to approve committing and pushing this update." >&2
    echo "The branch and lockfile are preserved for inspection: $branch" >&2
    return 1
  }
  printf '\nCommit and push this update branch? [y/N] '
  IFS= read -r answer
  case "$answer" in
    y|Y|yes|YES|Yes) ;;
    *)
      echo "Cancelled. No commit or push was made; the branch is preserved: $branch"
      return 0
      ;;
  esac

  git -C "$SYSTEM_FLAKE_DIR" add -- flake.lock
  git -C "$SYSTEM_FLAKE_DIR" commit -m "chore: update flake inputs" ||
    fail "commit failed; the branch and staged changes are preserved: $branch"

  echo "Pushing $branch to origin..."
  if ! git -C "$SYSTEM_FLAKE_DIR" push --set-upstream origin "$branch"; then
    echo "Push failed. The validated commit remains local on branch $branch." >&2
    return 1
  fi

  compare_branch="${branch//\//%2F}"
  echo
  echo "Update branch pushed successfully."
  echo "Open a pull request for review:"
  printf 'https://github.com/kraddoc/nixos-config/compare/main...%s?expand=1\n' "$compare_branch"
  echo "No pull request was created or merged, and the running system was not changed."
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
  command -v nh >/dev/null 2>&1 || fail "nh is unavailable."
  [[ -e /run/current-system ]] || fail "/run/current-system is unavailable; cannot compare against the installed system."

  local build_dir
  echo "Building and previewing package changes for $SYSTEM_FLAKE_DIR#irkalla..."
  build_dir="$(mktemp -d "${TMPDIR:-/tmp}/system-switch-build.XXXXXX")" ||
    fail "could not create a temporary build directory."
  if ! (
    trap 'rm -rf -- "$build_dir"' EXIT
    cd "$build_dir"
    nh os switch "$SYSTEM_FLAKE_DIR" -H irkalla --diff always
  ); then
    echo "System build, package comparison, or activation failed." >&2
    return 1
  fi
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
  update)
    shift
    case "${1:-}" in
      "") [[ "$#" -eq 0 ]] || { usage >&2; exit 2; }; update_workflow ;;
      --lock-only) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; update_inputs ;;
      *) usage >&2; exit 2 ;;
    esac
    ;;
  build) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; build_system ;;
  switch) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; switch_system ;;
  generations|list-generations) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; run_root generations; show_generations ;;
  rollback) [[ "$#" -le 2 ]] || { usage >&2; exit 2; }; shift; rollback_system "${1:-}" ;;
  clean) shift; clean_system "$@" ;;
  help|-h|--help) [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }; usage ;;
  *) printf 'system: unknown command: %s\n' "$command_name" >&2; usage >&2; exit 2 ;;
esac
