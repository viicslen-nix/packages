{
  lib,
  buildNpmPackage,
  fetchurl,
  nodejs,
  git,
  nix-update-script,
}:
buildNpmPackage (finalAttrs: {
  pname = "laravel-cloud-cli";
  version = "0.8.19";

  src = fetchurl {
    url = "https://registry.npmjs.org/@laravel/cloud-cli/-/cloud-cli-${finalAttrs.version}.tgz";
    hash = "sha256-DQOWjBf7ovhcPrvZY14jpn9R0CJ7ttnrWPcKla0cvlE=";
  };

  # The registry tarball ships no lockfile; `just bump laravel.cloud-cli`
  # regenerates package-lock.json and npmDepsHash from the same stripped package.json.
  postPatch = ''
    ${lib.getExe nodejs} ${../../../builders/strip-package-json.js}
    cp ${./package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-4jxnFIxwdAMfXwKFQBwplR1KmfRZ4g43NdTyQe8ii3U=";

  dontNpmBuild = true;
  npmFlags = ["--omit=dev" "--legacy-peer-deps"];

  makeWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [git]}"
    # Nix owns the binary; oclif would otherwise nag to `npm install -g`
    "--set CLOUD_SKIP_NEW_VERSION_CHECK 1"
  ];

  passthru.updateScript = nix-update-script {};

  meta = {
    description = "Deploy and manage Laravel Cloud applications from the command line";
    homepage = "https://github.com/laravel/cloud-cli";
    changelog = "https://github.com/laravel/cloud-cli/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "cloud";
    platforms = lib.platforms.unix;
    sourceProvenance = [lib.sourceTypes.binaryBytecode];
  };
})
