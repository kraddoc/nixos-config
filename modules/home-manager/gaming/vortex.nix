{ inputs, ... }:

{
  # The upstream Vortex flake exposes its Linux app as a Home Manager package.
  # Keep it in the user profile: Vortex manages per-user game and mod state.
  home.packages = [
    inputs.vortex.packages.x86_64-linux.default
  ];
}
