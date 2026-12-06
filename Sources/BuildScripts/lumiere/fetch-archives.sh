#!/bin/bash
#
# fetch-archives.sh - downloads the static xcframeworks that relink.sh links into Libmpv.framework
# besides Libmpv itself, verifies their SHA-256 sums, and unpacks them into one directory that
# relink.sh accepts as --archives.
#
# These are the LGPL-compatible (non-GPL) assets MPVKit 1.0.0 uses: the FFmpeg libraries from
# MPVKit's release 1.0.0, every other library from the release of its dependency build repository
# (mpvkit/*-build). The URLs and checksums are the ones MPVKit 1.0.0's Package.swift lists (this
# fork's manifest no longer does, since it ships the relinked framework). Libmpv is not fetched:
# it carries Lumière's patches and comes from this fork's own build (see RELINKING.md).
#
# Each archive is downloaded once; a failed download or a wrong checksum is reported, the script
# goes on with the next one, then exits non-zero. Nothing is retried.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/../../.." && pwd)"

usage() {
    cat <<EOF
Usage: $(basename "$0") [--out <dir>]

Downloads the static xcframeworks listed in archives.txt (all but Libmpv), checks their SHA-256
sums, and unpacks them as <dir>/<Name>.xcframework. Add your Libmpv.xcframework to <dir>, then
pass <dir> to relink.sh as --archives.

Options:
  --out <dir>   Output directory (default: dist/archives in this repository; created if
                missing; an existing <Name>.xcframework is replaced).
  -h, --help    Show this help.
EOF
}

OUT_DIR="$REPO_DIR/dist/archives"

while [ $# -gt 0 ]; do
    case "$1" in
        --out)
            [ $# -ge 2 ] || { echo "error: --out needs a directory" >&2; exit 1; }
            OUT_DIR="$2"
            shift 2
            ;;
        -h | --help)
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
# Downloads, unpacked trees, and replaced results stay in here; it is removed on any exit.
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/fetch-archives.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

# <name> <SHA-256 of the zip> <URL>, in the order of archives.txt.
ARCHIVES="
Libavcodec 136e432919a8a7b5b80155c68e9dc91b0ef3ae6623970b87bb8bd96a452543cf https://github.com/mpvkit/MPVKit/releases/download/1.0.0/Libavcodec.xcframework.zip
Libavdevice 65713615f53352b37baffb38c5b88d88bab647d050d999bcc4684344ab636bdf https://github.com/mpvkit/MPVKit/releases/download/1.0.0/Libavdevice.xcframework.zip
Libavfilter 3e71af8633d99d365f14b88064bceafd57acb23fc64db90e55b715a9c0dca328 https://github.com/mpvkit/MPVKit/releases/download/1.0.0/Libavfilter.xcframework.zip
Libavformat 2afb601375929640e743e7bdaa6c4a88e2b582a07e1c5f2dc95cc7f5b26a0810 https://github.com/mpvkit/MPVKit/releases/download/1.0.0/Libavformat.xcframework.zip
Libavutil 5dc251c8807c501982edfb0bc9bddfee4148733142d6ebb947738c60fb3bf8d8 https://github.com/mpvkit/MPVKit/releases/download/1.0.0/Libavutil.xcframework.zip
Libswresample d5c36acf2ff944e15706f4b7bfbf18bb1993ffc5b446c9f67f1aa79de5441f15 https://github.com/mpvkit/MPVKit/releases/download/1.0.0/Libswresample.xcframework.zip
Libswscale 4fc00de6a7a8cddcdfe0eeb73b4f919cfaf9a0fd5a442f42a43e0f56e157d7c5 https://github.com/mpvkit/MPVKit/releases/download/1.0.0/Libswscale.xcframework.zip
Libssl ff5ffd43d015d7285fd37e4a3145b25cbd8d2842740bd629a711c299a20e226a https://github.com/mpvkit/openssl-build/releases/download/3.3.5/Libssl.xcframework.zip
Libcrypto 593283be2a90f7fd66f6e6ed331b2f099cf403e0926fe3b4ac09a7062b793965 https://github.com/mpvkit/openssl-build/releases/download/3.3.5/Libcrypto.xcframework.zip
Libass 3f4c576d2818ceb4544aa2a20e1f55846511c5e706fd19adc3ea9fd842270498 https://github.com/mpvkit/libass-build/releases/download/0.17.5/Libass.xcframework.zip
Libfreetype 496ca62488530e14b1e4624d20ee2b237c0bd675cd70c19da578a5768302d02d https://github.com/mpvkit/libass-build/releases/download/0.17.5/Libfreetype.xcframework.zip
Libfribidi bc15e097b892f2f90424e4a27ba287070cc2f98a74a4da10e6d2481d15cf5ff9 https://github.com/mpvkit/libass-build/releases/download/0.17.5/Libfribidi.xcframework.zip
Libharfbuzz aa8e0b9ca0387dac74e3e93c86e34d11982bb013b28022d0e6966a8427a35b2e https://github.com/mpvkit/libass-build/releases/download/0.17.5/Libharfbuzz.xcframework.zip
MoltenVK aee189c54ad7c62bf734a3dc51eb4cfad5685d1d63b0ec519ecd1b437c332418 https://github.com/mpvkit/moltenvk-build/releases/download/1.4.2/MoltenVK.xcframework.zip
Libshaderc_combined 758047b615708575b580eb960a2d083f760a29dc462d6eaa360416c946ce433b https://github.com/mpvkit/libshaderc-build/releases/download/2025.5.0/Libshaderc_combined.xcframework.zip
lcms2 dc0dce0606f6ab6841a8ec5a6bd4448e2f3ef00661a050460f806c9393dc6982 https://github.com/mpvkit/lcms2-build/releases/download/2.17.0/lcms2.xcframework.zip
Libplacebo 2fa3d54cb81f302d6f11c7b2f509af30944381c3b11ee9d35096eb4637a6e2dd https://github.com/mpvkit/libplacebo-build/releases/download/7.360.1/Libplacebo.xcframework.zip
Libdovi e693e239808350868e79c5448ef9f02e2716bc822dd8632a41a368a1eae5ca7d https://github.com/mpvkit/libdovi-build/releases/download/3.3.2/Libdovi.xcframework.zip
Libunibreak 940d9833cf4477d0a260d9f2b4066125bc0ff7bbc111ac3c90e774765b77a559 https://github.com/mpvkit/libass-build/releases/download/0.17.5/Libunibreak.xcframework.zip
gmp ad33c7a08f4cdcb9924c8f0e6d9a054dad33d7794b97667bf8b6fb2b236ae585 https://github.com/mpvkit/gnutls-build/releases/download/3.8.11/gmp.xcframework.zip
nettle 0fdf3ebf8bd7b8bc8eee837cf27261cb4c52ae520b6576a2f468656aa1691e02 https://github.com/mpvkit/gnutls-build/releases/download/3.8.11/nettle.xcframework.zip
hogweed 25727c9fa67287fa0a4f4722f88bb8be669b23cd7e837e2d00870eb8a25d3f27 https://github.com/mpvkit/gnutls-build/releases/download/3.8.11/hogweed.xcframework.zip
gnutls 3dbec5809339189bf9679e218c6cff387ebf8fb72745927835afc2678f5c9f4d https://github.com/mpvkit/gnutls-build/releases/download/3.8.11/gnutls.xcframework.zip
Libdav1d d1a32ae6a1f0193e9f05c44c9176844af7f6d2a58cb33843f6f1b8dfd9224083 https://github.com/mpvkit/libdav1d-build/releases/download/1.5.3/Libdav1d.xcframework.zip
Libuavs3d bd5256081486d16c51c868d755bf70266c424b54c895269580de44ec6707f789 https://github.com/mpvkit/libuavs3d-build/releases/download/1.2.1-fix/Libuavs3d.xcframework.zip
Libuchardet ea4f548a230a755e059144657cc9e2ff563c1cdeae03974c38f8b6e1a40303fb https://github.com/mpvkit/libuchardet-build/releases/download/0.0.8/Libuchardet.xcframework.zip
Libbluray bc037d34e2b0b5ab7f202fb371f5fb298136cc66fdf406c2172185d06f53f18d https://github.com/mpvkit/libbluray-build/releases/download/1.4.0/Libbluray.xcframework.zip
Libluajit 3a171ef1627fb88260893dc452f989bd93dd8510814771ba3aff7753470d3f3e https://github.com/mpvkit/libluajit-build/releases/download/2.1.0-fix/Libluajit.xcframework.zip
"

# The names in archives.txt without Libmpv, so the table above and the relink input cannot drift apart.
EXPECTED=()
while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(echo "$line" | tr -d '[:space:]')"
    [ -n "$line" ] && [ "$line" != "Libmpv" ] && EXPECTED+=("$line")
done <"$SCRIPT_DIR/archives.txt"

LISTED=()
while read -r name _; do
    [ -n "$name" ] && LISTED+=("$name")
done <<<"$ARCHIVES"
if [ "${EXPECTED[*]}" != "${LISTED[*]}" ]; then
    echo "error: the table in $(basename "$0") does not match archives.txt (without Libmpv)" >&2
    exit 1
fi

FAILED=()

while read -r name checksum url; do
    [ -n "$name" ] || continue
    echo "==> $name"
    zip="$WORK_DIR/$name.xcframework.zip"
    if ! curl -fsSL -o "$zip" "$url"; then
        echo "    failed: $url" >&2
        FAILED+=("$name")
        continue
    fi
    actual="$(shasum -a 256 "$zip" | cut -d ' ' -f 1)"
    if [ "$actual" != "$checksum" ]; then
        echo "    checksum mismatch: expected $checksum, got $actual" >&2
        FAILED+=("$name")
        continue
    fi
    unpacked="$WORK_DIR/unpacked-$name"
    mkdir "$unpacked"
    if ! unzip -q "$zip" -d "$unpacked" || [ ! -d "$unpacked/$name.xcframework" ]; then
        echo "    no $name.xcframework in $url" >&2
        FAILED+=("$name")
        continue
    fi
    # An earlier result moves into the work directory and goes with it.
    if [ -e "$OUT_DIR/$name.xcframework" ]; then
        mv "$OUT_DIR/$name.xcframework" "$WORK_DIR/replaced-$name.xcframework"
    fi
    mv "$unpacked/$name.xcframework" "$OUT_DIR/$name.xcframework"
done <<<"$ARCHIVES"

if [ ${#FAILED[@]} -gt 0 ]; then
    echo "error: these archives failed: ${FAILED[*]}" >&2
    exit 1
fi

echo "Done: $OUT_DIR (add Libmpv.xcframework, then run relink.sh --archives $OUT_DIR)"
