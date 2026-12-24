{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
stdenvNoCC.mkDerivation {
  pname = "awesome-vivaldi";
  version = "0-unstable-2026-12-21";

  # the repo is ~750M of docs, themes and reverse-engineering dumps; take the modpack only
  src = fetchFromGitHub {
    owner = "PaRr0tBoY";
    repo = "Awesome-Vivaldi";
    rev = "6ae859680e58fb74acb5fa22d72639ccd24455fd";
    hash = "sha256-7Pn5nxNPOQ66vgFfs8pLZ6Fpl2iVpd+PDsidIKddeXg=";
    sparseCheckout = [
      "Vivaldi8.0Stable/CSS"
      "Vivaldi8.0Stable/Javascripts"
      "Vivaldi8.0Stable/Import.css"
      "injectMods.js"
    ];
  };

  dontBuild = true;

  # Mirrors what install.sh deploys into <vivaldi>/resources/vivaldi: the loader
  # at the root, mods under user_mods/, and Import.css flattened (upstream writes
  # its @import paths relative to the repo, not to the deployed css directory).
  installPhase = ''
    runHook preInstall

    mkdir -p $out/user_mods/css $out/user_mods/js
    cp injectMods.js $out/injectMods.js
    cp Vivaldi8.0Stable/CSS/*.css $out/user_mods/css/
    cp Vivaldi8.0Stable/Javascripts/*.js $out/user_mods/js/
    sed 's|@import "CSS/|@import "|g' Vivaldi8.0Stable/Import.css >$out/user_mods/css/Import.css

    runHook postInstall
  '';

  meta = {
    description = "Vivaldi modpack: CSS/JS mods plus the loader that window.html pulls in";
    homepage = "https://github.com/PaRr0tBoY/Awesome-Vivaldi";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}
