#!/bin/bash
#
# collect-sources.sh - downloads the source code of every LGPL component that Lumière's
# Libmpv.framework contains, in the exact version MPVKit 1.0.0 built, and writes SHA-256 sums.
#
# The archives are attached to the fork's release (1.0.0-lumiere.3) as the source offer for the
# LGPL components. Together with the build scripts and patches in this repository's tag and in
# the dependency build repositories (mpvkit/*-build, see SOURCES.md), they are the recipe for
# the bundled libraries. Permissive components are listed in SOURCES.md with their upstream
# source; they are not downloaded here.
#
# Each archive is downloaded once; a failed download is reported and the script goes on with the
# next one, then exits non-zero. Nothing is retried.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/../../.." && pwd)"

usage() {
    cat <<EOF
Usage: $(basename "$0") [--out <dir>]

Downloads the LGPL components' source archives into <dir> (default: dist/sources in this
repository) and writes <dir>/SHA256SUMS.

Options:
  --out <dir>   Output directory (created if missing; existing archives are replaced).
  -h, --help    Show this help.
EOF
}

OUT_DIR="$REPO_DIR/dist/sources"

while [ $# -gt 0 ]; do
    case "$1" in
        --out)
            [ $# -ge 2 ] || { echo "error: --out needs a directory" >&2; exit 1; }
            OUT_DIR="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "error: unknown argument: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

FAILED=()

# Downloads <url> to <file> in the output directory.
fetch() {
    local file="$1" url="$2"
    echo "==> $file"
    if ! curl -fsSL -o "$OUT_DIR/$file.part" "$url"; then
        rm -f "$OUT_DIR/$file.part"
        echo "    failed: $url" >&2
        FAILED+=("$file")
        return 0
    fi
    mv "$OUT_DIR/$file.part" "$OUT_DIR/$file"
}

# Clones <url> at <tag> with its submodules (as MPVKit's build does) and packs the working tree,
# without .git, as <file> (a .tar.xz) whose top folder is <prefix>.
fetch_git() {
    local file="$1" url="$2" tag="$3" prefix="$4"
    echo "==> $file"
    local work
    work="$(mktemp -d)"
    if ! git -c advice.detachedHead=false clone --quiet --recursive --depth 1 --shallow-submodules \
        --branch "$tag" "$url" "$work/$prefix"; then
        rm -rf "$work"
        echo "    failed: $url ($tag)" >&2
        FAILED+=("$file")
        return 0
    fi
    find "$work/$prefix" -name .git -prune -exec rm -rf {} +
    COPYFILE_DISABLE=1 tar -C "$work" -cJf "$OUT_DIR/$file" "$prefix"
    rm -rf "$work"
}

# mpv 0.41.0 (LGPL-2.1-or-later with -Dgpl=false) and the patches MPVKit and Lumière apply to it.
fetch mpv-0.41.0.tar.gz "https://github.com/mpv-player/mpv/archive/refs/tags/v0.41.0.tar.gz"
echo "==> mpv-0.41.0-patches.tar.gz"
git -C "$REPO_DIR" archive --format=tar.gz --prefix=mpv-0.41.0-patches/ HEAD:Sources/BuildScripts/patch/libmpv \
    > "$OUT_DIR/mpv-0.41.0-patches.tar.gz"

# FFmpeg n8.1.2 (LGPL-3.0-or-later with --enable-version3). MPVKit applies no patch files to
# FFmpeg; its one source edit (libavcodec/videotoolbox.c) is done by XCFrameworkBuild/main.swift.
fetch FFmpeg-n8.1.2.tar.gz "https://github.com/FFmpeg/FFmpeg/archive/refs/tags/n8.1.2.tar.gz"

# gnutls 3.8.11 (LGPL-2.1-or-later), with its included libtasn1 and libunistring. The release
# tarball is the bootstrapped tag 3.8.11 that mpvkit/gnutls-build builds.
fetch gnutls-3.8.11.tar.xz "https://www.gnupg.org/ftp/gcrypt/gnutls/v3.8/gnutls-3.8.11.tar.xz"

# nettle 3.10 (LGPL-3.0-or-later or GPL-2.0-or-later), tag nettle_3.10_release_20240616.
fetch nettle-3.10.tar.gz \
    "https://git.lysator.liu.se/nettle/nettle/-/archive/nettle_3.10_release_20240616/nettle-nettle_3.10_release_20240616.tar.gz"

# GMP 6.2.1 (LGPL-3.0-or-later or GPL-2.0-or-later), from the mirror mpvkit/gnutls-build clones.
fetch gmp-6.2.1.tar.gz "https://github.com/alisw/GMP/archive/refs/tags/v6.2.1.tar.gz"

# libbluray 1.4.0 (LGPL-2.1-or-later) with its embedded libudfread, and the two patches
# mpvkit/libbluray-build applies.
fetch libbluray-1.4.0.tar.xz "https://download.videolan.org/pub/videolan/libbluray/1.4.0/libbluray-1.4.0.tar.xz"
fetch libbluray-1.4.0-0001-fix-no-dadisk.patch \
    "https://raw.githubusercontent.com/mpvkit/libbluray-build/1.4.0/Sources/BuildScripts/patch/libbluray/0001-fix-no-dadisk.patch"
fetch libbluray-1.4.0-0002-fix-no-fork-and-exec.patch \
    "https://raw.githubusercontent.com/mpvkit/libbluray-build/1.4.0/Sources/BuildScripts/patch/libbluray/0002-fix-no-fork-and-exec.patch"

# GNU FriBidi 1.0.16 (LGPL-2.1-or-later).
fetch fribidi-1.0.16.tar.gz "https://github.com/fribidi/fribidi/archive/refs/tags/v1.0.16.tar.gz"

# libplacebo 7.360.1 (LGPL-2.1-or-later), with the submodules its build uses.
fetch_git libplacebo-7.360.1.tar.xz "https://github.com/haasn/libplacebo" v7.360.1 libplacebo-7.360.1

# uchardet 0.0.8 (MPL-1.1 or GPL-2.0-or-later or LGPL-2.1-or-later; used under LGPL-2.1-or-later).
fetch uchardet-0.0.8.tar.gz "https://gitlab.freedesktop.org/uchardet/uchardet/-/archive/v0.0.8/uchardet-v0.0.8.tar.gz"

echo "==> SHA256SUMS"
(
    cd "$OUT_DIR"
    find . -maxdepth 1 -type f ! -name SHA256SUMS ! -name '*.part' -exec basename {} \; | LC_ALL=C sort \
        | while read -r file; do shasum -a 256 "$file"; done > SHA256SUMS
)

if [ ${#FAILED[@]} -gt 0 ]; then
    echo "error: these downloads failed: ${FAILED[*]}" >&2
    exit 1
fi

echo "Done: $OUT_DIR"
