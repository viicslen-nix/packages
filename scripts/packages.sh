#!/usr/bin/env bash
#
# Package maintenance for this subflake.
#
# Backs the `just packages / outdated / bump / bump-outdated / bump-all`
# recipes (aliased from the root repo); run it directly the same way:
#
#   ./scripts/packages.sh list
#   ./scripts/packages.sh outdated
#   ./scripts/packages.sh bump coderabbit --version 0.4.5
#
# An attr is a package's path under by-name/ with slashes turned into dots
# (`t3code.nightly`, `superset.cli`, bare `coderabbit`).
#
# A package directory may hold a `nix-update-args` file, one argument per
# line, that `bump` passes before any given on the command line.
# A `manual-bump` file keeps `bump-outdated` away from the package.
set -euo pipefail

# the subflake root, wherever it is checked out
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ -t 1 && -z ${NO_COLOR-} ]]; then
    B=$'\e[1m' D=$'\e[2m' R=$'\e[31m' G=$'\e[32m' Y=$'\e[33m' N=$'\e[0m'
else
    B='' D='' R='' G='' Y='' N=''
fi
logdir=${XDG_CACHE_HOME:-$HOME/.cache}/nix-packages/bump

# by-name/<dir>/package.nix -> <dir>; by-name/<dir>/<name>.nix -> <dir>/<name>
attr_of() {
    local f=$1 d=${1%/*} a
    if [[ -f $d/package.nix ]]; then
        a=${d#by-name/}
    else
        a=${f#by-name/}
        a=${a%.nix}
    fi
    echo "${a//\//.}"
}

# attr_of, reversed
file_of() {
    local path=by-name/${1//.//}
    if [[ -f $path/package.nix ]]; then echo "$path/package.nix"; else echo "$path.nix"; fi
}

# first `<name> = "…"` in a package file
field() { sed -n "s/.*\b$1 = \"\([^\"]*\)\".*/\1/p" "$2" | head -1; }

current_version() {
    local manifest=${1%/*}/manifest.json
    if [[ -f $manifest ]]; then jq -r .piEnv "$manifest"; else field version "$1"; fi
}

# every package file, one per attr (a dir with package.nix owns the whole dir)
package_files() {
    local f d
    while read -r f; do
        d=${f%/*}
        if [[ $f == */package.nix || ! -f $d/package.nix ]]; then echo "$f"; fi
    done < <(find by-name -name '*.nix' "$@" | sort)
}

list() {
    local f
    while read -r f; do attr_of "$f"; done < <(package_files)
}

# Newest version of a package with no git forge behind it, or nothing. Each
# upstream publishes its own "what's current" endpoint; dispatch on the src.
latest_other() {
    local f=$1 attr=$2 name
    case $attr in
        vivaldi-*)
            vivaldi_latest "${attr#vivaldi-}"
            return
            ;;
        blacksmith)
            blacksmith_latest "$f"
            return
            ;;
        pi-roam)
            pi_roam_manifest | jq -r .piEnv
            return
            ;;
    esac
    name=$(sed -n 's|.*registry\.npmjs\.org/\(.*\)/-/.*|\1|p' "$f" | head -1)
    if [[ -n $name ]]; then
        curl -fsSL "https://registry.npmjs.org/$name/latest" | jq -r '.version // empty'
    elif grep -q fetchPypi "$f"; then
        name=$(sed -n 's/.*pname = "\([^"]*\)".*/\1/p' "$f" | head -1)
        curl -fsSL "https://pypi.org/pypi/$name/json" | jq -r '.info.version // empty'
    elif grep -q 'cli\.coderabbit\.ai' "$f"; then
        # ponytail: matched by host; generalise only if a second vendor CDN turns up
        curl -fsSL https://cli.coderabbit.ai/releases/latest/VERSION | tr -d '[:space:]'
    elif grep -q 'betterbird\.eu' "$f"; then
        # upstream deletes superseded tarballs, so a stale pin 404s rather than just aging
        curl -fsIL -o /dev/null -w '%{url_effective}' 'https://www.betterbird.eu/downloads/get.php?os=linux&lang=en-US&version=release' |
            sed -n 's|.*/betterbird-\(.*\)\.en-US\.linux-x86_64\.tar\.xz$|\1|p'
    fi
}

# Read-only: no file edits — feed the results to `bump <attr>`
outdated() {
    local f attr owner repo current rev tag prefix channel latest mark other=()
    printf '%-24s %-14s %-14s\n' ATTR CURRENT LATEST
    while read -r f; do
        attr=$(attr_of "$f")

        owner=$(field owner "$f")
        repo=$(field repo "$f")
        if [[ -z $owner || -z $repo ]]; then
            read -r owner repo < <(sed -n 's|.*github\.com/\([^/"]*\)/\([^/"]*\)/releases/download.*|\1 \2|p' "$f" | head -1) || true
        fi
        current=$(current_version "$f")
        rev=''

        if [[ $attr == t3code.nightly ]]; then
            latest=$(nightly_or_stable "$owner/$repo") || latest='?'
        elif [[ $current == *-unstable-* ]]; then
            if read -r rev latest < <(newest_commit "$owner/$repo"); then
                latest=${current%-unstable-*}-unstable-$latest
            else
                latest='?'
            fi
        elif [[ -z $owner || -z $repo ]]; then
            latest=$(latest_other "$f" "$attr") || latest=''
            if [[ -z $latest ]]; then
                other+=("$attr")
                continue
            fi
        else
            # tag template -> release-tag prefix ("cli-v${version}" -> "cli-v"); ignore pinned revs
            tag=$(sed -n -e 's|.*releases/download/\([^/]*\)/.*|\1|p' -e 's/.*\(rev\|tag\) = "\([^"]*\)".*/\2/p' "$f" | head -1)
            if [[ $tag =~ ^[0-9a-f]{40}$ ]]; then tag=''; fi
            prefix=${tag%%[0-9$]*}
            # a version pinned to a prerelease channel (1.2.3-nightly.…) only tracks that channel
            channel=$(sed -n 's/^[0-9.]*-\(alpha\|beta\|canary\|nightly\|preview\|rc\)\..*/\1/p' <<<"$current")

            # newest tag with that prefix followed by a digit; stable preferred, prerelease as fallback
            latest=$(gh api "repos/$owner/$repo/releases?per_page=50" --jq "
        (\"$prefix\") as \$p
        | (\"$channel\") as \$ch
        | [.[] | select(.tag_name | startswith(\$p)) | select(.tag_name[(\$p | length):] | test(\"^[0-9]\"))
          | select(\$ch == \"\" or (.tag_name | contains(\"-\" + \$ch + \".\")))] as \$c
        | (([\$c[] | select(.prerelease == false)] | .[0]) // \$c[0]).tag_name // \"-\"" 2>/dev/null) || latest='?'
            latest=${latest#"$prefix"}
        fi

        # only flag a real forward move (upstream's newest stable can be behind a pinned prerelease);
        # sort -V ranks 1.2.3 below 1.2.3-nightly.*, so a release beating its own prerelease is checked apart
        mark=''
        if [[ $latest != "$current" && $latest != - && $latest != '?' ]] &&
            [[ $latest == "${current%%-*}" || $(printf '%s\n%s\n' "$current" "$latest" | sort -V | tail -1) == "$latest" ]]; then
            mark='  <- update'
        fi
        # a rev pin is behind whenever the branch moved, even within the same day
        if [[ -n $rev ]] && ! grep -q "$rev" "$f"; then mark='  <- update'; fi
        if [[ -n $mark && -e ${f%/*}/manual-bump ]]; then mark='  (manual bump)'; fi
        printf '%-24s %-14s %-14s%s\n' "$attr" "$current" "$latest" "$mark"
    done < <(package_files ! -path 'by-name/scripts/*')
    # ponytail: '-' means the repo publishes no matching release (tagless)
    [[ ${#other[@]} -eq 0 ]] || printf 'no upstream resolver: %s\n' "${other[*]}"
}

# Newest build of a vivaldi channel, from Vivaldi's apt index (it lists both
# channels, unsorted). No git forge for nix-update to read a version off.
vivaldi_latest() {
    curl -fsSL https://repo.vivaldi.com/stable/deb/dists/stable/main/binary-amd64/Packages |
        awk -v p="vivaldi-$1" '$1=="Package:"{c=$2} $1=="Version:" && c==p {sub(/-[0-9]+$/,"",$2); print $2}' |
        sort -V | tail -1
}

# "<sha> <date>" of the default branch's newest commit, or its newest up to a given day
newest_commit() {
    gh api "repos/$1/commits?per_page=1${2:+&until=$2T23:59:59Z}" \
        --jq '.[0] | select(.sha) | "\(.sha) \(.commit.committer.date[:10])"' 2>/dev/null
}

# Move a `<base>-unstable-<date>` package to a newer commit. nix-update's own
# `--version branch` would replace the base version, so it only refreshes the hash.
bump_rev() {
    local attr=$1 file=$2 version=$3 old rev date='' backup
    shift 3
    old=$(field version "$file")
    [[ -z $version ]] || date=${version##*-unstable-}
    read -r rev date < <(newest_commit "$(field owner "$file")/$(field repo "$file")" "$date") ||
        { echo "$attr: no commit found" >&2 && return 1; }
    version=${version:-$old}
    version=${version%-unstable-*}-unstable-$date
    backup=$(mktemp)
    cp "$file" "$backup"
    sed -i "s/version = \"$old\"/version = \"$version\"/; s/rev = \"[0-9a-f]\{40\}\"/rev = \"$rev\"/" "$file"
    # a new rev beside the old hash still builds, from the old source
    if ! nix run nixpkgs#nix-update -- --flake "$attr" --version skip "$@"; then
        cat "$backup" >"$file"
        rm -f "$backup"
        return 1
    fi
    rm -f "$backup"
}

blacksmith_url=https://clireleases.blacksmith.sh/cli

# hex sha256 of a release (`latest` or `v<x.y.z>`) for amd64 or arm64
blacksmith_sum() {
    curl -fsSL "$blacksmith_url/$1/linux/$2/blacksmith.sha256" | grep -oE '^[0-9a-f]{64}'
}

# Upstream names no current version, only a `latest` channel: once its checksum
# leaves the pinned release's, read the version out of the binary.
blacksmith_latest() {
    local current latest pinned
    current=$(field version "$1")
    latest=$(blacksmith_sum latest amd64) || return
    pinned=$(blacksmith_sum "v$current" amd64) || pinned=''
    if [[ $latest == "$pinned" ]]; then
        echo "$current"
    else
        curl -fsSL "$blacksmith_url/latest/linux/amd64/blacksmith" |
            grep -aoE 'main\.version=[0-9]+(\.[0-9]+)+' | sort -u | sed 's/.*=//'
    fi
}

bump_blacksmith() {
    local file=$1 version=$2 arch sum hash edits=()
    [[ -n $version ]] || version=$(blacksmith_latest "$file")
    [[ $version =~ ^[0-9.]+$ ]] || { echo "blacksmith: no version found" >&2 && return 1; }
    for arch in amd64 arm64; do
        sum=$(blacksmith_sum "v$version" "$arch") || { echo "blacksmith: no $arch checksum for $version" >&2 && return 1; }
        hash=$(nix hash convert --hash-algo sha256 --to sri "$sum") || return
        edits+=(-e "\\|/linux/$arch/|{n;s|hash = \"[^\"]*\"|hash = \"$hash\"|}")
    done
    sed -i -e "s/version = \"[^\"]*\"/version = \"$version\"/" "${edits[@]}" "$file"
}

pi_roam_manifest() {
    curl -fsSL https://dl.earendil.com/pi-roam/stable/manifest.json | jq -e 'select(.format == 2)'
}

# package.nix reads everything from the manifest; upstream only serves its current build
bump_pi_roam() {
    local dir=${1%/*} version=$2 manifest
    manifest=$(pi_roam_manifest) || { echo "pi-roam: no manifest in the known format" >&2 && return 1; }
    if [[ -n $version && $version != "$(jq -r .piEnv <<<"$manifest")" ]]; then
        echo "pi-roam: upstream no longer serves $version" >&2
        return 1
    fi
    printf '%s\n' "$manifest" >"$dir/manifest.json"
}

# Newest of a repo's v<x.y.z>-nightly.* and v<x.y.z> releases: the stable one only
# when published after the last nightly and not behind its base version. nix-update
# can't pick this itself: it ranks 1.2.3 below 1.2.3-nightly.*, as nix does.
nightly_or_stable() {
    gh api "repos/$1/releases?per_page=50" --jq '
    [.[] | select(.tag_name | test("^v[0-9]+\\.[0-9]+\\.[0-9]+(-nightly\\.[0-9]+\\.[0-9]+)?$"))] as $r
    | ([$r[] | select(.tag_name | contains("-nightly."))] | max_by(.published_at)) as $n
    | ([$r[] | select(.prerelease == false and (.tag_name | contains("-") | not))] | max_by(.published_at)) as $s
    | def base: .tag_name[1:] | split("-")[0] | split(".") | map(tonumber);
      (if $s != null and ($n == null or ($s.published_at > $n.published_at and ($s | base) >= ($n | base)))
       then $s else $n end).tag_name[1:] // "-"'
}

# True when both tags carry the same pnpm-lock.yaml and pnpm-workspace.yaml blobs
same_pnpm_lock() {
    local repo=$1 from=$2 to=$3 f a b
    for f in pnpm-lock.yaml pnpm-workspace.yaml; do
        a=$(gh api "repos/$repo/contents/$f?ref=v$from" --jq .sha 2>/dev/null) || return 1
        b=$(gh api "repos/$repo/contents/$f?ref=v$to" --jq .sha 2>/dev/null) || return 1
        [[ -n $a && $a == "$b" ]] || return 1
    done
}

# Bump a package nix-update can't move by version. `--commit` is handled here:
# with `--version skip` nix-update would open an editor for the message.
bump_custom() {
    local attr=$1 file=$2 version='' commit='' old new rest=()
    shift 2
    while [[ $# -gt 0 ]]; do
        case $1 in
            --version) version=$2 && shift ;;
            --commit) commit=1 ;;
            *) rest+=("$1") ;;
        esac
        shift
    done
    old=$(current_version "$file")
    case $attr in
        blacksmith | pi-roam)
            [[ ${#rest[@]} -eq 0 ]] || { echo "$attr: unsupported arguments: ${rest[*]}" >&2 && return 2; }
            "bump_${attr//-/_}" "$file" "$version" || return
            ;;
        *) bump_rev "$attr" "$file" "$version" ${rest[@]+"${rest[@]}"} || return ;;
    esac
    new=$(current_version "$file")
    [[ $old == "$new" ]] || echo "Update $old -> $new in $file"
    [[ $file != */package.nix ]] || file=${file%/*}
    if [[ -n $commit ]] && ! git diff --quiet HEAD -- "$file"; then
        git commit -m "$attr: $old -> $new" -- "$file"
    fi
}

bump() {
    local attr=$1 file
    shift
    file=$(file_of "$attr")
    if [[ $attr == blacksmith || $attr == pi-roam || $(field version "$file") == *-unstable-* ]] &&
        [[ ! " $* " =~ " --version "(skip|branch) ]]; then
        bump_custom "$attr" "$file" "$@"
        return
    fi
    local args=() argsfile="by-name/${attr//.//}/nix-update-args"
    if [[ -f $argsfile ]]; then mapfile -t args < <(grep -v '^$' "$argsfile"); fi
    # checked against the caller's args only: nix-update-args carries its own --version
    if [[ $attr == t3code.nightly && ! " $* " =~ " --version " ]]; then
        local version
        version=$(nightly_or_stable pingdotgg/t3code)
        [[ $version != - ]] || { echo "t3code.nightly: no matching release" >&2 && return 1; }
        args+=(--version "$version")
    fi
    args+=("$@")
    if [[ $attr == t3code.nightly ]]; then
        local i current target=''
        for ((i = 0; i < ${#args[@]} - 1; i++)); do [[ ${args[i]} != --version ]] || target=${args[i + 1]}; done
        current=$(sed -n 's/.*version = "\([^"]*\)".*/\1/p' by-name/t3code/nightly/package.nix | head -1)
        # the pnpmDeps refetch is ~350 MB; an unchanged lockfile keeps its hash
        if same_pnpm_lock pingdotgg/t3code "$current" "$target"; then
            echo "t3code.nightly: pnpm lockfile unchanged since $current, keeping the pnpmDeps hash"
            args+=(--src-only)
        fi
    fi
    if [[ $attr == vivaldi-* && ! " ${args[*]-} " =~ " --version " ]]; then
        args+=(--version "$(vivaldi_latest "${attr#vivaldi-}")")
    fi
    local dir=by-name/${attr//.//}
    [[ ! -f $dir/package-lock.json ]] || args+=(--src-only)
    # on the wrapper, version/src resolve into nixpkgs' thunderbird wrapper and the hash is never touched
    local target=$attr
    [[ $attr != betterbird ]] || target=betterbird.unwrapped
    # callers run bump under ||, which disables errexit in here
    nix run nixpkgs#nix-update -- --flake "$target" ${args[@]+"${args[@]}"} || return
    [[ ! -f $dir/package-lock.json ]] || npm_lock "$dir"
}

# The error out of a bump log: nix-update's exception message plus the telling
# lines of the nix stderr it quotes, else the log's tail
failure_summary() {
    local err
    err=$(grep -E '^[A-Za-z_.]+(Error|Exception): ' "$1" | tail -1 | sed 's/^[^:]*: //') || true
    if [[ -z $err ]]; then
        grep -v '^[[:space:]]*$' "$1" | tail -n 5 || true
        return
    fi
    echo "$err"
    sed -n '/^--- nix stderr/,$p' "$1" | grep -E 'error|FAILED' | grep -v '^[[:space:]>]*Warning:' |
        sed 's/^[[:space:]]*>\{0,1\}[[:space:]]*//' | awk '!seen[$0]++' | tail -n 4 || true
}

# bump with its output kept in a per-attr log: one status line, and the error on failure
bump_quiet() {
    local attr=$1 log rc start=$SECONDS change
    shift
    mkdir -p "$logdir"
    log=$logdir/$attr.log
    [[ ! -t 1 ]] || printf '  %s•%s %s' "$Y" "$N" "$attr"
    bump "$attr" "$@" >"$log" 2>&1 && rc=0 || rc=$?
    [[ ! -t 1 ]] || printf '\r\e[K'
    change=$(sed -n 's/^Update \(.*\) -> \([^ ]*\) in .*/\1 → \2/p' "$log" | head -1)
    if ((rc == 0)); then
        printf '  %s✓%s %-24s %s %s%ds%s\n' "$G" "$N" "$attr" "${change:-no version change}" "$D" $((SECONDS - start)) "$N"
    else
        printf '  %s✗%s %-24s %s\n' "$R" "$N" "$attr" "$change"
        failure_summary "$log" | sed "s|^|      $D|; s|\$|$N|"
        printf '      %slog: %s%s\n' "$D" "$log" "$N"
    fi
    return "$rc"
}

# report the tally after a batch of bump_quiet
bump_summary() {
    local ok=$1 label=$2
    shift 2
    if [[ $# -eq 0 ]]; then
        printf '%s%d bumped%s\n' "$G" "$ok" "$N"
    else
        printf '%s%d bumped%s, %s%d %s:%s %s\n' "$G" "$ok" "$N" "$R" "$#" "$label" "$N" "$*"
    fi
}

# A registry tarball ships no lockfile: regenerate the one a package dir keeps
# from the package.json its postPatch builds, then the npmDepsHash that matches it
npm_lock() {
    local dir=$1 name version url tmp hash
    name=$(sed -n 's|.*registry\.npmjs\.org/\(.*\)/-/.*|\1|p' "$dir/package.nix" | head -1)
    version=$(sed -n 's/.*version = "\([^"]*\)".*/\1/p' "$dir/package.nix" | head -1)
    url=$(curl -fsSL "https://registry.npmjs.org/$name/$version" | jq -r .dist.tarball) || return
    tmp=$(mktemp -d)
    curl -fsSL "$url" | tar -xz -C "$tmp" package/package.json &&
        nix shell nixpkgs#nodejs -c sh -c '
      cd "$1" && node "$2" &&
      npm install --package-lock-only --ignore-scripts --legacy-peer-deps' \
            _ "$tmp/package" "$PWD/builders/strip-package-json.js" &&
        cp "$tmp/package/package-lock.json" "$dir/package-lock.json" || { rm -rf "$tmp" && return 1; }
    rm -rf "$tmp"
    hash=$(nix run nixpkgs#prefetch-npm-deps -- "$dir/package-lock.json")
    [[ $hash == sha256-* ]] || { echo "$dir: prefetch-npm-deps gave '$hash'" >&2 && return 1; }
    sed -i "s|npmDepsHash = [^;]*;|npmDepsHash = \"$hash\";|" "$dir/package.nix"
    echo "$dir: regenerated package-lock.json, npmDepsHash $hash"
}

# Bump every package `outdated` reports as behind, to that exact version.
# Leading attr arguments restrict it to those; the rest go to nix-update.
bump_outdated() {
    local rows attr latest only=() failed=()
    while [[ $# -gt 0 && $1 != -* ]]; do only+=("$1") && shift; done
    mapfile -t rows < <(outdated | awk -v only=" ${only[*]-} " \
        '/<- update/ && (only == "  " || index(only, " " $1 " ")) {print $1, $3}')
    if [[ ${#rows[@]} -eq 0 ]]; then
        echo 'everything up to date'
        return 0
    fi
    printf '%sBumping %d package(s)%s\n' "$B" "${#rows[@]}" "$N"
    for row in "${rows[@]}"; do
        read -r attr latest <<<"$row"
        bump_quiet "$attr" --version "$latest" "$@" || failed+=("$attr")
    done
    bump_summary $((${#rows[@]} - ${#failed[@]})) failed ${failed[@]+"${failed[@]}"}
}

# Try every package carrying a src hash; print the ones nix-update can't resolve
bump_all() {
    local f attr n=0 skipped=()
    while read -r f; do
        grep -qE '(hash|sha256|sha512) = "' "$f" || [[ -f ${f%/*}/manifest.json ]] || continue
        attr=$(attr_of "$f")
        n=$((n + 1))
        bump_quiet "$attr" "$@" || skipped+=("$attr")
    done < <(package_files)
    # ponytail: no auto-retry with --version skip; run `bump <attr> --version <x>` for these
    bump_summary $((n - ${#skipped[@]})) skipped ${skipped[@]+"${skipped[@]}"}
}

cmd=${1:-list}
shift || true
case $cmd in
    list) list ;;
    outdated) outdated ;;
    vivaldi-latest) vivaldi_latest "$@" ;;
    bump) bump_quiet "$@" ;;
    bump-outdated) bump_outdated "$@" ;;
    bump-all) bump_all "$@" ;;
    *)
        echo "usage: ${0##*/} {list|outdated|bump <attr> [args]|bump-outdated|bump-all|vivaldi-latest <channel>}" >&2
        exit 2
        ;;
esac
