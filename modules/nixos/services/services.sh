set -euo pipefail

DEFAULT_MANIFEST=/etc/nixos-services/manifest.json
MANIFEST="$DEFAULT_MANIFEST"
STATE_DIR=/var/lib/services-cli/rollback
LOCK_FILE=/run/lock/services-cli.lock

usage() {
  cat <<'HELP'
Usage:
  services status
  services check
  services update <application>
  services update --all
  services update --database <database>
  services rollback <application>

Applications are updated independently from databases. Every update and
rollback creates a Rustic backup before changing a running container.
Batch application updates continue after individual failures and report
partial success; they are not atomic. Database updates require an explicit
confirmation and do not have an automatic image rollback because
database-format and migration compatibility cannot be inferred safely.

Commands:
  status                 Show systemd, container, health, and image status
  check                  Run configured container health checks
  update <application>   Pull and restart one application
  update --all           Pull and restart all application containers
  update --database NAME Explicitly update one database container
  rollback NAME          Restore the previous application image
HELP
}

fail() {
  printf 'services: %s\n' "$*" >&2
  exit 1
}

command_name="${1:-help}"
if [[ "$command_name" == "help" || "$command_name" == "--help" || "$command_name" == "-h" ]]; then
  usage
  exit 0
fi

if [[ -n "${NIXOS_SERVICES_MANIFEST:-}" ]]; then
  case "$command_name" in
    status|check) ;;
    *) fail "NIXOS_SERVICES_MANIFEST is only supported with status and check." ;;
  esac
  MANIFEST=$(readlink -f -- "$NIXOS_SERVICES_MANIFEST") ||
    fail "cannot resolve manifest path: $NIXOS_SERVICES_MANIFEST"
  [[ "$MANIFEST" == /nix/store/* && -r "$MANIFEST" ]] ||
    fail "manifest override must resolve to a readable file in /nix/store."
fi

if [[ "$EUID" -ne 0 ]]; then
  command -v sudo >/dev/null 2>&1 || fail "sudo is required."
  if [[ -n "${NIXOS_SERVICES_MANIFEST:-}" ]]; then
    exec sudo --preserve-env=NIXOS_SERVICES_MANIFEST -- "$0" "$@"
  fi
  exec sudo -- "$0" "$@"
fi

[[ -r "$MANIFEST" ]] || fail "service manifest not found: $MANIFEST"

service_record() {
  local name=$1
  jq -ce --arg name "$name" '.[$name] // error("unknown service: " + $name)' "$MANIFEST"
}

service_field() {
  local name=$1 field=$2
  service_record "$name" | jq -r --arg field "$field" '.[$field] // empty'
}

service_names() {
  jq -r 'keys[]' "$MANIFEST"
}

is_application() {
  [[ "$(service_field "$1" role)" == application ]]
}

is_database() {
  [[ "$(service_field "$1" role)" == database ]]
}

container_image_id() {
  podman image inspect --format '{{.Id}}' "$1" 2>/dev/null
}

container_inspect() {
  podman inspect "$1" 2>/dev/null
}

show_status() {
  printf '%-18s %-12s %-12s %-12s %s\n' SERVICE SYSTEMD CONTAINER HEALTH IMAGE_ID
  while IFS= read -r name; do
    unit=$(service_field "$name" unit)
    active=$(systemctl show "$unit" -p ActiveState --value 2>/dev/null || printf 'unknown')
    if inspect=$(container_inspect "$name"); then
      state=$(jq -r '.[0].State.Status // "unknown"' <<<"$inspect")
      health=$(jq -r 'if .[0].State.Health then .[0].State.Health.Status else "no-probe" end' <<<"$inspect")
      image_id=$(jq -r '.[0].Image // "unknown"' <<<"$inspect")
      image_id=${image_id:0:12}
    else
      state=missing
      health=unknown
      image_id=-
    fi
    printf '%-18s %-12s %-12s %-12s %s\n' "$name" "$active" "$state" "$health" "$image_id"
  done < <(service_names)
}

check_one() {
  local name=$1 unit has_health inspect health state
  unit=$(service_field "$name" unit)
  has_health=$(service_field "$name" hasHealthCheck)

  systemctl is-active --quiet "$unit" || {
    printf 'FAIL %-18s systemd unit is not active (%s)\n' "$name" "$(systemctl show "$unit" -p ActiveState --value 2>/dev/null || echo unknown)" >&2
    return 1
  }

  if ! inspect=$(container_inspect "$name"); then
    printf 'FAIL %-18s container is missing\n' "$name" >&2
    return 1
  fi
  state=$(jq -r '.[0].State.Status // "unknown"' <<<"$inspect")
  if [[ "$state" != running ]]; then
    printf 'FAIL %-18s container state is %s\n' "$name" "$state" >&2
    return 1
  fi

  if [[ "$has_health" == true ]]; then
    if ! podman healthcheck run "$name" </dev/null >/dev/null; then
      printf 'FAIL %-18s health check failed\n' "$name" >&2
      return 1
    fi
    inspect=$(container_inspect "$name") || return 1
    health=$(jq -r '.[0].State.Health.Status // "unknown"' <<<"$inspect")
    if [[ "$health" != healthy ]]; then
      printf 'FAIL %-18s health is %s\n' "$name" "$health" >&2
      return 1
    fi
    printf 'PASS %-18s active, running, healthy\n' "$name"
  else
    printf 'PASS %-18s active and running (no native health check)\n' "$name"
  fi
}

check_all() {
  local name failed=0
  while IFS= read -r name; do
    check_one "$name" || failed=1
  done < <(service_names)
  return "$failed"
}

require_interactive() {
  [[ -t 0 ]] || fail "this operation requires an interactive terminal."
}

confirm_exact() {
  local expected=$1 answer
  require_interactive
  printf 'Type exactly "%s" to continue: ' "$expected"
  IFS= read -r answer
  [[ "$answer" == "$expected" ]] || {
    echo "Cancelled. No service changes were made."
    exit 0
  }
}

backup_before_change() {
  local cursor backup_log
  cursor=$(journalctl -n 0 --show-cursor --no-pager | sed -n 's/^-- cursor: //p')
  [[ -n "$cursor" ]] || fail "could not establish a Rustic journal cursor; no container was changed."
  echo "Creating a pre-change Rustic backup..."
  systemctl start rustic-backup.service || fail "the pre-change backup failed; no container was changed."
  backup_log=$(journalctl -u rustic-backup.service --after-cursor="$cursor" -o cat --no-pager)
  grep -Fq "Finished Back up NixOS service data to Filen with Rustic" <<< "$backup_log" ||
    fail "systemd did not record a completed Rustic backup; no container was changed."
  echo "Pre-change backup completed."
}

lock_operations() {
  install -d -m 0700 "$STATE_DIR"
  exec 9>"$LOCK_FILE"
  flock -n 9 || fail "another services operation is already running."
}

state_file() {
  printf '%s/%s.previous' "$STATE_DIR" "$1"
}

write_rollback_state() {
  local name=$1 image_id=$2 image_tag=$3 tmp
  tmp=$(mktemp "$STATE_DIR/.${name}.XXXXXX")
  printf '%s\n%s\n' "$image_id" "$image_tag" > "$tmp"
  chmod 0600 "$tmp"
  mv -f -- "$tmp" "$(state_file "$name")"
}

read_rollback_state() {
  local name=$1 file
  file=$(state_file "$name")
  [[ -s "$file" ]] || fail "no previous image is recorded for '$name'."
  mapfile -t ROLLBACK_STATE < "$file"
  [[ "${#ROLLBACK_STATE[@]}" -ge 2 && -n "${ROLLBACK_STATE[0]}" && -n "${ROLLBACK_STATE[1]}" ]] || fail "rollback state for '$name' is incomplete."
}

new_rollback_tag() {
  printf 'localhost/nixos-services-rollback/%s:%s-%s' "$1" "$(date +%Y%m%d%H%M%S)" "$BASHPID"
}

remove_image_tag() {
  local tag=$1
  podman rmi "$tag" >/dev/null 2>&1 || true
}

ensure_manual_pull_policy() {
  local name=$1 pull
  pull=$(service_field "$name" pull)
  [[ "$pull" == missing ]] || fail "'$name' must use pull=missing so explicit rollback cannot be overridden by an automatic registry pull."
}

ensure_running_before_update() {
  local name=$1 unit
  ensure_manual_pull_policy "$name"
  unit=$(service_field "$name" unit)
  systemctl is-active --quiet "$unit" || fail "'$name' must be active before updating it."
  podman container exists "$name" || fail "container '$name' does not exist."
}

update_application() {
  local name=$1 image unit old_id new_id tag old_tag_file
  image=$(service_field "$name" image)
  unit=$(service_field "$name" unit)
  ensure_running_before_update "$name"

  old_id=$(container_image_id "$image") || fail "cannot identify the current image for '$name'."
  echo "Pulling $image ..."
  podman pull "$image"
  new_id=$(container_image_id "$image") || fail "cannot identify the pulled image for '$name'."

  if [[ "$old_id" == "$new_id" ]]; then
    echo "$name is already up to date."
    return 0
  fi

  tag=$(new_rollback_tag "$name")
  podman tag "$old_id" "$tag"
  old_tag_file=$(state_file "$name")
  local superseded_tag=""
  if [[ -s "$old_tag_file" ]]; then
    superseded_tag=$(sed -n '2p' "$old_tag_file")
  fi
  write_rollback_state "$name" "$old_id" "$tag"
  if [[ -n "$superseded_tag" && "$superseded_tag" != "$tag" ]]; then
    remove_image_tag "$superseded_tag"
  fi

  echo "Updating $name: ${old_id:0:12} -> ${new_id:0:12}"
  if ! systemctl restart "$unit"; then
    echo "Update did not reach systemd readiness. Previous image retained as $tag" >&2
    echo "After checking database migration compatibility, use: sudo services rollback $name" >&2
    return 1
  fi
  if ! check_one "$name"; then
    echo "The new container is not healthy. Previous image retained as $tag" >&2
    echo "After checking database migration compatibility, use: sudo services rollback $name" >&2
    return 1
  fi

  echo "Updated $name successfully. Previous image is available for rollback."
}

update_database() {
  local name=$1 image unit old_id new_id rollback_tag dependents dependent previously_stopped
  local -a active_dependents=()
  image=$(service_field "$name" image)
  unit=$(service_field "$name" unit)
  ensure_running_before_update "$name"

  old_id=$(container_image_id "$image") || fail "cannot identify the current image for '$name'."
  echo "Pulling $image ..."
  podman pull "$image"
  new_id=$(container_image_id "$image") || fail "cannot identify the pulled image for '$name'."
  if [[ "$old_id" == "$new_id" ]]; then
    echo "$name is already up to date."
    return 0
  fi

  rollback_tag=$(new_rollback_tag "$name")
  # Retain the current image before replacing the previous recovery tag.
  # If tagging fails, the existing rollback image remains untouched.
  podman tag "$old_id" "$rollback_tag"
  remove_image_tag "localhost/nixos-services-rollback/${name}:previous"
  podman tag "$old_id" "localhost/nixos-services-rollback/${name}:previous"

  dependents=$(jq -r --arg database "$name" '.[] | select(.role == "application") | select((.dependsOn // []) | index($database)) | .unit' "$MANIFEST")
  while IFS= read -r dependent; do
    [[ -n "$dependent" ]] || continue
    if systemctl is-active --quiet "$dependent"; then
      if ! systemctl stop "$dependent"; then
        podman untag "$new_id" "$image" || true
        podman tag "$old_id" "$image" || true
        remove_image_tag "$rollback_tag"
        for previously_stopped in "${active_dependents[@]}"; do
          systemctl start "$previously_stopped" || true
        done
        systemctl start "$dependent" || true
        fail "could not stop dependent '$dependent'; attempted to restore the previous database image tag. Verify it before restarting the database."
      fi
      active_dependents+=("$dependent")
    fi
  done <<< "$dependents"

  echo "Updating database container $name. Its previous image is retained as $rollback_tag."
  if ! systemctl restart "$unit"; then
    echo "Database update failed. Dependent applications remain stopped." >&2
    echo "Do not restart them until database recovery has been assessed." >&2
    return 1
  fi
  if ! check_one "$name"; then
    echo "Database health check failed. Dependent applications remain stopped." >&2
    echo "Restore the database from the pre-change backup before restarting applications." >&2
    return 1
  fi

  local -a failed_dependents=()
  for dependent in "${active_dependents[@]}"; do
    if ! systemctl start "$dependent"; then
      failed_dependents+=("$dependent")
    fi
  done

  if (("${#failed_dependents[@]}" > 0)); then
    printf 'Database image updated and healthy, but these dependent applications failed to restart: %s\\n' "${failed_dependents[*]}" >&2
    echo "They remain stopped or failed. Inspect their systemd journals and start them manually after resolving the cause." >&2
    return 1
  fi

  echo "Updated $name. All previously active dependent applications restarted after database readiness."
  echo "Database image rollback is intentionally not automated; an image change cannot reverse on-disk format changes."
}

rollback_application() {
  local name=$1 image unit old_id old_tag current_id new_tag superseded_tag
  image=$(service_field "$name" image)
  unit=$(service_field "$name" unit)
  read_rollback_state "$name"
  old_id=${ROLLBACK_STATE[0]}
  old_tag=${ROLLBACK_STATE[1]}
  podman image inspect "$old_id" >/dev/null 2>&1 || fail "the recorded previous image is no longer available."
  current_id=$(container_image_id "$image") || fail "cannot identify the current image for '$name'."
  [[ "$current_id" != "$old_id" ]] || fail "'$name' is already using the recorded previous image."

  new_tag=$(new_rollback_tag "$name")
  podman tag "$current_id" "$new_tag"
  superseded_tag=$old_tag

  # Repoint the configured floating tag before changing rollback state. If
  # the previous image cannot be tagged, restore the current tag and retain
  # the original rollback state.
  podman untag "$current_id" "$image"
  if ! podman tag "$old_id" "$image"; then
    podman tag "$current_id" "$image" || true
    fail "could not restore the previous image tag; the current image remains available as $new_tag."
  fi
  if ! write_rollback_state "$name" "$current_id" "$new_tag"; then
    podman untag "$old_id" "$image" || true
    podman tag "$current_id" "$image" || true
    fail "could not update rollback state; restored the current image tag where possible. Verify '$name' before restarting it."
  fi
  remove_image_tag "$superseded_tag"

  echo "Rolling back $name: ${current_id:0:12} -> ${old_id:0:12}"
  if ! systemctl restart "$unit"; then
    echo "Rollback did not reach systemd readiness. Current image retained as $new_tag" >&2
    return 1
  fi
  if ! check_one "$name"; then
    echo "Rolled-back container is not healthy. Current image retained as $new_tag" >&2
    return 1
  fi
  echo "Rolled back $name successfully. The displaced image is retained for a subsequent rollback."
}

case "$command_name" in
  status)
    show_status
    ;;
  check)
    lock_operations
    check_all
    ;;
  update)
    shift
    [[ "$#" -gt 0 ]] || { usage; exit 2; }
    lock_operations
    if [[ "$1" == --database ]]; then
      [[ "$#" -eq 2 ]] || { usage >&2; exit 2; }
      name=$2
      service_record "$name" >/dev/null
      is_database "$name" || fail "'$name' is not a database container."
      confirm_exact "UPDATE DATABASE $name"
      ensure_running_before_update "$name"
      backup_before_change
      update_database "$name"
    elif [[ "$1" == --all ]]; then
      [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }
      mapfile -t names < <(jq -r 'to_entries[] | select(.value.role == "application") | .key' "$MANIFEST")
      ((${#names[@]} > 0)) || fail "no application containers are configured."
      for name in "${names[@]}"; do ensure_running_before_update "$name"; done
      backup_before_change
      succeeded=()
      failed=()
      for name in "${names[@]}"; do
        if update_application "$name"; then
          succeeded+=("$name")
        else
          failed+=("$name")
          echo "Continuing with remaining application updates." >&2
        fi
      done
      printf '\nApplication update summary:\n'
      printf '  Updated: %s\n' "${succeeded[*]:-(none)}"
      printf '  Failed:  %s\n' "${failed[*]:-(none)}"
      if (("${#failed[@]}" > 0)); then
        echo "Batch completed with failures; successful updates were not rolled back." >&2
        exit 1
      fi
    else
      [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }
      name=$1
      service_record "$name" >/dev/null
      is_application "$name" || fail "'$name' is a database container; use 'services update --database $name'."
      ensure_running_before_update "$name"
      backup_before_change
      update_application "$name"
    fi
    ;;
  rollback)
    shift
    [[ "$#" -eq 1 ]] || { usage >&2; exit 2; }
    name=$1
    service_record "$name" >/dev/null
    is_application "$name" || fail "database image rollback is not automated; use the pre-change backup and documented recovery procedure."
    lock_operations
    ensure_manual_pull_policy "$name"
    read_rollback_state "$name"
    confirm_exact "ROLLBACK $name"
    backup_before_change
    rollback_application "$name"
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
