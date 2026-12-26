{ lib, pkgs, ... }:

let
  version = "1.32.0";

  desktopFile = builtins.toFile "meitou-launcher.desktop" ''
    [Desktop Entry]
    Name=Meitou Launcher
    Comment=Launcher and mod manager for Kenshi
    Exec=meitou-launcher %U
    TryExec=meitou-launcher
    Icon=meitou-launcher
    Terminal=false
    Type=Application
    Categories=Game;
    StartupWMClass=MeitouLauncher
  '';

  meitouLauncher = pkgs.appimageTools.wrapType2 (finalAttrs: {
    pname = "meitou-launcher";
    inherit version;

    src = pkgs.fetchurl {
      url = "https://github.com/VlcekM/MeitouClient/releases/download/launcher-v${version}/MeitouLauncher-linux-x64.AppImage";
      hash = "sha256-E6k+EbPcvMfYSpgd+0k6LOT2FsG/FEHle4RoonitDlE=";
    };

    # The AppImage is wrapped in the Nix store, so the upstream APPIMAGE-based
    # self-updater and self-managed desktop integration are not used. Updates
    # are made by bumping this version and its hash in the Nix expression.
    extraPkgs = pkgs: [
      pkgs.icu
    ];

    extraInstallCommands = ''
      install -Dm444 ${finalAttrs.contents}/.DirIcon \
        $out/share/icons/hicolor/64x64/apps/meitou-launcher.png

      install -Dm444 ${desktopFile} \
        $out/share/applications/meitou-launcher.desktop
    '';

    meta = {
      description = "Launcher and mod manager for Kenshi";
      homepage = "https://github.com/VlcekM/MeitouClient";
      mainProgram = "meitou-launcher";
      platforms = [ "x86_64-linux" ];
      sourceProvenance = with lib.sourceTypes; [
        binaryNativeCode
      ];
    };
  });
in
{
  home.packages = [ meitouLauncher ];
}
