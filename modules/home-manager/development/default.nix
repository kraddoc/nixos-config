{ config, pkgs, ... }:

{
  imports = [
    ./godot.nix
    ./zed.nix
    ./codex.nix
  ];
}
