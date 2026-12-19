#!/usr/bin/env bash
set -euo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "Run this command with sudo: sudo rustic-backup-restore" >&2
  exit 1
fi

if [[ ! -t 0 ]]; then
  echo "This command needs an interactive terminal." >&2
  exit 1
fi

exec 9>/run/lock/rustic-backup.lock
if ! flock -n 9; then
  echo "Another Rustic operation is already running; wait for it to finish." >&2
  exit 1
fi

secrets_dir="/run/secrets"
for secret in \
  "$secrets_dir/rustic-filen-email" \
  "$secrets_dir/rustic-filen-password" \
  "$secrets_dir/rustic-filen-api-key" \
  "$secrets_dir/rustic-repository-password"; do
  if [[ ! -s "$secret" ]]; then
    echo "Required backup credential is missing: $secret" >&2
    echo "Check that the backup module is enabled and SOPS secrets are installed." >&2
    exit 1
  fi
done

runtime_dir="$(mktemp -d /run/rustic-backup-restore.XXXXXX)"
trap 'rm -rf -- "$runtime_dir"' EXIT
chmod 0700 "$runtime_dir"
umask 077

filen_email="$(<"$secrets_dir/rustic-filen-email")"
filen_password="$(<"$secrets_dir/rustic-filen-password")"
filen_api_key="$(<"$secrets_dir/rustic-filen-api-key")"

if [[ -z "$filen_email" || -z "$filen_password" || -z "$filen_api_key" ]]; then
  echo "Filen credentials are incomplete." >&2
  exit 1
fi

{
  printf '[filen]\n'
  printf 'type = filen\n'
  printf 'email = %s\n' "$filen_email"
  printf 'upload_concurrency = 4\n'
  printf 'password = %s\n' "$(printf '%s' "$filen_password" | rclone obscure -)"
  printf 'api_key = %s\n' "$(printf '%s' "$filen_api_key" | rclone obscure -)"
} > "$runtime_dir/rclone.conf"
chmod 0600 "$runtime_dir/rclone.conf"
unset filen_email filen_password filen_api_key

export RCLONE_CONFIG="$runtime_dir/rclone.conf"
export RUSTIC_PASSWORD_FILE="$secrets_dir/rustic-repository-password"
export RUSTIC_CACHE_DIR="/var/cache/rustic"
install -d -m 0700 "$RUSTIC_CACHE_DIR"

if ! rustic -P backup snapshots --json >"$runtime_dir/snapshots.json" 2>"$runtime_dir/snapshots.log"; then
  cat "$runtime_dir/snapshots.log" >&2
  exit 1
fi
if ! jq -e 'type == "array"' "$runtime_dir/snapshots.json" >/dev/null; then
  echo "Rustic returned an unexpected snapshot listing format." >&2
  exit 1
fi

# Rustic emits either a flat snapshot array or grouped objects containing
# "snapshots". Normalize both forms, then show newest snapshots first.
mapfile -t snapshot_records < <(
  jq -r '
    (if length > 0 and (.[0] | has("snapshots"))
     then [.[] | .snapshots[]]
     else .
     end)
    | sort_by(.time)
    | reverse
    | .[]
    | @base64
  ' "$runtime_dir/snapshots.json"
)

# Categorize snapshots by their configured label, with source paths as a
# fallback. Keep unrecognized future backup groups under "Other backups".
snapshot_category() {
  jq -r '
    ((.label // "") | ascii_downcase) as $label |
    ((.paths // []) | tostring) as $paths |
    if $label == "bookorbit-files"
       or ($paths | contains("/workspace/services/bookorbit/"))
    then "bookorbit"
    elif $label == "postgresql-dumps"
       or ($paths | contains("/workspace/backup-staging/rustic"))
    then "postgresql"
    else "other"
    end
  ' <<<"$1"
}

if [[ "${#snapshot_records[@]}" -eq 0 ]]; then
  echo "No backup snapshots were found in the repository."
  exit 0
fi

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  color_reset=$'\033[0m'
  color_cyan=$'\033[1;36m'
  color_green=$'\033[1;32m'
  color_yellow=$'\033[1;33m'
  color_dim=$'\033[2m'
  color_bold=$'\033[1m'
else
  color_reset=""
  color_cyan=""
  color_green=""
  color_yellow=""
  color_dim=""
  color_bold=""
fi

printf '\n%bAvailable backup snapshots%b\n' "$color_cyan" "$color_reset"
printf '%s\n' "Snapshots are grouped by the data they contain; newest first within each group."
printf '\n'

snapshot_ids=()
for group in bookorbit postgresql other; do
  group_count=0

  case "$group" in
    bookorbit) group_title="BookOrbit files" ;;
    postgresql) group_title="PostgreSQL database dumps" ;;
    other) group_title="Other backups" ;;
  esac

  for record_b64 in "${snapshot_records[@]}"; do
    record="$(printf '%s' "$record_b64" | base64 --decode)"
    [[ "$(snapshot_category "$record")" == "$group" ]] || continue

    if (( group_count == 0 )); then
      printf '%b%s%b\n' "$color_cyan" "$group_title" "$color_reset"
    fi
    group_count=$((group_count + 1))

    snapshot_id="$(jq -r '.id' <<<"$record")"
    snapshot_time="$(jq -r '.time // "unknown date" | sub("T"; " ") | sub("\\.[0-9]+"; "")' <<<"$record")"
    snapshot_host="$(jq -r '.hostname // "unknown host"' <<<"$record")"
    snapshot_label="$(jq -r '.label // empty' <<<"$record")"
    snapshot_paths="$(jq -r 'if (.paths | type) == "array" then .paths | join(", ") else (.paths // "unknown paths") end' <<<"$record")"

    snapshot_ids+=("$snapshot_id")
    printf '  %b[%2d]%b  %b%s%b  %s' \
      "$color_green" "${#snapshot_ids[@]}" "$color_reset" \
      "$color_bold" "$snapshot_time" "$color_reset" "$snapshot_host"
    if [[ -n "$snapshot_label" ]]; then
      printf '  %b(%s)%b' "$color_dim" "$snapshot_label" "$color_reset"
    fi
    printf '\n'
    printf '       %s\n' "$snapshot_paths"
    printf '       %bID: %s%b\n\n' "$color_dim" "$snapshot_id" "$color_reset"
  done

  if (( group_count > 0 )); then
    printf '\n'
  fi
done

printf '%bEnter snapshot number (0 to cancel):%b ' "$color_yellow" "$color_reset"
IFS= read -r selection

if [[ "$selection" == "0" ]]; then
  echo "Restore cancelled."
  exit 0
fi

if [[ ! "$selection" =~ ^[0-9]+$ ]]; then
  echo "Invalid selection. Enter one of the displayed snapshot numbers." >&2
  exit 2
fi

selection_number=$((10#$selection))
if (( selection_number < 1 || selection_number > ${#snapshot_ids[@]} )); then
  echo "Selection is outside the available range." >&2
  exit 2
fi

snapshot="${snapshot_ids[$((selection_number - 1))]}"
destination="/var/lib/rustic-restores/$snapshot"

if [[ -e "$destination" || -L "$destination" ]]; then
  echo "The restore destination already exists; refusing to overwrite it:" >&2
  echo "  $destination" >&2
  exit 1
fi

printf '\n%bRestore target%b\n' "$color_cyan" "$color_reset"
printf '  Snapshot: %s\n' "$snapshot"
printf '  Location: %s\n\n' "$destination"
echo "This will not change your live service files or databases."
printf '%bContinue? [y/N]%b ' "$color_yellow" "$color_reset"
IFS= read -r answer
case "$answer" in
  y|Y|yes|YES) ;;
  *) echo "Restore cancelled."; exit 0 ;;
esac

install -d -m 0700 /var/lib/rustic-restores
mkdir -m 0700 "$destination"
printf '\n%bRestoring snapshot...%b\n' "$color_cyan" "$color_reset"
if ! rustic -P backup restore "$snapshot" "$destination"; then
  echo "Restore failed. Any partially restored files were left here for inspection:" >&2
  echo "  $destination" >&2
  exit 1
fi

printf '\n%bRestore complete.%b Files are in:\n  %s\n' "$color_green" "$color_reset" "$destination"
echo "Inspect the restored data before copying anything into a live service directory."
