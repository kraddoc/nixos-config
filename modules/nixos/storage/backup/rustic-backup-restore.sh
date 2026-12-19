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

echo "Available backup snapshots:"
echo "---------------------------"
rustic -P backup snapshots --all
printf '\nEnter the ID of the snapshot you want to restore: '
IFS= read -r snapshot

if [[ ! "$snapshot" =~ ^[0-9a-f]{8,64}$ ]]; then
  echo "Invalid snapshot ID. Expected 8–64 lowercase hexadecimal characters." >&2
  exit 2
fi

destination="/var/lib/rustic-restores/$snapshot"
if [[ -e "$destination" || -L "$destination" ]]; then
  echo "The restore destination already exists; refusing to overwrite it:" >&2
  echo "  $destination" >&2
  exit 1
fi

printf '\nRestore snapshot %s to:\n  %s\n\n' "$snapshot" "$destination"
echo "This will not change your live service files or databases."
printf 'Continue? [y/N] '
IFS= read -r answer
case "$answer" in
  y|Y|yes|YES) ;;
  *) echo "Restore cancelled."; exit 0 ;;
esac

install -d -m 0700 /var/lib/rustic-restores
mkdir -m 0700 "$destination"
if ! rustic -P backup restore "$snapshot" "$destination"; then
  echo "Restore failed. Any partially restored files were left here for inspection:" >&2
  echo "  $destination" >&2
  exit 1
fi

printf '\nRestore complete. Files are in:\n  %s\n' "$destination"
echo "Inspect the restored data before copying anything into a live service directory."
