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
      pkgs.systemd
      pkgs.util-linux
    ];
    text = builtins.readFile ./system.sh;
  };
in
{
  environment.systemPackages = [ systemCli ];
}
