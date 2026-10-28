{
  description = "Nergal's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    helium-flake = {
      url = "github:oxcl/nix-flake-helium-browser";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nvf = {
      url = "github:notashelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hytale-launcher.url = "github:JPyke3/hytale-launcher-nix";
    spicetify-nix.url = "github:Gerg-L/spicetify-nix";
    amethyst = {
      url = "github:ChrisDKN/Amethyst-Mod-Manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    modern-glass = {
      url = "github:Demetter/ModernGlass";
      flake = false; 
    };
  };

  outputs = inputs@{ flake-parts, home-manager, nvf, hytale-launcher, spicetify-nix, helium-flake, amethyst, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];
      imports = [
        # We will import our own module here later
      ];
      perSystem = { config, self', inputs', pkgs, system, ...}: {
        # We'll keep this empty for now
      };
      flake = {
        nixosConfigurations.default = inputs.nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            ./hosts/irkalla/hardware-configuration.nix
            ./modules/system/default.nix
            home-manager.nixosModules.home-manager
            {
              home-manager.extraSpecialArgs = { inherit inputs; };
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.users.nergal = import ./modules/home-manager/default.nix;
            }
          ];
        };
      };
    };
}
