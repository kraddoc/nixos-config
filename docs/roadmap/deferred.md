## Deferred and cross-phase considerations

These items are deliberately not independent phases:

- **Bare-metal recovery automation:** the current recovery process is documented, but replacement hardware setup, service reconstruction, and application cutover remain manual. Revisit only when the expected benefit justifies the added complexity.
- **Bitwarden clean-machine retrieval test:** preserve as an operational observation from Phase 1.
- **UPnP and qBittorrent:** inspect actual dependency before changing router behavior.
- **Smart TV access:** reconsider when Jellyfin is deployed.
- **Multi-host architecture:** the repository documents multi-host support as an intended direction, but currently configures one host. Avoid broad refactoring unless another host or a concrete requirement makes it worthwhile.
- **Container image pinning:** `latest` is an intentional maintainer policy documented in repository guidance. Do not change it incidentally during service lifecycle work.
