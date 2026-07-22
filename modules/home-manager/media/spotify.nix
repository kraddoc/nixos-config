{ config, pkgs, inputs, ... }:

{
  imports = [
    inputs.spicetify-nix.homeManagerModules.default
  ];

  programs.spicetify =
    let
      spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      enable = true;
      enabledExtensions = with spicePkgs.extensions; [
        adblock
        fullAppDisplay
        shuffle # shuffle+ (special characters are sanitized out of extension names)
        aiBandBlocker
      ];
      enabledSnippets = with spicePkgs.snippets; [
        pointer
      ];
      theme = spicePkgs.themes.text;
    };
}
