{ inputs, pkgs, ... }:

{
  home.packages = [
    inputs.nixpkgs-godot.legacyPackages.${pkgs.system}.godotPackages_4_8.godot-mono
  ];
}
