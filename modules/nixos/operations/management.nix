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
      pkgs.bash
      pkgs.jq
      pkgs.gnugrep
      pkgs.nh
      pkgs.nvd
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
