{ config, lib, pkgs, ... }:

let
  serviceManifest = lib.mapAttrs (
    name: container: {
      inherit (container) image;
      pull = container.pull or "missing";
      role = if lib.hasSuffix "-db" name then "database" else "application";
      unit = "podman-${name}.service";
      dependsOn = container.dependsOn or [];
      hasHealthCheck =
        lib.any (option: lib.hasPrefix "--health-cmd=" option) (container.extraOptions or []);
    }
  ) config.virtualisation.oci-containers.containers;

  servicesCli = pkgs.writeShellApplication {
    name = "services";
    runtimeInputs = [
      config.virtualisation.podman.package
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gnused
      pkgs.jq
      pkgs.sudo
      pkgs.systemd
      pkgs.util-linux
    ];
    text = builtins.readFile ./services.sh;
  };
in
{
  environment.etc."nixos-services/manifest.json" = {
    text = builtins.toJSON serviceManifest;
    mode = "0444";
  };

  environment.systemPackages = [ servicesCli ];
}
