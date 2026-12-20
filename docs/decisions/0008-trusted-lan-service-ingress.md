# ADR-0008: Trusted-LAN ingress for published self-hosted services

- Record created: 2026-12-20
- Status: Accepted; implemented and runtime-tested on `irkalla`

## Context

Irkalla runs Redlib, Miniflux, and BookOrbit as Podman-backed OCI containers. Their published host ports are DNATed by Netavark and traverse the host's forwarding path. The NixOS input firewall alone does not provide the intended access boundary for these DNAT-forwarded connections.

The host is connected to a LAN that includes trusted devices and other clients. The router's isolated guest networks are a separate control; they do not restrict every other device on the main LAN. The desired policy is to make the three web applications available locally and to explicitly trusted LAN clients, without exposing them to the rest of the LAN or the public internet.

## Decision

- **Confirmed:** Restrict Redlib (host port 3002), Miniflux (3003), and BookOrbit (3004) to a single host-level IPv4 allowlist shared by all three services.
- **Confirmed:** Publish each application on both host loopback and Irkalla's LAN address, rather than all host interfaces.
- **Confirmed:** Enforce the allowlist with a dedicated nftables `inet service_ingress` forward-hook chain, independent of the NixOS iptables-managed firewall and Netavark's generated table.
- **Confirmed:** Match DNATed TCP traffic by conntrack's original destination port and original connection direction. Drop matching traffic when its IPv4 source is not in the trusted allowlist. Run the guard at priority `-1`, before Netavark's filter-priority forwarding chain.
- **Confirmed:** The current trusted addresses are Irkalla (`192.168.0.100`) and the reserved phone address (`192.168.0.110`).
- **Confirmed:** Keep router guest-network isolation enabled and do not add router port forwarding.
- **Confirmed:** Do not add the smart TV to the trusted list at this stage; revisit its access after Jellyfin is installed.
- **Confirmed:** Leave UPnP unchanged until qBittorrent's dependency on it has been checked.
- **Confirmed:** Require the ingress firewall systemd unit to succeed before the three application container units start. The container units also wait for `network-online.target` because their host ports bind to the LAN address.

## Alternatives

- **NixOS input firewall alone:** insufficient for the intended policy because Podman's published ports are DNAT-forwarded and do not follow the ordinary host INPUT path.
- **Bind published ports to every host interface:** rejected because it exposes listeners on interfaces beyond loopback and the intended LAN address.
- **Loopback-only publication:** does not meet the requirement for trusted phone access over the LAN.
- **Router guest isolation alone:** insufficient because it does not restrict other clients on the main LAN.
- **Router Access Control allowlist:** not selected; it would impose a broader device-admission policy and inconvenience visitors, rather than limiting access only to these services.
- **Separate allowlists per application:** not selected; one shared trusted-client list is simpler and matches the current access policy.
- **Changing UPnP as part of this work:** explicitly deferred until qBittorrent's incoming-connectivity requirements are verified.

## Consequences

The ingress guard protects only the three listed DNATed TCP host ports. It does not claim that every service or listening socket on Irkalla is LAN-only. Database ports remain unpublished and database communication remains on Podman networks.

Host-originated requests to loopback use the local output path rather than the forwarding hook, so the guard does not block local access. Container reply traffic is not matched by the original-direction condition.

This is IP-based network access control, not cryptographic device authentication. Its operation assumes the LAN addressing and trusted-client reservations remain accurate; a client able to spoof a trusted source address may bypass an IP-only allowlist. Guest isolation remains a separate router-side control.

The separate nftables table is not the NixOS firewall backend and must not be confused with Netavark's generated chains. The ingress service installs only its own table. NixOS firewall start/reload scripts were inspected and do not flush the complete nftables ruleset, so the independent table persists across those operations.

Runtime testing on 2026-12-20 confirmed that local access and trusted-phone access worked and that an untrusted LAN client was blocked. The maintainer subsequently switched to the new system configuration. These tests validate the reported host and client paths; they do not constitute a penetration test or verify source-address spoofing resistance.

## Historical evidence

- **Confirmed:** the maintainer selected a shared trusted-client allowlist for the three web services and supplied the host and phone addresses.
- **Confirmed:** the maintainer rejected router Access Control allowlisting because of the inconvenience to guests, and chose router guest isolation instead.
- **Confirmed:** the maintainer deferred UPnP changes pending a qBittorrent dependency check and excluded the smart TV pending future Jellyfin requirements.
- **Confirmed:** the feature branch adds the ingress module, service port bindings, systemd ordering, and corresponding architecture/operations documentation.
- **Confirmed:** the maintainer reported successful runtime behavior and switching to the new system configuration on 2026-12-20.
- **Unknown:** whether other firewall implementations or network segmentation designs were evaluated beyond the alternatives recorded above.
