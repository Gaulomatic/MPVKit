# Relinking Libmpv.framework

Lumiere uses libmpv and FFmpeg under the LGPL. They are linked dynamically, as one framework:
`Lumiere.app/Contents/Frameworks/Libmpv.framework`. You may replace it with your own build.
This guide describes how. It uses the scripts in `Sources/BuildScripts/lumiere/` of this repository.

## Sources

- This repository at the tag `1.0.0-lumiere.4`: the patches, the build scripts, and the relink and re-sign
  scripts.
- The source archives attached to the release `1.0.0-lumiere.4` of this repository, one per LGPL component, with a
  `SOURCES.md` that lists every component, its version, its license, and where its source is.
- Upstream: [MPVKit 1.0.0](https://github.com/mpvkit/MPVKit/releases/tag/1.0.0),
  [mpv](https://github.com/mpv-player/mpv) 0.41.0, [FFmpeg](https://github.com/FFmpeg/FFmpeg) n8.1.2.

## What the framework must provide

Libmpv.framework exports the mpv client API (`mpv_*`) and the public API of FFmpeg's libavformat, libavcodec,
libavutil, and libswresample (`av_*`, `avcodec_*`, `avformat_*`, `avio_*`, `avutil_*`, `swr_*`, `swresample_*`,
`avsubtitle_free`). Lumiere calls nothing else: libmpv for playback, the FFmpeg API to remux files and convert audio
to E-AC-3. Your build must keep both APIs of the shipped version: mpv client API **2.5** (`MPV_CLIENT_API_VERSION`
in `mpv/client.h`), and the FFmpeg n8.1.2 libraries with the major versions of that release and the `ac3` and `eac3`
encoders. A build with an incompatible API, or without these encoders, will not work with Lumiere. The header is in the relinked xcframework, at
`Libmpv.xcframework/<slice>/Libmpv.framework/Headers/mpv/client.h` (for example
`Libmpv.xcframework/macos-arm64_x86_64/…`); the framework embedded in `Lumiere.app` carries no headers, because
Xcode strips them when it embeds a framework.

## Steps

0. **Get the sources** at the release tag; the paths below are relative to the clone:

   ```sh
   git clone --branch 1.0.0-lumiere.4 https://github.com/Gaulomatic/MPVKit.git
   cd MPVKit
   ```

1. **Rebuild the component** you want to change (mpv, FFmpeg, or any other library) with MPVKit's build. The build
   scripts are in `Sources/BuildScripts/`; see the `Makefile` and the `README.md` of this repository. Collect the
   result as static xcframeworks in the same layout as MPVKit's release assets (one `<Name>.xcframework` per
   library, flat in one directory, or one folder per library as SwiftPM stores them). The libraries that go into
   the framework are listed in `Sources/BuildScripts/lumiere/archives.txt`.

   `Libmpv.xcframework` and the seven FFmpeg xcframeworks always come from this fork's own build (`make build`, see
   the `README.md` here or `ThirdParty/MPVKit/README.md` of Lumiere): Libmpv carries Lumiere's patches, and FFmpeg
   adds the `ac3` and `eac3` encoders to MPVKit's configure options. The other libraries come as the static assets
   MPVKit 1.0.0 uses (the LGPL-compatible ones, not the `-GPL` variants), each from the release of its build
   repository (`mpvkit/openssl-build` 3.3.5,
   `mpvkit/gnutls-build` 3.8.11, `mpvkit/libass-build` 0.17.5, `mpvkit/moltenvk-build` 1.4.2,
   `mpvkit/libplacebo-build` 7.360.1, …). `Sources/BuildScripts/lumiere/fetch-archives.sh` lists the URL and the
   SHA-256 sum of each one, downloads all of them, checks the sums, and unpacks them into one directory:

   ```sh
   Sources/BuildScripts/lumiere/fetch-archives.sh --out <archives directory>
   ```

   Then unpack `Libmpv` and the FFmpeg libraries (`Libavcodec`, `Libavdevice`, `Libavfilter`, `Libavformat`,
   `Libavutil`, `Libswresample`, `Libswscale`) from the build's `dist/release/<Name>.xcframework.zip` into that
   directory (`unzip -o dist/release/<Name>.xcframework.zip -d <archives directory>`), and put your rebuilt
   libraries there too, replacing the ones of the same name.

2. **Relink** them into one dynamic framework with `Sources/BuildScripts/lumiere/relink.sh`:

   ```sh
   Sources/BuildScripts/lumiere/relink.sh --archives <archives directory> --out <output directory> \
       --platform macos
   ```

   `--platform` may be `macos`, `ios`, or `tvos` and may be repeated. Without it, the script builds every slice the
   input `Libmpv.xcframework` ships. If you rebuilt your components for macOS only, use `--platform macos`, which
   is all Lumiere needs. `--extra-object <file.o>` links an additional object file into the framework.
   The script writes `<output directory>/Libmpv.xcframework` and `Libmpv.xcframework.zip`.

3. **Replace the framework in a copy of the app.** Work on a copy outside `/Applications`, not on the installed
   app: macOS remembers the signature of an app by its path, and it may keep Terminal from changing an app in
   `/Applications` (App Management). Quit Lumiere, then:

   ```sh
   mkdir -p ~/Relinked && rm -rf ~/Relinked/Lumiere.app
   ditto --noqtn /Applications/Lumiere.app ~/Relinked/Lumiere.app
   rm -rf ~/Relinked/Lumiere.app/Contents/Frameworks/Libmpv.framework
   ditto <output directory>/Libmpv.xcframework/macos-arm64_x86_64/Libmpv.framework \
       ~/Relinked/Lumiere.app/Contents/Frameworks/Libmpv.framework
   ```

   (The slice folder is named after the architectures the framework contains, for example `macos-arm64`.
   `--noqtn` leaves out the quarantine mark the downloaded app carries. Without it, Gatekeeper does not run its
   first-launch check on this copy, just as it does not for any app you build yourself. That is the point: the copy
   now holds code you built and signed, which Gatekeeper would otherwise refuse (your signature is not notarized).
   It affects only this copy, not your Mac's settings.)

4. **Re-sign all nested code** of the copy with `Sources/BuildScripts/lumiere/resign.sh`:

   ```sh
   Sources/BuildScripts/lumiere/resign.sh ~/Relinked/Lumiere.app "<signing identity>"
   ```

   The script re-signs Sparkle's nested code in Sparkle's documented order, every other framework in
   `Contents/Frameworks`, and the app itself (entitlements preserved), then verifies the result with
   `codesign --verify --strict --deep`. All of it is needed: under the Hardened Runtime, library validation
   requires every library loaded into the process, Sparkle included, to carry the same Team ID as the app.

   - **With your own signing identity** (a free Apple ID in Xcode provides one; list yours with
     `security find-identity -p codesigning -v`). The app keeps the Hardened Runtime.
   - **Ad hoc**, with `-` as the identity. An ad-hoc signature has no Team ID, so this works only without the
     Hardened Runtime; `resign.sh` drops it (no `-o runtime`) for ad-hoc signing.

5. **Install the copy.** In the Finder, move `~/Relinked/Lumiere.app` into `/Applications` and replace the old app
   when asked (the Finder may ask for your administrator password). Then open Lumiere.

   None of these steps changes a security setting of your Mac. The only exception they make is the missing
   quarantine mark on your own copy (step 3).

## After re-signing

- The Keychain items of the original signature are out of reach for the re-signed app. Enter your license key
  again and sign in to your Emby server again. macOS may ask once whether the app may access its data.
- Updates through Sparkle replace your build with the official one. Relink again after an update.
