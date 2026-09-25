{ config, pkgs, ... }:

{
  imports = [
    inputs.helium-flake.homeModules.default
  ];

  programs.helium = {
    enable = true;

    policies = {
      "BrowserSignin" = 0;                                    # Disable browser signin
      "PasswordManagerEnabled" = false;                        # Disable password manager
      "SyncDisabled" = true;                                  # Disable sync
      "HomepageLocation" = "https://nixos.org";             # Set homepage
      "DefaultSearchProviderEnabled" = true;
      "DefaultSearchProviderSearchURL" = "https://search.nixos.org/?q={searchTerms}";
      "ExtensionInstallForcelist" = [                          # Pre-install extensions
        "cjpalhdlnbpafiamejdnhcphjbkeiagm"                   # uBlock Origin
      ];
    };
  };
}
