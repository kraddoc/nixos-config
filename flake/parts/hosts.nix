{ inputs, ... }:

let
  configuration = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = { inherit inputs; };
    modules = [ ../../hosts/irkalla/default.nix ];
  };
in
{
  flake.nixosConfigurations = {
    default = configuration;
    irkalla = configuration;
  };
}
