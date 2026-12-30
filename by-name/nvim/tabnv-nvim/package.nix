{pkgs}:
with pkgs;
  vimUtils.buildVimPlugin {
    pname = "tabnv.nvim";
    version = "0-unstable-2026-12-28";

    src = fetchFromGitHub {
      owner = "thiru";
      repo = "tabnv.nvim";
      rev = "05d5bb41e976b2e97f52db24679730ec42a91df3";
      sha256 = "sha256-X6k3lr190EXGwCa5HIDIE+AXvt+Tz6ojDDHGlgYHu3Q=";
    };
  }
