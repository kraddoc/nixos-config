{ lib, pkgs, config, ... }:

let
  inherit (lib)
    mkIf
    mkEnableOption
    mkOption
    types
    literalExpression
    flatten
    ;

  cfg = config.programs.freetube;

  # Serialised as a single JSON array; the activation script resolves handles,
  # then writes the final NeDB-format profiles.db.
  profilesJson = builtins.toJSON cfg.profiles;

  # ---------------------------------------------------------------------------
  # Sub-types
  # ---------------------------------------------------------------------------

  subscriptionType = types.submodule {
    options = {
      id = mkOption {
        type    = types.nullOr types.str;
        default = null;
        description = ''
          YouTube channel ID (e.g. "UCfEkarF_pUayXFVWHHsm11w").
          Either this or {option}`handle` must be set.
        '';
      };
      handle = mkOption {
        type    = types.nullOr types.str;
        default = null;
        example = "@CalcioBerlin";
        description = ''
          YouTube channel handle (e.g. "@CalcioBerlin"). When set and
          {option}`id` is null, the activation script uses
          {command}`yt-dlp` to resolve the channel ID automatically and
          caches the result in
          {file}`~/.config/FreeTube/channel_ids.lock.json`.
        '';
      };
      name = mkOption {
        type = types.str;
        description = "Human-readable channel name.";
      };
      thumbnail = mkOption {
        type    = types.str;
        default = "";
        description = "URL to the channel thumbnail (leave empty to let FreeTube fetch it).";
      };
    };
  };

  profileType = types.submodule {
    options = {
      _id = mkOption {
        type = types.str;
        example = "allChannels";
        description = ''
          Internal FreeTube profile identifier. The default profile
          FreeTube creates on first launch uses the id "allChannels".
        '';
      };
      name = mkOption {
        type = types.str;
        example = "All Channels";
        description = "Display name of the profile.";
      };
      bgColor = mkOption {
        type = types.str;
        default = "#BD93F9";
        description = "Background colour (hex) for the profile badge.";
      };
      textColor = mkOption {
        type = types.str;
        default = "#000000";
        description = "Text colour (hex) for the profile badge.";
      };
      subscriptions = mkOption {
        type = types.listOf subscriptionType;
        default = [];
        description = "List of channel subscriptions in this profile.";
      };
    };
  };

in
{
  options.programs.freetube = {
    enable = mkEnableOption "declarative FreeTube profiles (subscriptions)";

    profiles = mkOption {
      type = types.listOf profileType;
      default = [];
      example = literalExpression ''
        [
          {
            _id   = "allChannels";
            name  = "All Channels";
            bgColor   = "#BD93F9";
            textColor = "#000000";
            subscriptions = [
              { id = "UCVls1GmFKf6WlTraIb_IaJg"; name = "DistroTube"; thumbnail = ""; }
              { id = "UC9-y-6csu5WGm29I7JiwpnA";  name = "Computerphile"; thumbnail = ""; }
            ];
          }
        ]
      '';
      description = ''
        List of FreeTube profiles written to
        {file}`$XDG_CONFIG_HOME/FreeTube/profiles.db` in NeDB format.

        This is **fully declarative**: any subscriptions added in the GUI
        will be overwritten on the next {command}`home-manager switch`.
        Add new subscriptions to this list instead.

        When empty (the default), {file}`profiles.db` is left unmanaged
        so FreeTube controls it at runtime.
      '';
    };
  };

  config = mkIf cfg.enable {

    assertions = flatten (map (profile:
      map (sub: {
        assertion = sub.id != null || sub.handle != null;
        message = ''
          programs.freetube: subscription "${sub.name}" in profile "${profile.name}" \
          must have either `id` or `handle` set.
        '';
      }) profile.subscriptions
    ) cfg.profiles);

    # Raw JSON written to the Nix store; the activation script processes it into
    # the mutable NeDB profiles.db (resolving handles along the way).
    xdg.configFile."FreeTube/hm_profiles_raw.json" = mkIf (cfg.profiles != []) {
      text = profilesJson;
    };

    # Resolve channel handles → IDs via yt-dlp, then write profiles.db.
    # IDs are cached in channel_ids.lock.json so each handle is only fetched once.
    home.activation.freetubeSyncProfiles = lib.hm.dag.entryAfter
      [ "writeBoundary" ]
      (mkIf (cfg.profiles != []) ''
        _ft_raw="${config.xdg.configHome}/FreeTube/hm_profiles_raw.json"
        _ft_cache="$HOME/.config/FreeTube/channel_ids.lock.json"
        _ft_profiles="$HOME/.config/FreeTube/profiles.db"

        run mkdir -p "$(dirname "$_ft_profiles")"
        [ -f "$_ft_cache" ] || echo '{}' > "$_ft_cache"

        # Resolve any handle not yet in the cache using yt-dlp.
        for _ft_handle in $(${pkgs.jq}/bin/jq -r \
            '[.[].subscriptions[] | select(.id == null and .handle != null) | .handle] | unique[]' \
            "$_ft_raw"); do
          if ! ${pkgs.jq}/bin/jq -e --arg h "$_ft_handle" 'has($h)' "$_ft_cache" > /dev/null 2>&1; then
            echo "freetube: resolving $_ft_handle" >&2
            _ft_id=$(${pkgs.yt-dlp}/bin/yt-dlp \
                --flat-playlist --playlist-items 1 -J --no-warnings \
                "https://www.youtube.com/$_ft_handle" 2>/dev/null \
              | ${pkgs.jq}/bin/jq -r \
                '(.channel_id // .id) | select(. != null) | select(startswith("UC"))' \
              2>/dev/null || true)

            if [ -n "$_ft_id" ]; then
              echo "freetube: $_ft_handle → $_ft_id" >&2
              ${pkgs.jq}/bin/jq --arg h "$_ft_handle" --arg id "$_ft_id" \
                '.[$h] = $id' "$_ft_cache" > "$_ft_cache.tmp" \
                && mv "$_ft_cache.tmp" "$_ft_cache"
            else
              echo "freetube: warning: could not resolve $_ft_handle" >&2
            fi
          fi
        done

        # Emit one compact JSON object per profile (NeDB format)
        ${pkgs.jq}/bin/jq -c \
          --argjson cache "$(cat "$_ft_cache")" \
          '.[] | {
            _id,
            name,
            bgColor,
            textColor,
            subscriptions: [
              .subscriptions[] |
              if (.id == null and .handle != null) then
                . + { id: ($cache[.handle] // null) }
              else . end |
              del(.handle) |
              select(.id != null)
            ]
          }' "$_ft_raw" > "$_ft_profiles"

        unset _ft_raw _ft_cache _ft_profiles _ft_handle _ft_id
      '');
  };
}
