{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "open-code-review";
  version = "1.14.15";

  src = fetchFromGitHub {
    owner = "alibaba";
    repo = "open-code-review";
    tag = "v${finalAttrs.version}";
    hash = "sha256-wULUnmSo0bwm/K+P94Ah9NK6itKpDYGwERYUSYBLEDA=";
  };

  vendorHash = "sha256-u5X+xLh4TGZgn2ZgyMqXZcdquNPxvV7+zpU+RseyR/w=";

  subPackages = ["cmd/opencodereview"];

  # Upstream keeps everything in ~/.opencodereview; split it across XDG config/data/state.
  postPatch = ''
    cp ${./xdg.go} internal/ocrhome/xdg.go
    substituteInPlace cmd/opencodereview/config_cmd.go internal/telemetry/config.go internal/config/rules/system_rules.go \
      --replace-fail 'ocrhome.Dir()' 'ocrhome.ConfigDir()'
    substituteInPlace internal/chatgptauth/store.go \
      --replace-fail 'ocrhome.Dir()' 'ocrhome.DataDir()'
    substituteInPlace internal/session/{delete,list,persist,resume,raw_writer}.go internal/viewer/store.go \
      --replace-fail 'ocrhome.Dir()' 'ocrhome.StateDir()'
  '';

  # the suite pins ~/.opencodereview paths and needs git fixtures
  doCheck = false;

  ldflags = [
    "-s"
    "-w"
    "-X main.Version=v${finalAttrs.version}"
  ];

  postInstall = ''
    ln -s $out/bin/opencodereview $out/bin/ocr
  '';

  passthru.updateScript = nix-update-script {};

  meta = {
    description = "LLM code review CLI with line-level comments and built-in rulesets";
    homepage = "https://open-codereview.ai";
    changelog = "https://github.com/alibaba/open-code-review/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    mainProgram = "ocr";
  };
})
