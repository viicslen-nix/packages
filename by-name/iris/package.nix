{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "iris";
  version = "0.8.3";

  src = fetchFromGitHub {
    owner = "versenilvis";
    repo = "iris";
    tag = "v${finalAttrs.version}";
    hash = "sha256-XzFcEpR1epvWu7Bjp3bKIftNuX+MXDRCzVZbjb5JqwM=";
  };

  subPackages = ["cmd/iris"];

  proxyVendor = true;
  vendorHash = "sha256-J0d0QWF5tQvxXTVZv6hjNTlWabCswO7vAyiloYO4xLY=";

  # the suite shells out to bash/zsh/fish and pokes at $HOME
  doCheck = false;

  ldflags = ["-s" "-w"];

  passthru.updateScript = nix-update-script {};

  meta = {
    description = "Context-aware CLI autocomplete overlay that renders inline in any TTY";
    homepage = "https://github.com/versenilvis/iris";
    changelog = "https://github.com/versenilvis/iris/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.bsd0;
    mainProgram = "iris";
    platforms = lib.platforms.unix;
  };
})
