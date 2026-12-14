{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}: let
  targets = {
    x86_64-linux = {
      triple = "x86_64-unknown-linux-gnu";
      hash = "sha256-0MOlJqQJ4uB4wSom8djfJYvUpZ0126C9CbYxGbgNHmA=";
    };
    aarch64-linux = {
      triple = "aarch64-unknown-linux-gnu";
      hash = "sha256-lwIzmgum1VSOeksZ2x4pp10n2nA5MrozWdyF3Lyc9qo=";
    };
  };
  target = targets.${stdenv.hostPlatform.system} or (throw "Unsupported platform: ${stdenv.hostPlatform.system}");
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "laravel-cli";
    version = "0.5.5";

    src = fetchurl {
      url = "https://github.com/laravel/cli-releases/releases/download/v${finalAttrs.version}/laravel-cli-${target.triple}.tar.xz";
      inherit (target) hash;
    };

    nativeBuildInputs = [autoPatchelfHook];
    buildInputs = [stdenv.cc.cc.lib];

    installPhase = ''
      runHook preInstall
      install -Dm755 laravel $out/bin/laravel
      runHook postInstall
    '';

    meta = {
      description = "Create Laravel applications in PHP, Rust or Go and run their console commands";
      homepage = "https://github.com/laravel/cli-releases";
      changelog = "https://github.com/laravel/cli-releases/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.mit;
      mainProgram = "laravel";
      platforms = builtins.attrNames targets;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  })
