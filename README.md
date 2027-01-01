<div align="center">

# 📦 packages

**Local packages for viicslen's NixOS config, with upstream-tracking bump tooling.**

[![NixOS unstable](https://img.shields.io/badge/nixpkgs-unstable-5277C3?style=flat-square&logo=nixos&logoColor=white)](https://nixos.org)
[![x86_64-linux](https://img.shields.io/badge/system-x86__64--linux-555?style=flat-square)](#)
[![treefmt](https://img.shields.io/badge/fmt-treefmt--nix-7EBAE4?style=flat-square)](https://github.com/numtide/treefmt-nix)

</div>

Packages that nixpkgs lacks or lags on. Every `.nix` file under
[`by-name/`](by-name) is a package; nothing is registered by hand. There is no
binary cache, so each one builds from source after a bump.

## Use it

```bash
nix build github:viicslen-nix/packages#superset.cli
```

The attr is the path under `by-name/` with `/` as `.`. A directory with a
`package.nix` is one package; otherwise each `<name>.nix` is its own.

## What's in it

| Group | Packages |
| --- | --- |
| **Browsers & mail** | `vivaldi-stable`, `vivaldi-snapshot`, `awesome-vivaldi` (mods), `betterbird`, `flectar-mail.{app-image,native}` |
| **AI & agents** | `ccstatusline`, `coderabbit`, `open-code-review`, `openwiki`, `openwork`, `github.{copilot-cli,copilot-desktop}`, `t3code.{app-image,nightly}`, `superset.{cli,desktop}`, `python.{browser-harness,cdp-use,fetch-use,jev-ultrafast,mempalace,orcaslicer-mcp}` |
| **PHP & Laravel** | `laravel.{cli,cloud-cli,lsp}`, `php.{phpantom-lsp,pun}` |
| **Neovim** | `nvim.{laravel-nvim,mcp-hub,neotest-pest,tabnv-nvim,worktrees-nvim}`, used by the nixvim subflake |
| **Dev tools** | `blacksmith`, `diffbandit`, `iris`, `kubernetes.krr` |
| **3D printing** | `orca-slicer.nightly` |
| **System** | `refind-plus`, `pixelflasher`, `app-images.{responsively,vial}`, `scripts.{git-carve-submodule,system-install,system-upgrade}` |

`just packages` prints the current set.

## Use it as a flake input

```nix
{
  inputs.packages = {
    url = "github:viicslen-nix/packages";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

The nixos root re-exports them as its own `packages.<system>.*`; modules reach
them as `pkgs.inputs.packages.*`.

## Bumping

| Recipe | Does |
| --- | --- |
| `just outdated` | Compare each package with upstream; read-only |
| `just bump <attr> [--version <x>\|skip]` | `nix-update` one package |
| `just bump-outdated` | Bump everything `outdated` flags |
| `just bump-all` | Try every package; list the ones that can't resolve |

Each bump prints one line; the full log is in
`${XDG_CACHE_HOME:-~/.cache}/nix-packages/bump/<attr>.log`.

<details>
<summary><b>Adding or bumping a package</b></summary>

- `git add` a new file: the flake is read through git.
- Write `tag = "v${version}"`, never a literal rev, or nix-update moves
  `version` and keeps the old source. The exception is a package pinned to a
  commit: give it a `<base>-unstable-<date>` version and `bump` moves the rev
  to the default branch's newest commit.
- Keep `version` and `src` in the package's own file: nix-update edits the
  file where `src` is defined (the Vivaldi channels, over
  [`builders/vivaldi.nix`](builders/vivaldi.nix)).
- Upstreams other than GitHub, GitLab, PyPI, npm and crates.io need
  `--version <x>`. Per-package flags go in a `nix-update-args` file, one per
  line. Multi-platform `fetchurl` needs a second pass with `--system aarch64-linux`.
- An empty `manual-bump` file in a package's directory keeps `bump-outdated`
  away from it; `outdated` still shows the newer version.
- A `package-lock.json` beside an npm package is generated; `bump`
  regenerates it and `npmDepsHash`.

</details>

## Working on it

```bash
nix fmt          # deadnix, statix, alejandra, shfmt
nix flake check  # formatting + statix
```

Recipes live in the [`Justfile`](Justfile), backed by
[`scripts/packages.sh`](scripts/packages.sh). [`docs/context/`](docs/context)
explains the non-obvious builds (Vivaldi's codecs, the T3 Code nightly).
