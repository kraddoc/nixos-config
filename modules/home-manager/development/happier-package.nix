{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  nodejs,
  stdenv,
  zlib,
  openssl,
}:

let
  version = "0.2.29";
in
stdenvNoCC.mkDerivation {
  pname = "happier-cli";
  inherit version;

  src = fetchurl {
    url = "https://github.com/happier-dev/happier/releases/download/cli-v${version}/happier-v${version}-linux-x64.tar.gz";
    hash = "sha256-O+08NlDBGhwd35jPepVrT1HkgyI91rj1nXxX/bUYZoY=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    zlib
    openssl
  ];

  # The upstream archive includes optional musl builds alongside the glibc
  # binaries. They are not used on NixOS; allow their musl SONAME to remain
  # unresolved while autoPatchelf patches the native glibc dependencies.
  autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ];

  dontBuild = true;
  dontStrip = true;

  unpackPhase = ''
    runHook preUnpack
    mkdir -p source
    tar -xzf "$src" -C source
    cd source
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/libexec/happier" "$out/bin"
    cp -a . "$out/libexec/happier/"

    launcher="$(find "$out/libexec/happier" -type f -path '*/bin/happier' -print -quit)"
    if [ -z "$launcher" ]; then
      launcher="$(find "$out/libexec/happier" -type f -name happier.mjs -print -quit)"
    fi
    if [ -z "$launcher" ]; then
      launcher="$(find "$out/libexec/happier" -type f -name happier -print -quit)"
    fi
    if [ -z "$launcher" ]; then
      echo "Could not locate the Happier CLI launcher in the upstream release archive" >&2
      exit 1
    fi

    chmod u+x "$launcher"
    if [[ "$launcher" == *.mjs ]]; then
      makeWrapper "${nodejs}/bin/node" "$out/bin/happier" \
        --add-flags "$launcher" \
        --prefix PATH : "${lib.makeBinPath [ nodejs ]}"
    else
      makeWrapper "$launcher" "$out/bin/happier" \
        --prefix PATH : "${lib.makeBinPath [ nodejs ]}"
    fi

    mcp_launcher="$(find "$out/libexec/happier" -type f -name happier-mcp.mjs -print -quit)"
    if [ -n "$mcp_launcher" ]; then
      makeWrapper "${nodejs}/bin/node" "$out/bin/happier-mcp" \
        --add-flags "$mcp_launcher" \
        --prefix PATH : "${lib.makeBinPath [ nodejs ]}"
    fi

    runHook postInstall
  '';

  meta = {
    description = "Local-first multi-agent coding session manager";
    homepage = "https://github.com/happier-dev/happier";
    license = lib.licenses.mit;
    mainProgram = "happier";
    platforms = [ "x86_64-linux" ];
  };
}
