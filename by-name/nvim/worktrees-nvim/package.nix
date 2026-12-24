{pkgs}:
with pkgs;
  vimUtils.buildVimPlugin {
    pname = "worktrees.nvim";
    version = "0-unstable-2026-12-14";

    src = fetchFromGitHub {
      owner = "Juksuu";
      repo = "worktrees.nvim";
      rev = "6ab5668739f4c0b664b88c4d0b85b0efbac4165f";
      sha256 = "sha256-7oH2mLRXlMUTLIAWkFIVFtdlssp9HcM2+voNLbpoFh4=";
    };

    buildInputs = with vimPlugins; [
      plenary-nvim
      telescope-nvim
    ];
  }
