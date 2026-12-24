{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  rsync,
  ...
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "blacksmith";
  version = "0.7.242";

  src = fetchurl (
    if stdenvNoCC.hostPlatform.isLinux && stdenvNoCC.hostPlatform.isx86_64
    then {
      url = "https://clireleases.blacksmith.sh/cli/v${finalAttrs.version}/linux/amd64/blacksmith";
      hash = "sha256-zbhZJ0NU5eQfWEunbf7ySFWLPdXkdsw8ZWU57EF2Osg=";
    }
    else if stdenvNoCC.hostPlatform.isLinux && stdenvNoCC.hostPlatform.isAarch64
    then {
      url = "https://clireleases.blacksmith.sh/cli/v${finalAttrs.version}/linux/arm64/blacksmith";
      hash = "sha256-aLpXrwxL0SeNn7LBintvEgjdGxxWMIMIdxmu0h3f3KE=";
    }
    else throw "Unsupported platform: ${stdenvNoCC.hostPlatform.system}"
  );

  dontUnpack = true;

  nativeBuildInputs = [makeWrapper];

  # Self-update would try to overwrite the store path; testbox sync shells out to rsync.
  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/blacksmith
    wrapProgram $out/bin/blacksmith \
      --set BLACKSMITH_DISABLE_AUTO_UPDATE 1 \
      --suffix PATH : ${lib.makeBinPath [rsync]}
    runHook postInstall
  '';

  meta = {
    description = "Blacksmith CLI: CI logs, job metrics, caches, sticky disks and testboxes";
    homepage = "https://docs.blacksmith.sh/blacksmith-cli/overview";
    license = lib.licenses.unfree;
    mainProgram = "blacksmith";
    platforms = ["x86_64-linux" "aarch64-linux"];
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
})
