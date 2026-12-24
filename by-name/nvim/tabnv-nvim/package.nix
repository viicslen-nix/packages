{pkgs}:
with pkgs;
  vimUtils.buildVimPlugin {
    pname = "tabnv.nvim";
    version = "0-unstable-2026-12-23";

    src = fetchFromGitHub {
      owner = "thiru";
      repo = "tabnv.nvim";
      rev = "e74c118efa4196db675f0a8ccfccfd3c0d4926b9";
      sha256 = "sha256-Kqx76N0kdFldNLjF4Q0/AHQ39pEZBNDZSsmo2Rqc8Ns=";
    };
  }
