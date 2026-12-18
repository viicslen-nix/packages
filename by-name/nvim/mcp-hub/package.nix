{
  lib,
  pkgs,
  fetchFromGitHub,
}:
# MCPHub CLI tool (npm package)
# Note: mcphub-nvim plugin comes from the flake input, not built here
pkgs.buildNpmPackage rec {
  pname = "mcp-hub";
  version = "5.1.0";

  src = fetchFromGitHub {
    owner = "ravitemer";
    repo = "mcp-hub";
    rev = "v${version}";
    sha256 = "sha256-YfGvWx/SGmfJMTYB28Edk2Wm+hQtOMRDo3vpL9H9f18=";
  };

  npmDepsHash = "sha256-8LTgnKKgEQWUhYjOp8lUxY973z/oPTar2BpURxE+1vA=";

  meta = with lib; {
    description = "MCP Hub CLI tool";
    homepage = "https://github.com/ravitemer/mcp-hub";
    license = licenses.mit;
    maintainers = [];
  };
}
