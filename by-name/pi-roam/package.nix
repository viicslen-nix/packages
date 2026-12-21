{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  ...
}: let
  build = "202612211633";
  piEnvVersion = "1.10.0-build.${build}";
  dl = "https://dl.earendil.com/pi-roam/stable/files";

  # Node and pi-env file names come from the channel's manifest.json; the node ones carry a hash suffix.
  systems = {
    x86_64-linux = {
      name = "linux-x64";
      node = {
        file = "node-v26.15.1-esbuild-0.28.2-linux-x64-atomic-5d56a4356945d72d0279f4c3.tar.gz";
        sha256 = "5d56a4356945d72d0279f4c3639103a393dd7d19750bddb0033239e29a54c8bf";
      };
      piEnv = "e2b0001a9c69326fdc62dcfbbf41bd8147928091185263be1d7495d945791b5b";
    };
    aarch64-linux = {
      name = "linux-arm64";
      node = {
        file = "node-v26.15.1-esbuild-0.28.2-linux-arm64-atomic-8af50749802af8f85daf9e88.tar.gz";
        sha256 = "8af50749802af8f85daf9e88fdbd0e219e5ea1ceb3421cddac8eb9a8c5c0a277";
      };
      piEnv = "3765ea2b809c84727bfda0be1ffa6889f84796537063ed48994096a83bbd596d";
    };
  };
  sys = systems.${stdenv.hostPlatform.system} or (throw "pi-roam: unsupported platform ${stdenv.hostPlatform.system}");

  nodeSrc = fetchurl {
    url = "${dl}/${sys.node.file}";
    inherit (sys.node) sha256;
  };
  # shortcut: only this host's pi-env daemon, so enrolling a remote machine of another system fails; add its piece then.
  piEnvSrc = fetchurl {
    url = "${dl}/pi-env-${piEnvVersion}-${sys.name}.tar.gz";
    sha256 = sys.piEnv;
  };
in
  stdenv.mkDerivation {
    pname = "pi-roam";
    version = piEnvVersion;

    src = fetchurl {
      url = "${dl}/pi-roam-${build}.tar.gz";
      sha256 = "2cdf2cf46eb96694ec51419f9534ada349438ea649ede76ee091a9e57dd31c22";
    };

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
