# Vendored Modernflux stylesheet source

- Upstream: https://github.com/ryanccn/modernflux
- Pinned upstream commit: `fb03d6029ad7d512f146bc88346437ac36c7ce30`
- License: AGPL-3.0-or-later; see `LICENSES/AGPL-3.0-or-later.txt`.
- Copyright and SPDX notices are retained in upstream source files.

The NixOS module compiles the vendored Sass source with `pkgs.dart-sass`. It combines `src/base.scss` with `src/system-mocha-mauve.scss`. No source is downloaded during evaluation, build, boot, or service startup.

The theme follows Miniflux's native system theme selection: Catppuccin Latte in light mode and Mocha in dark mode, with Mauve as the accent. Miniflux is configured to use `system_sans_serif`.

## Manual updates

When choosing to update Modernflux, select an upstream commit, review its changes, update the vendored Sass sources and license from that commit, and regenerate the system-mocha-mauve theme variables from the upstream `build.ts` template if its logic changed. Update the pinned commit in this README and the parent Miniflux README. Build and visually test both light and dark modes. Do not add runtime imports or automatic update mechanisms.
