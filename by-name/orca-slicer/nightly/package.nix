{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  makeDesktopItem,
  makeWrapper,
  orca-slicer,
}: let
  version = "2.6.0-unstable-2026-12-31";

  src = fetchFromGitHub {
    owner = "OrcaSlicer";
    repo = "OrcaSlicer";
    rev = "35f76e8fac8180470821b9c4d5a494cd0f9e411c";
    hash = "sha256-VtXMYPbTIpHrpoLs+LfR29SfaVPMuica6P2h0v+ZBTo=";
  };

  # Header-only; keep at the version in upstream's deps/AsyncMqtt.
  asyncMqtt = fetchFromGitHub {
    owner = "redboltz";
    repo = "async_mqtt";
    tag = "10.3.1";
    hash = "sha256-6+76UbPGHOCxcFs37TVOgIdvpE1nbsfO8W0DDfnOZdc=";
  };

  unwrapped = orca-slicer.overrideAttrs (old: {
    inherit version src;

    # Its GUI_App.cpp hunk no longer applies; postPatch drops the startup check instead.
    patches = lib.filter (p: !lib.hasSuffix "configurable-update-check.patch" (toString p)) old.patches;

    postPatch =
      old.postPatch
      + ''
        substituteInPlace src/slic3r/GUI/GUI_App.cpp \
          --replace-fail '                this->check_new_version_sf();' ""

        # The keyring entry ignores --datadir, so a shared name shares the login with stable.
        substituteInPlace src/slic3r/Utils/OrcaCloudServiceAgent.cpp \
          --replace-fail '"OrcaSlicer/Auth"' '"OrcaSlicer-nightly/Auth"'
      '';

    cmakeFlags = old.cmakeFlags ++ [(lib.cmakeFeature "ASYNC_MQTT_INCLUDE_DIR" "${asyncMqtt}/include")];

    # nixpkgs deletes both, which stable installs and this version does not.
    postInstall = "mkdir -p $out/include $out/lib\n" + old.postInstall;

    passthru =
      old.passthru
      // {
        slvs = old.passthru.slvs.overrideAttrs (slvs: {
          postPatch =
            slvs.postPatch
            + ''
              cp ${src}/deps/SLVS/arenautil.cpp libslvs/platform/
            '';
        });
      };
  });

  bin = "orca-slicer-nightly";

  # No mimeTypes: model files and orcaslicer:// links stay with the stable app.
  desktopItem = makeDesktopItem {
    name = bin;
    desktopName = "OrcaSlicer (Nightly)";
    genericName = "3D Printing Software";
    exec = "${bin} %F";
    icon = "${unwrapped}/share/OrcaSlicer/images/OrcaSlicer_192px.png";
    categories = ["Graphics" "3DGraphics" "Engineering"];
    startupWMClass = bin;
  };
in
  # Only renamed files, so it installs beside a stable orca-slicer.
  stdenvNoCC.mkDerivation {
    pname = bin;
    inherit version src;

    dontUnpack = true;
    nativeBuildInputs = [makeWrapper];

    installPhase = ''
      runHook preInstall

      makeWrapper ${unwrapped}/bin/orca-slicer $out/bin/${bin} \
        --argv0 "$out/bin/${bin}" \
        --add-flags '--datadir "''${XDG_CONFIG_HOME:-$HOME/.config}/OrcaSlicer-nightly"'
      install -Dm444 ${desktopItem}/share/applications/${bin}.desktop -t $out/share/applications

      runHook postInstall
    '';

    passthru = {inherit unwrapped;};

    meta =
      removeAttrs orca-slicer.meta ["changelog" "position"]
      // {
        description = "OrcaSlicer built from upstream's main branch, installed beside the stable release";
        mainProgram = bin;
        platforms = ["x86_64-linux"];
      };
  }
