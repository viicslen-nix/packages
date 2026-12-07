{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cmake,
  python3,
  dbus,
  udev,
  libxkbcommon,
  fontconfig,
  wayland,
  libGL,
  vulkan-loader,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  libxcb,
  pdfium,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "flectar-mail";
  version = "0.1.0-beta.1";

  src = fetchFromGitHub {
    owner = "flectar";
    repo = "mail";
    tag = "v${finalAttrs.version}";
    hash = "sha256-MFLPo4pgiLPs6rQ9RgD4sv4P9Px3Qzj4il2KmTD44L0=";
  };

  cargoHash = "sha256-PmuCdB2f721HQaC95X486pB5d1vUCfASYyWEbO+CwPw=";

  nativeBuildInputs = [pkg-config cmake python3];
  buildInputs = [dbus udev libxkbcommon fontconfig wayland];

  cargoBuildFlags = ["--bin" "flectar-mail"];

  # The app crate alone peaks near 15 GB; parallel crates would stack on top.
  env.CARGO_BUILD_JOBS = "1";

  # The suite drives the GUI and is as heavy to compile as the app itself.
  doCheck = false;

  postInstall = ''
    python3 scripts/stage-linux-metadata.py --flatpak stage
    install -Dm644 -t $out/share/applications stage/usr/share/applications/com.flectar.mail.desktop
    install -Dm644 -t $out/share/metainfo stage/usr/share/metainfo/com.flectar.mail.metainfo.xml
    install -Dm644 resources/app-icon/flectar-mail-masked-512.png $out/share/icons/hicolor/512x512/apps/com.flectar.mail.png
    install -Dm644 resources/app-icon/flectar-mail-masked.svg $out/share/icons/hicolor/scalable/apps/com.flectar.mail.svg

    # The app looks for PDFium in ../lib/flectar-mail next to its executable.
    mkdir -p $out/lib/flectar-mail
    ln -s ${pdfium}/lib/libpdfium.so $out/lib/flectar-mail/libpdfium.so
  '';

  # winit, wgpu and fontique dlopen these at runtime.
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath [
      wayland
      libxkbcommon
      libGL
      vulkan-loader
      fontconfig
      libx11
      libxcursor
      libxi
      libxrandr
      libxcb
    ]} $out/bin/flectar-mail
  '';

  passthru.updateScript = nix-update-script {};

  meta = {
    description = "Native email client built with Rust, Slint and Blitz";
    homepage = "https://flectar.com/mail/";
    changelog = "https://github.com/flectar/mail/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Only;
    mainProgram = "flectar-mail";
    platforms = ["x86_64-linux"];
  };
})
