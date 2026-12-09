#!/bin/bash
#
# collect-sources.sh - downloads the source code of every LGPL component that Lumière's
# Libmpv.framework contains, in the exact version MPVKit 1.0.0 built, together with the build
# recipes of the dependency build repositories that built them, and writes SHA-256 sums.
#
# The archives are attached to the fork's release (1.0.0-lumiere.4) as the source offer for the
# LGPL components. Together with the build scripts and patches in this repository's tag, they are
# the recipe for the bundled LGPL libraries; the recipes of mpvkit's dependency build repositories
# (mpvkit/*-build, see SOURCES.md) are archived here at their tags, so the offer does not depend on
# those repositories staying online. Permissive components are listed in SOURCES.md with their
# upstream source; they are not downloaded here.
#
# Each archive is downloaded once; a failed download is reported and the script goes on with the
# next one, then exits non-zero. Nothing is retried. SHA256SUMS covers exactly the files this run
# wrote.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/../../.." && pwd)"

# The release whose patches the source offer carries.
RELEASE_TAG="1.0.0-lumiere.4"

usage() {
    cat <<EOF
Usage: $(basename "$0") [--out <dir>] [--ref <git ref>]

Downloads the LGPL components' source archives and their build recipes into <dir> (default:
dist/sources in this repository) and writes <dir>/SHA256SUMS for the files of this run.

Options:
  --out <dir>   Output directory (created if missing; archives of the same name are replaced,
                other files are left alone and not listed in SHA256SUMS).
  --ref <ref>   Commit, branch, or tag of this repository whose mpv patches are packed
                (default: the tag $RELEASE_TAG if it exists, else HEAD).
  -h, --help    Show this help.
EOF
}

OUT_DIR="$REPO_DIR/dist/sources"
REF=""

while [ $# -gt 0 ]; do
    case "$1" in
        --out)
            [ $# -ge 2 ] || { echo "error: --out needs a directory" >&2; exit 1; }
            OUT_DIR="$2"
            shift 2
            ;;
        --ref)
            [ $# -ge 2 ] || { echo "error: --ref needs a git ref" >&2; exit 1; }
            REF="$2"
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

if [ -z "$REF" ]; then
    if git -C "$REPO_DIR" rev-parse --verify --quiet "refs/tags/$RELEASE_TAG" >/dev/null; then
        REF="$RELEASE_TAG"
    else
        REF="HEAD"
        echo "warning: the tag $RELEASE_TAG does not exist; packing the patches of HEAD" >&2
    fi
fi
COMMIT="$(git -C "$REPO_DIR" rev-parse --verify --quiet "$REF^{commit}")" \
    || { echo "error: unknown git ref: $REF" >&2; exit 1; }
echo "Patches from $REF (commit $COMMIT)"

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
# Downloads and clones land in here first and move to the output when complete; it is removed on
# any exit, so a failure leaves no partial file behind.
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/collect-sources.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

FAILED=()
WRITTEN=()

# Moves <file> from the work directory to the output directory and records it for SHA256SUMS.
publish() {
    local file="$1"
    mv -f "$WORK_DIR/$file" "$OUT_DIR/$file"
    WRITTEN+=("$file")
}

# Downloads <url> as <file>.
fetch() {
    local file="$1" url="$2"
    echo "==> $file"
    if ! curl -fsSL -o "$WORK_DIR/$file" "$url"; then
        echo "    failed: $url" >&2
        FAILED+=("$file")
        return 0
    fi
    publish "$file"
}

# Clones <url> at <tag> with its submodules (as MPVKit's build does) and packs the working tree,
# without .git, as <file> (a .tar.xz) whose top folder is <prefix>.
fetch_git() {
    local file="$1" url="$2" tag="$3" prefix="$4"
    echo "==> $file"
    local work="$WORK_DIR/clone-$prefix"
    mkdir "$work"
    if ! git -c advice.detachedHead=false clone --quiet --recursive --depth 1 --shallow-submodules \
        --branch "$tag" "$url" "$work/$prefix"; then
        echo "    failed: $url ($tag)" >&2
        FAILED+=("$file")
        return 0
    fi
    find "$work/$prefix" -name .git -prune -exec rm -rf {} +
    COPYFILE_DISABLE=1 tar -C "$work" -cJf "$WORK_DIR/$file" "$prefix"
    publish "$file"
}

# Downloads the tree of the mpvkit build repository <repo> at the tag <tag> as <repo>-<tag>.tar.gz.
fetch_recipe() {
    local repo="$1" tag="$2"
    fetch "$repo-$tag.tar.gz" "https://github.com/mpvkit/$repo/archive/refs/tags/$tag.tar.gz"
}

# mpv 0.41.0 (LGPL-2.1-or-later with -Dgpl=false) and the patches MPVKit and Lumière apply to it.
fetch mpv-0.41.0.tar.gz "https://github.com/mpv-player/mpv/archive/refs/tags/v0.41.0.tar.gz"
echo "==> mpv-0.41.0-patches.tar.gz"
git -C "$REPO_DIR" archive --format=tar.gz --prefix=mpv-0.41.0-patches/ \
    "$COMMIT:Sources/BuildScripts/patch/libmpv" >"$WORK_DIR/mpv-0.41.0-patches.tar.gz"
publish mpv-0.41.0-patches.tar.gz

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

# The build recipes of the dependency build repositories that built the LGPL components, at the
# tags MPVKit 1.0.0 uses: gnutls-build (GnuTLS, Nettle, GMP), libass-build (FriBidi),
# libbluray-build, libplacebo-build, libuchardet-build.
fetch_recipe gnutls-build 3.8.11
fetch_recipe libass-build 0.17.5
fetch_recipe libbluray-build 1.4.0
fetch_recipe libplacebo-build 7.360.1
fetch_recipe libuchardet-build 0.0.8

echo "==> SHA256SUMS"
if [ ${#WRITTEN[@]} -gt 0 ]; then
    (
        cd "$OUT_DIR"
        printf '%s\n' "${WRITTEN[@]}" | LC_ALL=C sort | while read -r file; do shasum -a 256 "$file"; done
    ) >"$WORK_DIR/SHA256SUMS"
else
    : >"$WORK_DIR/SHA256SUMS"
fi
mv -f "$WORK_DIR/SHA256SUMS" "$OUT_DIR/SHA256SUMS"

if [ ${#FAILED[@]} -gt 0 ]; then
    echo "error: these downloads failed: ${FAILED[*]}" >&2
    exit 1
fi

echo "Done: $OUT_DIR"
