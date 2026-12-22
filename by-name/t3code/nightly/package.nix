{
  lib,
  makeDesktopItem,
  llm-agents,
  llm-agents-pkgs,
  # Named after llm-agents' wrapper argument: the t3code home-manager module `.override`s it.
  t3code-unwrapped ? null,
}: let
  version = "0.1.18-nightly.20261222.6627";

  # Toolchain from llm-agents' nixpkgs, not ours: hosts override our nixpkgs, and the pnpmDeps hash depends on pnpm.
  pnpm = llm-agents-pkgs.pnpm_12;
  stable = llm-agents.t3code.unwrapped.override {
    nodejs_24 = llm-agents-pkgs.nodejs_26;
    # Upstream `overrideAttrs` pnpm_11 onto an 11.x npm tarball; that src breaks the Rust-built pnpm 12, so ignore it.
    pnpm_11 = pnpm // {overrideAttrs = _: pnpm;};
  };

  replaceOrThrow = what: from: to: s: let
    out = lib.replaceStrings [from] [to] s;
  in
    if out == s
    then throw "t3code.nightly: anchor for ${what} not found in llm-agents' t3code; the override needs updating"
    else out;

  src = stable.src.override {
    owner = "pingdotgg";
    repo = "t3code";
    tag = "v${version}";
    hash = "sha256-3rX/53eMjf0gzb/YWj7NizG2AU32+9U5X6tcQMNizWg=";
  };

  # A changed Cargo.lock surfaces as a cargo-vendor hash mismatch; set `cargoHash` here then.
  resourceMonitor = stable.passthru.resourceMonitor.overrideAttrs {
    inherit version src;
    cargoHash = "sha256-QartZALjE2BxgfKcV3CJjtG6oSNE/Vcbz2ESx1UrRbk=";
  };

  # Upstream's pnpm 12.26 lock records the override-resolved specifier; pnpm 12.9 rejects it against `catalog:`.
  lockFix = ''
    substituteInPlace apps/server/package.json \
      --replace-fail '"undici": "catalog:"' '"undici": "8.12.4"'
  '';

  cli = "t3-nightly";
  app = "t3code-desktop-nightly";
  icon = "t3code-nightly";

  desktopItem = makeDesktopItem {
    name = "t3code-nightly";
    desktopName = "T3 Code (Nightly)";
    comment = "Control surface for coding agents";
    exec = "${app} %U";
    inherit icon;
    categories = ["Development"];
    startupWMClass = "t3code";
  };

  nightly = stable.overrideAttrs (old: {
    inherit version src;

    patches =
      (old.patches or [])
      ++ [
        ./draft-picker-sidebar-filter.patch
        ./sidebar-project-checkboxes.patch
        ./hidden-projects.patch
        ./load-balance-often-offline.patch
      ];

    # Without --force pnpm fetches host-platform optional deps only (1.3 GB -> 344 MB); the hash is per-system.
    pnpmDeps =
      (old.pnpmDeps.override {
        inherit version src;
        postPatch = lockFix;
        hash = "sha256-psXpSYbsh0AZYAd7WX7khlUVskOa0+6SiSV3mvrN1A8=";
      }).overrideAttrs (o: {
        installPhase = replaceOrThrow "fetchPnpmDeps' --force" ''"--force"'' "" o.installPhase;
      });

    postPatch =
      (old.postPatch or "")
      + lockFix
      + ''
        substituteInPlace apps/desktop/src/app/DesktopUserData.ts \
          --replace-fail 'current: "t3code-v2"' 'current: "t3code-nightly"'
      '';

    preBuild =
      replaceOrThrow "the release version" "update-release-package-versions.ts ${old.version}"
      "update-release-package-versions.ts ${version}"
      old.preBuild;

    installPhase =
      replaceOrThrow "the resource monitor" "${old.passthru.resourceMonitor}" "${resourceMonitor}"
      old.installPhase;

    postInstall =
      (old.postInstall or "")
      + ''
        chmod u+w "$desktop/share/applications"
        rm "$desktop/share/applications/t3code.desktop"
        install -Dm444 ${desktopItem}/share/applications/t3code-nightly.desktop -t "$desktop/share/applications"

        mv "$desktop/share/icons/t3code.png" "$desktop/share/icons/${icon}.png"
        mv "$desktop/share/icons/hicolor/scalable/apps/t3code.svg" "$desktop/share/icons/hicolor/scalable/apps/${icon}.svg"

        (
          cd "$out/share"
          sed -e 's/\b_t3/_t3_nightly/g' -e 's/^complete -F _t3_nightly t3$/complete -F _t3_nightly ${cli}/' \
            bash-completion/completions/t3.bash > bash-completion/completions/${cli}.bash
          sed -e 's/\b_t3/_t3_nightly/g' -e 's/^#compdef t3$/#compdef ${cli}/' -e 's/compdef _t3_nightly t3$/compdef _t3_nightly ${cli}/' \
            zsh/site-functions/_t3 > zsh/site-functions/_${cli}
          sed -e 's/^complete -c t3 /complete -c ${cli} /' \
            fish/vendor_completions.d/t3.fish > fish/vendor_completions.d/${cli}.fish
          rm bash-completion/completions/t3.bash zsh/site-functions/_t3 fish/vendor_completions.d/t3.fish
          grep -q '^complete -F _t3_nightly ${cli}$' bash-completion/completions/${cli}.bash
          grep -q '^#compdef ${cli}$' zsh/site-functions/_${cli}
          grep -q '^complete -c ${cli} ' fish/vendor_completions.d/${cli}.fish
        )
      '';

    # Both walk every node_modules file one process at a time (~75s) for a handful of ELFs.
    dontStrip = true;
    dontCheckForBrokenSymlinks = true;

    passthru = old.passthru // {inherit resourceMonitor;};

    meta = old.meta // {changelog = "https://github.com/pingdotgg/t3code/releases/tag/v${version}";};
  });

  wrapped = llm-agents.t3code.override {
    t3code-unwrapped =
      if t3code-unwrapped == null
      then nightly
      else t3code-unwrapped;
  };
in
  # Renamed so it installs beside a stable t3code; the module reads these names back.
  wrapped.overrideAttrs (old: {
    postInstall =
      (old.postInstall or "")
      + ''
        mv "$out/bin/t3" "$out/bin/${cli}"
        mv "$desktop/bin/t3code-desktop" "$desktop/bin/${app}"
      '';

    passthru =
      old.passthru
      // {
        cliProgram = cli;
        desktopProgram = app;
        iconName = icon;
      };

    meta = old.meta // {mainProgram = cli;};
  })
