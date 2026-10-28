{ config, pkgs, inputs, lib, ... }:

let
  modernGlassSrc = inputs.modern-glass;
  srcContents    = builtins.readDir modernGlassSrc;

  # One derivation per top-level .lua file so nixpkgs' mpv wrapper
  # can pass each via --script=<scriptName>.
  luaFiles = builtins.filter
    (n: srcContents.${n} == "regular" && builtins.match ".*\\.lua" n != null)
    (builtins.attrNames srcContents);

  mkScript = file: pkgs.stdenv.mkDerivation {
    pname   = "mpv-script-${lib.removeSuffix ".lua" file}";
    version = "unstable";
    src     = modernGlassSrc;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/share/mpv/scripts
      cp ${file} $out/share/mpv/scripts/
      runHook postInstall
    '';

    passthru.scriptName = file;

    meta = with lib; {
      description = "ModernGlass mpv script: ${file}";
      homepage    = "https://github.com/Demetter/ModernGlass";
      license     = licenses.gpl3;
      platforms   = platforms.all;
    };
  };

  modernGlassScripts = map mkScript luaFiles;

  # Fonts bundled with ModernGlass (mpv/libass will look in ~/.config/mpv/fonts/).
  fontFiles =
    if srcContents ? fonts && srcContents.fonts == "directory" then
      builtins.filter
        (n: builtins.match ".*\\.(ttf|otf|TTF|OTF)" n != null)
        (builtins.attrNames (builtins.readDir "${modernGlassSrc}/fonts"))
    else [];

  modernGlassFonts = builtins.listToAttrs (map (f: {
    name  = "mpv/fonts/${f}";
    value.source = "${modernGlassSrc}/fonts/${f}";
  }) fontFiles);
in
{
  programs.mpv = {
    enable = true;

    package = pkgs.mpv.override {
      mpv-unwrapped = pkgs.mpv-unwrapped.override {
        waylandSupport    = true;
        x11Support        = false;
        pipewireSupport   = true;
        pulseSupport      = false;
        vaapiSupport      = true;
        vdpauSupport      = false;
        vulkanSupport     = true;
        bluraySupport     = true;
        cddaSupport       = false;
        dvdnavSupport     = false;
        openalSupport     = false;
        sdl2Support       = true;
        javascriptSupport = false;
        archiveSupport    = false;
        zimgSupport       = false;
      };

      scripts =
        modernGlassScripts
        ++ (with pkgs.mpvScripts; [
          sponsorblock-minimal
          autoload
          autodeint
          visualizer
        ]);
    };

    config = {
      profile       = "high-quality";
      ytdl-format   = "bestvideo+bestaudio";

      hwdec   = "vaapi";
      gpu-api = "vulkan";
      vo      = "gpu-next";

      ontop                    = false;
      save-position-on-quit    = false;

      # CRITICAL: keep mpv's built-in OSC from fighting ModernGlass
      osc = "no";
      watch-later-options-remove="sub-pos";

      # Video
      video-sync    = "display-resample";
      interpolation = true;
      tscale        = "oversample";

      # Audio
      audio-device  = "auto";
      audio-channels = "stereo";
      volume        = 100;
      volume-max    = 150;
      alang         = "jp,ja-JP,jpn,en,eng,en-US,ru,rus";

      # Subtitles
      sub-auto       = "fuzzy";
      sub-file-paths = "ass:srt:sub:Sub:Subs:Subtitles:subs:subtitles:ENG";
      slang          = "en,eng,ru,rus";

      # Screenshots
      screenshot-format    = "png";
      screenshot-template  = "%f-%wH.%wM.%wS-#%#00n";
      screenshot-directory = "${config.xdg.userDirs.extraConfig.SCREENSHOTS}/mpv";

      # OSD / interface
      osd-level     = 1;
      osd-duration  = 2000;
      osd-font-size = 24;

      # Window
      keepaspect-window = true;
      keep-open         = "always";
      border            = true;
      title             = "\${filename} - mpv";

      # ModernGlass opts (forwarded to modernz.conf)
      script-opts = "osc-title=\${filename},modernz-glass_opacity=20,modernz-panel_max_width=1400,modernz-seekbarfg_color=#0A84FF";
    };

    profiles = {
      "extension.webm" = { loop-file = "inf"; };
      "extension.gif"  = { loop-file = "inf"; };
    };
  };

  # Install bundled fonts so mpv/libass can find them for the OSD.
  xdg.configFile = modernGlassFonts;
}
