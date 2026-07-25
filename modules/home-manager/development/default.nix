{ config, pkgs, ... }:

{
  imports = [
    ./godot.nix
    ./rider.nix
  ];
}
