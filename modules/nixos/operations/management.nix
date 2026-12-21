{
  pkgs,
  ...
}:

let
  systemCli = pkgs.writeShellApplication {
    name = "system";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.git
      pkgs.gnugrep
      pkgs.gnused
      pkgs.nh
      pkgs.nix
      pkgs.systemd
      pkgs.util-linux
    ];
    text = builtins.readFile ./system.sh;
  };
in
{
  environment.systemPackages = [ systemCli ];
}
