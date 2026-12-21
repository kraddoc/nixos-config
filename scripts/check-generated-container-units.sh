#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

generated="$(nix eval --impure --json --expr '
  let
    config = (builtins.getFlake (toString ./.)).nixosConfigurations.irkalla.config;
  in {
    units = {
      bookorbit = config.systemd.units."podman-bookorbit.service".text;
      bookorbitDb = config.systemd.units."podman-bookorbit-db.service".text;
      miniflux = config.systemd.units."podman-miniflux.service".text;
      minifluxDb = config.systemd.units."podman-miniflux-db.service".text;
    };
    scripts = {
      bookorbit = config.systemd.services.podman-bookorbit.script;
      bookorbitDb = config.systemd.services.podman-bookorbit-db.script;
      miniflux = config.systemd.services.podman-miniflux.script;
      minifluxDb = config.systemd.services.podman-miniflux-db.script;
    };
  }'
)"

assert_contains() {
  local value="$1"
  local expected="$2"
  if ! grep -Fq -- "$expected" <<<"$value"; then
    echo "Expected '$expected' in generated systemd configuration" >&2
    exit 1
  fi
}

for service in bookorbit bookorbitDb miniflux minifluxDb; do
  unit="$(jq -r ".units.$service" <<<"$generated")"
  script="$(jq -r ".scripts.$service" <<<"$generated")"
  assert_contains "$unit" "Type=notify"
  assert_contains "$unit" "NotifyAccess=all"
  assert_contains "$script" "--sdnotify=healthy"
done

assert_contains "$(jq -r '.units.bookorbit' <<<"$generated")" "TimeoutStartSec=300s"
assert_contains "$(jq -r '.units.bookorbitDb' <<<"$generated")" "TimeoutStartSec=180s"
assert_contains "$(jq -r '.units.miniflux' <<<"$generated")" "TimeoutStartSec=300s"
assert_contains "$(jq -r '.units.minifluxDb' <<<"$generated")" "TimeoutStartSec=180s"

for service in bookorbit bookorbitDb minifluxDb; do
  unit="$(jq -r ".units.$service" <<<"$generated")"
  assert_contains "$unit" "BindsTo=workspace.mount"
  assert_contains "$unit" "RequiresMountsFor=/workspace"
  assert_contains "$unit" "ConditionPathIsMountPoint=/workspace"
  if ! grep -Eq '^After=.*workspace\.mount' <<<"$unit"; then
    echo "Expected After= ordering on workspace.mount" >&2
    exit 1
  fi
done

echo "Generated container systemd unit checks passed."
