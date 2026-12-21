# CONTEXT

## Why it is the installer's pieces, not an npm build

Pi Roam ships no forge release. `https://pi.dev/roam/install.sh` reads
`https://dl.earendil.com/pi-roam/stable/manifest.json` and fetches three
tarballs: the platform-independent build (`pi-roam-<build>.tar.gz`, a full
`node_modules`), a Node with esbuild beside it, and the static `pi-env` daemon.
The package lays them out as the installer does (`build/node` and
`build/pi-env` links next to the build), because the build finds esbuild
(`@esbuild/<sys>/bin/esbuild -> ../../../../node/bin/esbuild`) and pi-env
(`@earendil-works/pi-env/bin -> ../../../pi-env`) only through those
relative links.

The bundled Node is kept (patched with `autoPatchelfHook`) because the build
refuses any Node older than its `MINIMUM_NODE` (26.15.1 at 1.10.0), and
nixpkgs was at 26.14.0.

## Bumping

nix-update cannot: there is no forge and the Node file name carries a hash
suffix. Read the manifest, then copy `build`, the three file names and their
`sha256` into `package.nix` (the manifest's hashes are hex, which `fetchurl`
takes as `sha256`). Upstream drops superseded builds, so a stale pin 404s.

Only the host's own pi-env is fetched; the installer fetches every system's,
which Pi Roam uses to put its daemon on a remote machine of another system.
