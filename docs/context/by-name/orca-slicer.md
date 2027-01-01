# CONTEXT

## `nightly`

nixpkgs' `orca-slicer`, rebuilt from a commit on upstream's `main`. It exists
for the MCP server built into 2.6, which no release has yet. Once nixpkgs ships
2.6, drop the package.

**Why not the nightly AppImage.** Upstream replaces it at the same URL on every
commit, so a pinned hash stops matching within hours and the next rebuild that
has to refetch it fails.

**Installs beside stable.** `unwrapped` is the compiled app under upstream's
names. The outer derivation exposes only `orca-slicer-nightly` and its launcher,
so a wrapper change does not recompile. What keeps the two apart:

- `--datadir` points at `$XDG_CONFIG_HOME/OrcaSlicer-nightly`, so a dev build
  never migrates the stable profiles.
- The keyring entry for the Orca Cloud login is a constant that ignores
  `--datadir`, so it is patched to a name of its own.
- `--argv0` gives it its own single-instance lock and window class.
- The launcher declares no MIME types, so models and `orcaslicer://` links
  still open in stable.

**Update check.** 2.6 downloads a new build in the background at startup.
nixpkgs' patch for that no longer applies to `GUI_App.cpp`, so it is filtered
out and `postPatch` removes the startup call. Help > Check for Updates remains.

**MCP server.** Off by default; `--mcp` or Preferences turns it on, on
`127.0.0.1:13619`. `orca-slicer-nightly --mcp-stdio` is the stdio bridge, and
starts the app when none is running. It starts the inner binary directly, so that
window's app id is `.orca-slicer-wrapped` and it does not match the launcher.

**Bumping is manual.** `main` moves several times a day and each move is a full
C++ compile that can also break an override here, so the `manual-bump` file
keeps `just update` away. Run `just bump orca-slicer.nightly`, preferably to a
commit whose "Build all" run passed, then compare upstream's `deps/` for a new
dependency or a changed `async_mqtt` version.
