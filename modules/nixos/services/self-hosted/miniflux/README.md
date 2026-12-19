# Miniflux configuration

This module retains the repository's `latest` Miniflux image policy and manages presentation settings declaratively through the REST API.

## Managed presentation

- Theme: `system_sans_serif` (System - Sans Serif).
- Modernflux: Catppuccin Latte in light mode and Mocha in dark mode, Mauve accent.
- CSS source: vendored Sass snapshot pinned to `fb03d6029ad7d512f146bc88346437ac36c7ce30`, compiled locally with `pkgs.dart-sass`.
- Custom JavaScript: one thin reading progress bar fixed to the top of the viewport.
- CSS updates: manual; no external stylesheet import or automatic update mechanism.

The vendored source and license information are in [modernflux](modernflux/README.md).

## API key bootstrap

The API key is created in Miniflux's UI. Miniflux displays the token only when it is created.

1. Open Miniflux and sign in as the account whose presentation settings should be managed.
2. Open **Settings → API Keys**.
3. Create a key named `nixos-miniflux-config` and copy its token immediately.
4. From the repository root, edit the encrypted SOPS file:

   ```sh
   sops edit secrets/secrets.yaml
   ```

5. Add the token as the YAML value `miniflux_config_api_key`. Do not put it in a Nix file, shell command, environment variable, issue, or documentation.
6. Save and close the editor. SOPS re-encrypts the file. Commit the encrypted file change with the configuration branch.
7. Deploy only after the encrypted key exists. The SOPS declaration expects this key; secret installation will fail if it is absent.
8. Verify the service:

   ```sh
   systemctl status miniflux-configure.service
   journalctl -u miniflux-configure.service -b --no-pager
   ```

9. Confirm the system theme, Modernflux palette, and reading progress bar in Miniflux.

The key belongs to the selected Miniflux user. The service calls `GET /v1/me` to identify that user and updates only its theme, stylesheet, and custom JavaScript fields. A separate administrator API key is unnecessary.

## Key rotation

1. Create a replacement API key in Miniflux.
2. Replace `miniflux_config_api_key` using `sops edit secrets/secrets.yaml`.
3. Commit the encrypted change and deploy it.
4. Confirm `miniflux-configure.service` succeeds.
5. Revoke the old key in Miniflux.

The SOPS declaration restarts the oneshot service when the secret changes. The token is read through systemd's credential mechanism, not passed in the service command line or environment.

## Troubleshooting

- **Missing SOPS key:** verify that `miniflux_config_api_key` exists in the decrypted YAML and that the host identity can decrypt the file.
- **HTTP 401:** the key may have been revoked or created for another user. Replace it in Miniflux and SOPS.
- **API readiness timeout:** inspect `podman-miniflux.service`, the container logs, and port 3003.
- **Settings update failure:** inspect the service journal for the HTTP status. The API key and response body are not logged.
- **Stylesheet build failure:** inspect the Nix build output for the vendored Sass source and `pkgs.dart-sass`.

Run the configuration service again without modifying the database:

```sh
sudo systemctl restart miniflux-configure.service
```
