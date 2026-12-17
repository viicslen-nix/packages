{
  lib,
  pkgs,
  fetchFromGitHub,
}:
# MCPHub CLI tool (npm package)
# Note: mcphub-nvim plugin comes from the flake input, not built here
pkgs.buildNpmPackage rec {
  pname = "mcp-hub";
  version = "5.0.0";

  src = fetchFromGitHub {
    owner = "ravitemer";
    repo = "mcp-hub";
    rev = "v${version}";
    sha256 = "sha256-ICq43HO9BdjM1KFFvFy6s34TbRylZegn0scf8YIIHFs=";
  };

  npmDepsHash = "sha256-3ysQDhYfnRhb52aVDFyMG89XJMpV7ED5apd9RN4fdrg=";

  meta = with lib; {
    description = "MCP Hub CLI tool";
    homepage = "https://github.com/ravitemer/mcp-hub";
    license = licenses.mit;
    maintainers = [];
  };
}
