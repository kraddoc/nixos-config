{ lib, pkgs, ... }:

let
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
          ip saddr != { 192.168.0.100, 192.168.0.110 } \
          counter drop comment "self-hosted services: trusted clients only"
      }
    }
  '';
in
{
  systemd.services =
    lib.genAttrs [
      "podman-redlib"
      "podman-miniflux"
      "podman-bookorbit"
    ] (_: {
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
}
