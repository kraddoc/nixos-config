{ config, pkgs, ... }:

{
  imports = [
    ./users/nergal.nix
    ./home-manager.nix
    #./user-directories.nix
    ./test.nix

    ./graphics/default.nix
    ./cli/default.nix
    ./shell/default.nix
    ./terminal/default.nix
    ./web/default.nix
    ./misc/default.nix
    ./tui/default.nix
    ./office/default.nix
    ./media/default.nix
  ];
}
