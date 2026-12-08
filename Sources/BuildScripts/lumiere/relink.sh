#!/bin/bash
#
# relink.sh - links libmpv and the static libraries it needs (FFmpeg and friends) into one
# dynamic Libmpv.framework per platform slice and packs the slices as Libmpv.xcframework.
#
# MPVKit ships every library as a static archive. This script takes such a set of static
# xcframeworks (the official MPVKit assets, the fork's patched Libmpv, or your own rebuilds in
# the same layout) and produces a replaceable dynamic framework that exports the mpv client API
# (`mpv_*`) and the public API of libavformat, libavcodec, libavutil, and libswresample, and
# nothing else. It is the relinking step described in RELINKING.md.
#
# The slices built are exactly the slices the input Libmpv.xcframework ships. Every archive
# listed in archives.txt must provide each of these slices.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Values of the framework's Info.plist.
BUNDLE_IDENTIFIER="eu.punke.Lumiere.Libmpv"
SHORT_VERSION="0.41.0"
BUNDLE_VERSION="1"

# Deployment minimums, from the `platforms` list in MPVKit's Package.swift.
MIN_MACOS="12.0"
MIN_IOS="15.0"
MIN_TVOS="15.0"

usage() {
    cat <<EOF
Usage: $(basename "$0") --archives <dir> --out <dir> [--platform <macos|ios|tvos>]...
                 [--extra-object <file.o>]...

Links Libmpv and the archives listed in archives.txt into one dynamic Libmpv.framework per
slice of the input Libmpv.xcframework (or of the platforms chosen with --platform), then writes:

  <out>/Libmpv.xcframework       the dynamic xcframework
  <out>/Libmpv.xcframework.zip   the same, zipped without AppleDouble files

Options:
  --archives <dir>        Directory with MPVKit's static xcframeworks, either flat
                          (<dir>/Libavcodec.xcframework) or one folder per library
                          (<dir>/Libavcodec/Libavcodec.xcframework, as SwiftPM stores them).
  --out <dir>             Output directory (created if missing; existing results are replaced).
  --platform <name>       Build only the slices of this platform: macos, ios, or tvos (may be
                          repeated; ios and tvos include their simulator slices). Default: every
                          platform the input Libmpv.xcframework ships. Use --platform macos when
                          you rebuilt components for macOS only (all Lumière needs).
  --extra-object <file>   Additional object file to link in (may be repeated). It is used for
                          every slice architecture and platform it was compiled for and skipped
                          for the others.
  -h, --help              Show this help.
EOF
}

die() {
    echo "error: $*" >&2
    exit 1
}

ARCHIVES_DIR=""
OUT_DIR=""
EXTRA_OBJECTS=()
PLATFORMS=()

while [ $# -gt 0 ]; do
    case "$1" in
        --archives)
            [ $# -ge 2 ] || die "--archives needs a directory"
            ARCHIVES_DIR="$2"
            shift 2
            ;;
        --out)
            [ $# -ge 2 ] || die "--out needs a directory"
            OUT_DIR="$2"
            shift 2
            ;;
        --extra-object)
            [ $# -ge 2 ] || die "--extra-object needs a file"
            [ -f "$2" ] || die "extra object not found: $2"
            EXTRA_OBJECTS+=("$(cd "$(dirname "$2")" && pwd)/$(basename "$2")")
            shift 2
            ;;
        --platform)
            [ $# -ge 2 ] || die "--platform needs a platform name"
            case "$2" in
                macos | ios | tvos) PLATFORMS+=("$2") ;;
                *) die "unknown platform: $2 (expected macos, ios, or tvos)" ;;
            esac
            shift 2
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            usage >&2
            die "unknown argument: $1"
            ;;
    esac
done

[ -n "$ARCHIVES_DIR" ] && [ -n "$OUT_DIR" ] || {
    usage >&2
    exit 1
}
[ -d "$ARCHIVES_DIR" ] || die "archives directory not found: $ARCHIVES_DIR"
ARCHIVES_DIR="$(cd "$ARCHIVES_DIR" && pwd)"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

# Archive names, one per line; blank lines and lines starting with # are ignored.
ARCHIVE_NAMES=()
while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(echo "$line" | tr -d '[:space:]')"
    [ -n "$line" ] && ARCHIVE_NAMES+=("$line")
done <"$SCRIPT_DIR/archives.txt"
[ "${ARCHIVE_NAMES[0]:-}" = "Libmpv" ] || die "archives.txt must start with Libmpv"

TOOLCHAIN_USR="$(cd "$(dirname "$(xcrun -f clang)")/.." && pwd)"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/relink.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

# Prints the xcframework of an archive name, in either supported layout.
find_xcframework() {
    local name="$1" candidate
    if [ -d "$ARCHIVES_DIR/$name.xcframework" ]; then
        echo "$ARCHIVES_DIR/$name.xcframework"
        return
    fi
    for candidate in "$ARCHIVES_DIR/$name"/*.xcframework; do
        if [ -d "$candidate" ]; then
            echo "$candidate"
            return
        fi
    done
    die "no xcframework for $name in $ARCHIVES_DIR"
}

# Prints the static binary of an xcframework slice: the framework's binary or the .a file.
find_slice_binary() {
    local xcframework="$1" slice="$2" dir framework candidate
    dir="$xcframework/$slice"
    [ -d "$dir" ] || die "$(basename "$xcframework") has no slice $slice"
    for framework in "$dir"/*.framework; do
        if [ -d "$framework" ]; then
            echo "$framework/$(basename "$framework" .framework)"
            return
        fi
    done
    for candidate in "$dir"/*.a; do
        if [ -f "$candidate" ]; then
            echo "$candidate"
            return
        fi
    done
    die "no binary in $dir"
}

# Writes the single-architecture part of a (possibly fat) Mach-O file to a new path.
thin() {
    local input="$1" arch="$2" output="$3"
    if lipo -info "$input" | grep -q '^Non-fat file'; then
        [ "$(lipo -archs "$input")" = "$arch" ] || die "$input does not contain $arch"
        cp "$input" "$output"
    else
        lipo -thin "$arch" "$input" -output "$output"
    fi
}

# Prints the LC_BUILD_VERSION platform number of an object file's architecture (empty if none).
object_platform() {
    otool -arch "$2" -l "$1" | awk '/LC_BUILD_VERSION/ { found = 1 } found && $1 == "platform" { print $2; exit }'
}

LIBMPV_XCFRAMEWORK="$(find_xcframework Libmpv)"
LIBMPV_PLIST="$LIBMPV_XCFRAMEWORK/Info.plist"
SLICE_COUNT="$(plutil -extract AvailableLibraries raw -o - "$LIBMPV_PLIST")"

# The exports list makes the mpv client API (`mpv_*`) and the public API of libavformat, libavcodec,
# libavutil, and libswresample visible (Lumière's Media Intake remuxes and converts audio with them).
# FFmpeg's internal symbols (`ff_*`, `avpriv_*`) and every other library stay private to the framework.
EXPORTS_FILE="$WORK_DIR/exports.txt"
cat >"$EXPORTS_FILE" <<'EXPORTS'
_mpv_*
_av_*
_avcodec_*
_avformat_*
_avio_*
_avutil_*
_avsubtitle_free
_swr_*
_swresample_*
EXPORTS

# Returns success when the slice's platform was requested (or no --platform was given).
platform_requested() {
    local requested
    [ ${#PLATFORMS[@]} -eq 0 ] && return 0
    for requested in "${PLATFORMS[@]}"; do
        [ "$requested" = "$1" ] && return 0
    done
    return 1
}

# Every requested platform must exist in the input Libmpv.
for requested in ${PLATFORMS[@]+"${PLATFORMS[@]}"}; do
    found=""
    for ((index = 0; index < SLICE_COUNT; index++)); do
        if [ "$(plutil -extract "AvailableLibraries.$index.SupportedPlatform" raw -o - "$LIBMPV_PLIST")" = "$requested" ]; then
            found=1
        fi
    done
    [ -n "$found" ] || die "the input Libmpv.xcframework has no $requested slice"
done

XCFRAMEWORK_ARGS=()

for ((index = 0; index < SLICE_COUNT; index++)); do
    slice="$(plutil -extract "AvailableLibraries.$index.LibraryIdentifier" raw -o - "$LIBMPV_PLIST")"
    platform="$(plutil -extract "AvailableLibraries.$index.SupportedPlatform" raw -o - "$LIBMPV_PLIST")"
    if ! platform_requested "$platform"; then
        echo "==> $slice (skipped, platform not requested)"
        continue
    fi
    variant="$(plutil -extract "AvailableLibraries.$index.SupportedPlatformVariant" raw -o - "$LIBMPV_PLIST" 2>/dev/null || true)"
    arch_count="$(plutil -extract "AvailableLibraries.$index.SupportedArchitectures" raw -o - "$LIBMPV_PLIST")"
    archs=()
    for ((arch_index = 0; arch_index < arch_count; arch_index++)); do
        archs+=("$(plutil -extract "AvailableLibraries.$index.SupportedArchitectures.$arch_index" raw -o - "$LIBMPV_PLIST")")
    done

    # Per platform: SDK, triple OS name, minimum, Info.plist platform, and UI framework.
    # build_platform is the LC_BUILD_VERSION platform number (to match --extra-object files).
    case "$platform/$variant" in
        macos/)
            sdk=macosx os=macos min="$MIN_MACOS" plist_platform=MacOSX build_platform=1
            ;;
        ios/)
            sdk=iphoneos os=ios min="$MIN_IOS" plist_platform=iPhoneOS build_platform=2
            ;;
        ios/simulator)
            sdk=iphonesimulator os=ios min="$MIN_IOS" plist_platform=iPhoneSimulator build_platform=7
            ;;
        tvos/)
            sdk=appletvos os=tvos min="$MIN_TVOS" plist_platform=AppleTVOS build_platform=3
            ;;
        tvos/simulator)
            sdk=appletvsimulator os=tvos min="$MIN_TVOS" plist_platform=AppleTVSimulator build_platform=8
            ;;
        *)
            die "unsupported slice $slice ($platform $variant)"
            ;;
    esac
    triple_suffix=""
    [ "$variant" = "simulator" ] && triple_suffix="-simulator"

    # System frameworks and libraries: MPVKit's _MPVKit and _FFmpeg linker settings, plus what
    # libmpv's video output and the static libraries need on their own.
    system_args=(
        -framework AVFoundation -framework CoreAudio -framework AudioToolbox -framework CoreVideo
        -framework CoreFoundation -framework CoreMedia -framework Metal -framework VideoToolbox
        -framework IOSurface -framework QuartzCore -framework CoreImage -framework Security
        -framework Foundation -framework CoreGraphics -framework CoreText
        -lbz2 -liconv -lexpat -lresolv -lxml2 -lz -lc++
    )
    if [ "$platform" = "macos" ]; then
        system_args+=(-framework AppKit -framework IOKit -framework CoreServices -framework AudioUnit)
        install_name="@rpath/Libmpv.framework/Versions/A/Libmpv"
        minimum_os_key="LSMinimumSystemVersion"
    else
        system_args+=(-framework UIKit -framework OpenGLES)
        install_name="@rpath/Libmpv.framework/Libmpv"
        minimum_os_key="MinimumOSVersion"
    fi

    sdk_path="$(xcrun --sdk "$sdk" --show-sdk-path)"
    slice_dir="$WORK_DIR/$slice"
    mkdir -p "$slice_dir"
    echo "==> $slice (${archs[*]}, $os $min$triple_suffix)"

    arch_binaries=()
    for arch in "${archs[@]}"; do
        arch_dir="$slice_dir/$arch"
        mkdir -p "$arch_dir"

        # Thin every archive to this architecture; Libmpv is force-loaded, the others are
        # searched for the symbols libmpv needs.
        libmpv_archive=""
        other_archives=()
        for name in "${ARCHIVE_NAMES[@]}"; do
            binary="$(find_slice_binary "$(find_xcframework "$name")" "$slice")"
            thinned="$arch_dir/$name.a"
            thin "$binary" "$arch" "$thinned"
            if [ "$name" = "Libmpv" ]; then
                libmpv_archive="$thinned"
            else
                other_archives+=("$thinned")
            fi
        done

        # Extra objects are used only for the architecture and platform they were built for.
        extra_args=()
        for object in ${EXTRA_OBJECTS[@]+"${EXTRA_OBJECTS[@]}"}; do
            if ! lipo -archs "$object" | tr ' ' '\n' | grep -qx "$arch"; then
                echo "    skipping $(basename "$object") for $arch (not built for it)"
                continue
            fi
            object_build_platform="$(object_platform "$object" "$arch")"
            if [ -n "$object_build_platform" ] && [ "$object_build_platform" != "$build_platform" ]; then
                echo "    skipping $(basename "$object") for $slice (built for another platform)"
                continue
            fi
            thinned_object="$arch_dir/extra-$(basename "$object")"
            thin "$object" "$arch" "$thinned_object"
            extra_args+=("$thinned_object")
        done

        output="$arch_dir/Libmpv"
        # Libmpv.a contains Swift code (mpv's macOS parts), hence the Swift library paths.
        clang -dynamiclib \
            -target "$arch-apple-$os$min$triple_suffix" \
            -isysroot "$sdk_path" \
            -o "$output" \
            -install_name "$install_name" \
            -Wl,-force_load,"$libmpv_archive" \
            "${other_archives[@]}" \
            ${extra_args[@]+"${extra_args[@]}"} \
            -Wl,-exported_symbols_list,"$EXPORTS_FILE" \
            -Wl,-dead_strip \
            "${system_args[@]}" \
            -L"$TOOLCHAIN_USR/lib/swift/$sdk" \
            -L"$sdk_path/usr/lib/swift" \
            -Wl,-rpath,/usr/lib/swift
        arch_binaries+=("$output")
    done

    # Assemble the framework bundle: versioned on macOS, flat on iOS and tvOS.
    static_framework="$LIBMPV_XCFRAMEWORK/$slice/Libmpv.framework"
    framework="$slice_dir/Libmpv.framework"
    if [ "$platform" = "macos" ]; then
        contents="$framework/Versions/A"
        mkdir -p "$contents/Resources"
        plist_path="$contents/Resources/Info.plist"
    else
        contents="$framework"
        mkdir -p "$contents"
        plist_path="$contents/Info.plist"
    fi
    lipo -create "${arch_binaries[@]}" -output "$contents/Libmpv"
    # -L: on macOS the static framework's Headers and Modules may be symlinks into Versions/.
    cp -RL "$static_framework/Headers" "$contents/Headers"
    cp -RL "$static_framework/Modules" "$contents/Modules"
    sed -e "s|@BUNDLE_IDENTIFIER@|$BUNDLE_IDENTIFIER|" \
        -e "s|@SHORT_VERSION@|$SHORT_VERSION|" \
        -e "s|@BUNDLE_VERSION@|$BUNDLE_VERSION|" \
        -e "s|@SUPPORTED_PLATFORM@|$plist_platform|" \
        -e "s|@MINIMUM_OS_KEY@|$minimum_os_key|" \
        -e "s|@MINIMUM_OS_VERSION@|$min|" \
        "$SCRIPT_DIR/Info.plist.in" >"$plist_path"
    plutil -lint -s "$plist_path"
    if [ "$platform" = "macos" ]; then
        ln -s A "$framework/Versions/Current"
        for entry in Libmpv Headers Modules Resources; do
            ln -s "Versions/Current/$entry" "$framework/$entry"
        done
    fi

    XCFRAMEWORK_ARGS+=(-framework "$framework")
done

rm -rf "$OUT_DIR/Libmpv.xcframework" "$OUT_DIR/Libmpv.xcframework.zip"
xcodebuild -create-xcframework "${XCFRAMEWORK_ARGS[@]}" -output "$OUT_DIR/Libmpv.xcframework"

# Zip without resource forks, extended attributes, or ACLs, so no AppleDouble (._*) files end
# up next to the framework's files when the archive is unpacked.
(cd "$OUT_DIR" && ditto -c -k --norsrc --noextattr --noacl --keepParent Libmpv.xcframework Libmpv.xcframework.zip)

echo "==> $OUT_DIR/Libmpv.xcframework"
echo "==> $OUT_DIR/Libmpv.xcframework.zip (sha256 $(shasum -a 256 "$OUT_DIR/Libmpv.xcframework.zip" | cut -d ' ' -f 1))"
