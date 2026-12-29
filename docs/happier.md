# Happier coding sessions

Happier provides a local agent-session manager with browser, desktop, and mobile clients. The CLI and daemon run on this workstation; coding agents execute locally against the working directories and credentials available to the user. The browser client at https://cloud.happier.dev is the initial interface, so no desktop AppImage or FUSE integration is required.

## Installed components

- Happier CLI **0.2.29**, pinned to the upstream Linux x86_64 release archive and SHA-256 digest in `happier-package.nix`.
- Happier daemon, launched as a Home Manager user service.
- The existing `pkgs.codex` package. Happier does not install a second Codex copy or rewrite Codex settings.
- The official browser client at https://cloud.happier.dev.

The CLI release is a prebuilt upstream artifact rather than a source build. Nix pins the artifact and supplies its runtime dependencies; it does not track the moving stable installer endpoint. Updating Happier requires an intentional version and hash update in `happier-package.nix`.

The official Happier Linux desktop app is distributed as AppImage, DEB, and RPM. The AppImage requires FUSE 2 and EGL/OpenGL ES libraries; it is not included in this initial NixOS integration. The browser client is the lower-friction supported interface on NixOS.

## Codex integration

Happier's default Codex backend is the native Codex App Server. Keep the existing Codex package and configuration as the source of truth:

```sh
codex --version
codex login
```

Happier's shared App Server control on Linux requires Codex CLI **0.131.0 or newer**. If the installed `pkgs.codex` is older, update the package set or wait for the required version before relying on shared terminal/app control. Happier's machine settings can inspect local Codex authentication and launch `codex login`; its connected-service device-code flow is an alternative, not a requirement to duplicate credentials.

Codex subagent definitions and other Codex-specific settings remain under Codex's own configuration. Happier launches Codex and exposes supported session/subagent activity; this module deliberately does not write to `~/.codex`.

## First-time setup

1. Apply the reviewed NixOS/Home Manager configuration using the normal deployment workflow.
2. Open https://cloud.happier.dev and create or sign in to a Happier account.
3. Authenticate the local CLI:

   ```sh
   happier auth login
   ```

   Follow the approval URL/code flow in the browser. The CLI creates its local state under `~/.happier`; no credentials are stored in this repository or Nix store.
4. Authenticate Codex separately if it is not already signed in:

   ```sh
   codex login
   ```

5. Check the detected machine and Codex provider in Happier's settings.

Happier's server account and the coding agent's provider authentication are separate. Installing the CLI does not authenticate Codex.

## Daemon lifecycle

The Home Manager unit is intentionally installed but not enabled automatically. This avoids starting an unauthenticated daemon during login and leaves the decision to the user.

After completing Happier authentication, start the unit manually:

```sh
systemctl --user start happier-daemon.service
systemctl --user status happier-daemon.service
journalctl --user -u happier-daemon.service -f
```

The unit is deliberately not enabled for automatic login startup. It runs only after you explicitly start it, and stops with your user session.

The service runs as the normal user, uses the pinned CLI, restarts on failure, and receives SIGTERM during shutdown. Its start condition requires a local Happier access-key file under the selected server profile (normally `~/.happier/servers/cloud/access.key`; the legacy `~/.happier/access.key` location is also accepted). It has no public listening port; Happier's local control endpoint is loopback-only and outbound relay connections are initiated by the daemon.

Manage it with:

```sh
systemctl --user start happier-daemon.service
systemctl --user stop happier-daemon.service
systemctl --user restart happier-daemon.service
happier daemon status
happier daemon list
happier daemon logs
```

Do not also run `happier service install`: that command creates a second service definition outside Home Manager and would compete with this unit.

## Starting and managing sessions

From a repository directory:

```sh
happier codex
```

Or open https://cloud.happier.dev, choose **New session**, select this machine, the repository directory, and Codex. The local daemon must be running for remote session creation. Use `happier --help` for session, attach, resume, and inspection commands. For a session created in Happier, `happier attach <session-id>` opens its Codex terminal interface on the same machine.

Happier's Codex App Server shared-control path works for sessions started through Happier. It cannot attach a second writer to an independently started Codex thread that is already running.

## Troubleshooting

- **CLI not found:** open a new shell after Home Manager activation and check `command -v happier`.
- **Daemon does not start:** check that an access key exists under `~/.happier/servers/<server-id>/access.key` (normally `servers/cloud/access.key`), or at the legacy `~/.happier/access.key` path; then inspect `systemctl --user status happier-daemon.service` and the user journal.
- **Machine appears offline:** verify the user service is active and the workstation has outbound network access to the configured relay.
- **Codex is not detected:** run `command -v codex`, `codex --version`, and `codex login`; check that the user service inherits the Home Manager profile in its PATH.
- **App Server launch fails:** verify Codex CLI is version 0.131.0 or newer. Happier does not silently fall back from its default App Server backend; ACP/MCP are explicit alternative backends.
- **Authentication issues:** Happier account authentication and Codex provider authentication are separate. Check both in Happier settings and Codex CLI.

## Security and deferred options

Session content is end-to-end encrypted on clients before relay synchronization, while routing metadata remains visible to the relay. The agent itself runs locally and communicates directly with its model provider. Using Happier Cloud means trusting its availability and metadata handling, not placing the local repository or agent process on the relay.

No self-hosted relay, public ingress, SOPS secret, desktop package, or additional system daemon is introduced. Self-hosting the relay and packaging the native desktop client can be evaluated separately if the browser client proves insufficient.
