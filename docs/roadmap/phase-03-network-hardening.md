## Phase 3 — Network hardening

**Status: Complete**

See [System operations — Ports and network exposure](../operations.md#ports-and-network-exposure) and [ADR-0008](../decisions/0008-trusted-lan-service-ingress.md).

**Merged:** PR [#6 — Restrict self-hosted services to trusted LAN clients](https://github.com/kraddoc/nixos-config/pull/6)  
**Merge commit:** `974204393d11ff68312a937dc38555c06722fa5e`  
**Activated and runtime-tested:** maintainer confirmed the merged configuration was switched and expected behavior was observed.

Implemented:

- Dedicated nftables forwarding guard for Podman-published services.
- Redlib, Miniflux, and BookOrbit restricted to loopback and Irkalla's LAN address.
- Shared trusted-client allowlist.
- Guest Wi-Fi isolation retained at router level.
- Steam Remote Play automatic firewall openings removed.
- No router port forwarding introduced.
- ADR-0008 and operational documentation added.

Deferred considerations:

- Verify qBittorrent's UPnP dependency before changing router UPnP settings.
- Reconsider smart TV access after Jellyfin is installed.

Do not reopen this phase without a concrete regression or new requirement.
