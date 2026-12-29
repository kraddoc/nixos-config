{ config, pkgs, ... }:

let
  happier = pkgs.callPackage ./happier-package.nix { };
in
{
  home.packages = [ happier ];

  # This unit is deliberately not enabled by default. Authenticate Happier first,
  # then enable it explicitly with systemctl --user.
  systemd.user.services.happier-daemon = {
    Unit = {
      Description = "Happier local coding-agent session daemon";
      ConditionPathExistsGlob = [
        "%h/.happier/servers/*/access.key"
        "%h/.happier/access.key"
      ];
    };

    Service = {
      Type = "simple";
      ExecStart = "${happier}/bin/happier daemon start-sync";
      Restart = "on-failure";
      RestartSec = "5s";
      TimeoutStopSec = "30s";
      KillMode = "control-group";
      NoNewPrivileges = true;
      PrivateTmp = true;
      Environment = "PATH=${config.home.profileDirectory}/bin:/run/current-system/sw/bin";
    };

    Install.WantedBy = [ ];
  };
}
