{ config, pkgs, ... }:

{
  imports = [
    ./godot.nix
    ./zed.nix
    #./rider.nix
    ./codex.nix
  ];
}
