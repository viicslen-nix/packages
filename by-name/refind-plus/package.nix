{
  lib,
  stdenvNoCC,
  fetchzip,
}:
stdenvNoCC.mkDerivation (finalAttrs: let
  # 0.14.2.AF -> 001402-AF, the release asset's naming
  parts = lib.splitString "." finalAttrs.version;
  base = lib.concatMapStrings (lib.fixedWidthString 2 "0") (lib.take 3 parts);
in {
  pname = "refind-plus";
  version = "0.14.2.AF";

  src = fetchzip {
    url = "https://github.com/dakanji/RefindPlus/releases/download/v${finalAttrs.version}/x64-RefindPlus_${base}-${lib.last parts}.zip";
    hash = "sha256-+qcIOO67ZrvN/OXoK/teP7HL6wltYiro8vTesNcg6rM=";
  };

  # drivers get rEFInd's <fs>_x64.efi names so they overwrite its copies on the ESP
  installPhase = ''
    runHook preInstall
    install -Dm644 x64_RefindPlus_REL.efi $out/share/refind-plus/RefindPlus_x64.efi
    for f in OtherBinaries/Drivers/x64_*.efi; do
      n=''${f##*/x64_}
      install -Dm644 "$f" "$out/share/refind-plus/drivers_x64/''${n%.efi}_x64.efi"
    done
    runHook postInstall
  '';

  meta = {
    description = "Maintained fork of the rEFInd boot manager";
    homepage = "https://github.com/dakanji/RefindPlus";
    license = lib.licenses.gpl3Plus;
    platforms = ["x86_64-linux"];
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
})
