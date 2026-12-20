{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.my.network.containerIngress;
  trustedSources = lib.concatStringsSep ", " cfg.trustedClientIPv4;

  ruleset = pkgs.writeText "service-ingress.nft" ''
    # Replace only this table. The nft batch is applied atomically.
    destroy table inet service_ingress

    table inet service_ingress {
      chain forward_guard {
        type filter hook forward priority -1; policy accept;

        # Netavark performs DNAT in prerouting and accepts marked traffic
        # in its filter-priority forward chain. Run before that chain and
        # inspect the original host port from conntrack.
        ct direction original ct status dnat meta l4proto tcp \
          ct original proto-dst { 3002, 3003, 3004 } \
          ip saddr != { ${trustedSources} } \
          counter drop comment "self-hosted services: trusted clients only"
      }
    }
  '';
in
{
  options.my.network.containerIngress = {
    hostIPv4 = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Host IPv4 address used to publish LAN-facing self-hosted services.";
    };

    trustedClientIPv4 = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "IPv4 source addresses allowed to access published self-hosted services.";
    };
  };

  config = {
    assertions = [
      {
        assertion = cfg.hostIPv4 != null;
        message = "Set my.network.containerIngress.hostIPv4 in the host configuration.";
      }
      {
        assertion = cfg.trustedClientIPv4 != [ ];
        message = "Set my.network.containerIngress.trustedClientIPv4 in the host configuration.";
      }
    ];

    systemd.services =
      lib.genAttrs
        [
          "podman-redlib"
          "podman-miniflux"
          "podman-bookorbit"
        ]
        (_: {
          requires = [ "service-ingress-firewall.service" ];
          after = [
            "service-ingress-firewall.service"
            "network-online.target"
          ];
          wants = [ "network-online.target" ];
        })
      // {
        service-ingress-firewall = {
          description = "Restrict Podman self-hosted service ingress";
          wantedBy = [ "multi-user.target" ];
          before = [
            "podman-redlib.service"
            "podman-miniflux.service"
            "podman-bookorbit.service"
          ];
          after = [ "firewall.service" ];
          requires = [ "firewall.service" ];
          path = [ pkgs.nftables ];

          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };

          script = ''
            nft -f ${ruleset}
          '';
        };
      };
  };
}
