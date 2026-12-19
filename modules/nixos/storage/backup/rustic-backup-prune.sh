#!/usr/bin/env bash
set -euo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "Run this command with administrator privileges: sudo rustic-backup-prune" >&2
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

runtime_dir="$(mktemp -d /run/rustic-backup-prune.XXXXXX)"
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

echo "Retention policy:"
echo "  Daily snapshots:   7"
echo "  Weekly snapshots:  4"
echo "  Monthly snapshots: 3"
echo
echo "Preview only — no snapshots will be removed:"
echo "---------------------------------------------"
rustic -P backup -P retention forget --dry-run

echo
echo "Review the list above. The policy is applied independently to each"
echo "snapshot group (host, label, and paths). Pruning may take time and"
echo "may transfer data to repack partially used repository files."
printf '\nPermanently remove the snapshots marked for removal and prune the repository? [y/N] '
IFS= read -r answer
case "$answer" in
  y|Y|yes|YES) ;;
  *) echo "Pruning cancelled. No snapshots were removed."; exit 0 ;;
esac

echo
echo "Applying retention policy and pruning repository..."
rustic -P backup -P retention forget --prune
echo "Retention and pruning completed."
