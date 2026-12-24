{
  lib,
  python3Packages,
  fetchFromGitHub,
}:
python3Packages.buildPythonApplication rec {
  pname = "orcaslicer-mcp";
  version = "0.1.33";
  pyproject = true;

  # GitHub, not PyPI: the sdist leaves out skills/, which passthru.skill exposes.
  src = fetchFromGitHub {
    owner = "MaxEllis";
    repo = "orcaslicer-mcp";
    tag = "v${version}";
    hash = "sha256-oJCmZDrsqwVyYN6r5N6BD4wRcVztmll2RcOS8jXbXEI=";
  };

  build-system = [python3Packages.hatchling];

  dependencies = with python3Packages; [
    mcp
    anyio
    httpx
    websockets
  ];

  pythonImportsCheck = ["orcaslicer_mcp"];
  doCheck = false;

  passthru.skill = "${src}/skills/orcaslicer-mcp";

  meta = with lib; {
    description = "MCP server that drives a running OrcaSlicer: settings, presets, slicing and slice analysis";
    homepage = "https://github.com/MaxEllis/orcaslicer-mcp";
    changelog = "https://github.com/MaxEllis/orcaslicer-mcp/blob/v${version}/CHANGELOG.md";
    license = licenses.agpl3Only;
    maintainers = [];
    mainProgram = "orcaslicer-mcp";
  };
}
