# Relinking Libmpv.framework

Lumiere uses libmpv and FFmpeg under the LGPL. They are linked dynamically, as one framework:
`Lumiere.app/Contents/Frameworks/Libmpv.framework`. You may replace it with your own build.
This guide describes how. It uses the scripts in `Sources/BuildScripts/lumiere/` of this repository.

## Sources

- This repository at the tag `1.0.0-lumiere.3`: the patches, the build scripts, and the relink and re-sign
  scripts.
- The source archives attached to the release `1.0.0-lumiere.3` of this repository, one per LGPL component, with a
  `SOURCES.md` that lists every component, its version, its license, and where its source is.
- Upstream: [MPVKit 1.0.0](https://github.com/mpvkit/MPVKit/releases/tag/1.0.0),
  [mpv](https://github.com/mpv-player/mpv) 0.41.0, [FFmpeg](https://github.com/FFmpeg/FFmpeg) n8.1.2.

## What the framework must provide

Libmpv.framework exports only the mpv client API (`mpv_*`). Lumiere calls nothing else. Your build must keep the
`mpv_*` API of the shipped version: mpv client API **2.5** (`MPV_CLIENT_API_VERSION` in `mpv/client.h` of the
framework's headers). A build with an incompatible API will not work with Lumiere.

## Steps

0. **Get the sources** at the release tag; the paths below are relative to the clone:

   ```sh
   git clone --branch 1.0.0-lumiere.3 https://github.com/Gaulomatic/MPVKit.git
   cd MPVKit
   ```

1. **Rebuild the component** you want to change (mpv, FFmpeg, or any other library) with MPVKit's build. The build
   scripts are in `Sources/BuildScripts/`; see the `Makefile` and the `README.md` of this repository. Collect the
   result as static xcframeworks in the same layout as MPVKit's release assets (one `<Name>.xcframework` per
   library, flat in one directory, or one folder per library as SwiftPM stores them). The libraries that go into
   the framework are listed in `Sources/BuildScripts/lumiere/archives.txt`. Libraries you did not change can come
   from MPVKit's official static 1.0.0 assets, which `Package.swift` of this fork no longer lists:
   download `<Name>.xcframework.zip` from
   `https://github.com/mpvkit/MPVKit/releases/download/1.0.0/<Name>.xcframework.zip` (the LGPL variants, not
   the `-GPL` ones) and unzip. `Libmpv` itself must come from this fork's rebuild (it carries Lumiere's patches).

2. **Relink** them into one dynamic framework with `Sources/BuildScripts/lumiere/relink.sh`:

   ```sh
   Sources/BuildScripts/lumiere/relink.sh --archives <directory with the xcframeworks> --out <output directory> \
       --platform macos
   ```

   `--platform` may be `macos`, `ios`, or `tvos` and may be repeated. Without it, the script builds every slice the
   input `Libmpv.xcframework` ships. If you rebuilt your components for macOS only, use `--platform macos`, which
   is all Lumiere needs. `--extra-object <file.o>` links an additional object file into the framework.
   The script writes `<output directory>/Libmpv.xcframework` and `Libmpv.xcframework.zip`.

3. **Replace the framework in the app.** Quit Lumiere, then copy the macOS slice over the one in the app, for
   example:

   ```sh
   rm -rf "Lumiere.app/Contents/Frameworks/Libmpv.framework"
   ditto <output directory>/Libmpv.xcframework/macos-arm64_x86_64/Libmpv.framework \
       "Lumiere.app/Contents/Frameworks/Libmpv.framework"
   ```

   (The slice folder is named after the architectures the framework contains, for example `macos-arm64`.)

4. **Re-sign all nested code** with `Sources/BuildScripts/lumiere/resign.sh`:

   ```sh
   Sources/BuildScripts/lumiere/resign.sh "Lumiere.app" "<signing identity>"
   ```

   The script re-signs Sparkle's nested code in Sparkle's documented order, every other framework in
   `Contents/Frameworks`, and the app itself (entitlements preserved), then verifies the result with
   `codesign --verify --strict --deep`. All of it is needed: under the Hardened Runtime, library validation
   requires every library loaded into the process, Sparkle included, to carry the same Team ID as the app.

   - **With your own signing identity** (a free Apple ID in Xcode provides one; list yours with
     `security find-identity -p codesigning -v`). The app keeps the Hardened Runtime.
   - **Ad hoc**, with `-` as the identity. An ad-hoc signature has no Team ID, so this works only without the
     Hardened Runtime; `resign.sh` drops it (no `-o runtime`) for ad-hoc signing.

   Neither path asks you to change a security setting of your Mac.

## After re-signing

- The Keychain items of the original signature are out of reach for the re-signed app. Enter your license key
  again and sign in to your Emby server again. macOS may ask once whether the app may access its data.
- Updates through Sparkle replace your build with the official one. Relink again after an update.
