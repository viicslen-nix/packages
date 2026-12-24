{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  ...
}: let
  # Upstream's own manifest, verbatim: `just bump pi-roam` replaces the file.
  manifest = lib.importJSON ./manifest.json;
  inherit (manifest) pieces;

  systems = {
    x86_64-linux = "linux-x64";
    aarch64-linux = "linux-arm64";
  };
  sys = systems.${stdenv.hostPlatform.system} or (throw "pi-roam: unsupported platform ${stdenv.hostPlatform.system}");

  fetchPiece = piece:
    fetchurl {
      url = "https://dl.earendil.com/pi-roam/stable/files/${piece.file}";
      inherit (piece) sha256;
    };

  nodeSrc = fetchPiece pieces.node.${sys};
  # shortcut: only this host's pi-env daemon, so enrolling a remote machine of another system fails; add its piece then.
  piEnvSrc = fetchPiece pieces.piEnv.${sys};
in
  stdenv.mkDerivation {
    pname = "pi-roam";
    version = manifest.piEnv;

    src = fetchPiece pieces.pi-roam;

    sourceRoot = ".";

    nativeBuildInputs = [autoPatchelfHook];
    buildInputs = [stdenv.cc.cc.lib];

    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;

    # Same layout as the official installer: the build finds Node (and esbuild in it) and pi-env through these two links.
    installPhase = ''
      runHook preInstall

      root=$out/lib/pi-roam
      mkdir -p $root/build $root/node $root/pi-env
      cp -a bin node_modules $root/build/
      tar -xzf ${nodeSrc} -C $root/node
      tar -xzf ${piEnvSrc} -C $root/pi-env
      ln -s ../node $root/build/node
      ln -s ../pi-env $root/build/pi-env

      mkdir -p $out/bin
      ln -s $root/build/bin/pi-roam $out/bin/pi-roam
      install -Dm644 node_modules/@earendil-works/pi-roam/src/web/public/icons/icon-512.png \
        $out/share/icons/hicolor/512x512/apps/pi-roam.png

      runHook postInstall
    '';

    meta = {
      description = "Pi Roam, Earendil's shared agent workspace served to the browser";
      homepage = "https://pi.dev/roam";
      license = lib.licenses.unfree;
      mainProgram = "pi-roam";
      platforms = builtins.attrNames systems;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode lib.sourceTypes.binaryBytecode];
    };
  }
