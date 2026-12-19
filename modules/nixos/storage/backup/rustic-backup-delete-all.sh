#!/usr/bin/env bash
set -euo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "Run this command with administrator privileges: sudo backup delete-all" >&2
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

runtime_dir="$(mktemp -d /run/rustic-backup-delete-all.XXXXXX)"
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

echo "Reading every snapshot in the Rustic repository..."
if ! rustic -P backup snapshots --json >"$runtime_dir/snapshots.json" 2>"$runtime_dir/snapshots.log"; then
  cat "$runtime_dir/snapshots.log" >&2
  exit 1
fi
if ! jq -e 'type == "array"' "$runtime_dir/snapshots.json" >/dev/null; then
  echo "Rustic returned an unexpected snapshot listing format." >&2
  exit 1
fi

mapfile -t snapshot_ids < <(
  jq -r '
    (if length > 0 and (.[0] | has("snapshots"))
     then [.[] | .snapshots[]]
     else .
     end)
    | .[].id
  ' "$runtime_dir/snapshots.json"
)

if [[ "${#snapshot_ids[@]}" -eq 0 ]]; then
  echo "The repository contains no snapshots. Nothing to delete."
  exit 0
fi

echo
echo "THE FOLLOWING OPERATION IS DESTRUCTIVE."
printf 'It will remove all %d snapshots from the Rustic repository:\n' "${#snapshot_ids[@]}"
jq -r '
  (if length > 0 and (.[0] | has("snapshots"))
   then [.[] | .snapshots[]]
   else .
   end)
  | sort_by(.time)
  | reverse
  | .[]
  | "  " + .id[0:8] + "  " +
    (.time // "unknown date" | sub("T"; " ") | sub("\\.[0-9]+.*$"; "")) +
    "  " + (.paths // [] | join(", "))
' "$runtime_dir/snapshots.json"

echo
echo "All backup history and the data referenced only by those snapshots will be deleted."
echo "The repository itself will remain initialized and can be used for future backups."
echo "This cannot be undone."
echo
printf 'Type DELETE ALL BACKUPS to continue: '
IFS= read -r confirmation
if [[ "$confirmation" != "DELETE ALL BACKUPS" ]]; then
  echo "Deletion cancelled. No snapshots were removed."
  exit 0
fi

echo
echo "Removing snapshots..."
for snapshot_id in "${snapshot_ids[@]}"; do
  if ! rustic -P backup forget "$snapshot_id"; then
    echo "Failed while removing snapshot $snapshot_id." >&2
    echo "Some earlier snapshots may already have been removed; pruning was not run." >&2
    exit 1
  fi
done

echo
echo "Pruning unreferenced repository data..."
if ! rustic -P backup prune >"$runtime_dir/prune.log" 2>&1; then
  cat "$runtime_dir/prune.log" >&2
  echo "All snapshots were removed, but pruning did not complete." >&2
  exit 1
fi

echo "All snapshots removed and repository pruning completed."
echo "The Rustic repository remains initialized and ready for future backups."
