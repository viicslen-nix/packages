{
  lib,
  fetchurl,
  appimageTools,
}: let
  pname = "flectar-mail";
  version = "0.1.0-beta.1";

  src = fetchurl {
    url = "https://github.com/flectar/mail/releases/download/v${version}/flectar-mail-${version}-linux-x64.AppImage";
    hash = "sha256-SCx+sa8u2YYX3Nbhkm/qkdrypp/6XhaeZLCkWQegH48=";
  };

  appimageContents = appimageTools.extract {inherit pname version src;};
in
  appimageTools.wrapType2 {
    inherit pname version src;

    extraInstallCommands = ''
      install -m 444 -D ${appimageContents}/com.flectar.mail.desktop -t $out/share/applications
      cp -r ${appimageContents}/usr/share/icons $out/share
    '';

    meta = {
      description = "Native, fast email client";
      homepage = "https://flectar.com/mail/";
      license = lib.licenses.agpl3Only;
      mainProgram = "flectar-mail";
      platforms = ["x86_64-linux"];
      sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
    };
  }
