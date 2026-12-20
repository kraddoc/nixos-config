{ inputs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/nixos/default.nix
    inputs.sops-nix.nixosModules.sops
    inputs.home-manager.nixosModules.home-manager
  ];

  # Host-specific LAN identity and trusted clients for self-hosted services.
  my.network.containerIngress = {
    hostIPv4 = "192.168.0.100";
    trustedClientIPv4 = [
      "192.168.0.100"
      "192.168.0.110"
    ];
  };

  home-manager = {
    extraSpecialArgs = { inherit inputs; };
    useGlobalPkgs = true;
    useUserPackages = true;
    users.nergal = import ../../modules/home-manager/default.nix;
  };
}
