{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  ...
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "diffbandit";
  version = "0.3.0";

  # Prebuilt: the upstream repo has no Cargo.lock to build from.
  src = fetchurl {
    url = "https://github.com/CoreyKaylor/diffbandit/releases/download/v${finalAttrs.version}/diffbandit-v${finalAttrs.version}-x86_64-unknown-linux-gnu.tar.gz";
    hash = "sha256-RV79XeeSurBOiI3KdovlmULmNeQY1TrfA8YsNV11tzg=";
  };

  nativeBuildInputs = [autoPatchelfHook];
  buildInputs = [stdenv.cc.cc.lib];

  installPhase = ''
    runHook preInstall
    install -Dm755 diffbandit $out/bin/diffbandit
    ln -s diffbandit $out/bin/git-diffbandit
    runHook postInstall
  '';

  meta = {
    description = "Terminal diff, 3-way merge and Git/Jujutsu workbench with IntelliJ-style diffs";
    homepage = "https://github.com/CoreyKaylor/diffbandit";
    license = lib.licenses.asl20;
    mainProgram = "diffbandit";
    platforms = ["x86_64-linux"];
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
})
