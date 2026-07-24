{ config, pkgs, ... }:

{
  imports = [
    ./users/nergal.nix
    ./home-manager.nix
    ./user-directories.nix

    ./cli/default.nix
    ./shell/default.nix
    ./terminal/default.nix
    ./web/default.nix
    ./misc/default.nix
    ./tui/default.nix
    ./office/default.nix
    ./media/default.nix
    ./gaming/default.nix
    ./development/default.nix
    ./ai/default.nix
  ];
}
