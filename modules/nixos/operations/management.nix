{
  pkgs,
  ...
}:

let
  systemCli = pkgs.writeShellApplication {
    name = "system";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.sudo
      pkgs.systemd
      pkgs.util-linux
    ];
    text = builtins.readFile ./system.sh;
  };
in
{
  environment.systemPackages = [ systemCli ];
}
