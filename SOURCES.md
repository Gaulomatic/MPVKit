# Sources of the bundled components

Lumière ships `Libmpv.framework`: one dynamic library that `Sources/BuildScripts/lumiere/relink.sh` links from
MPVKit 1.0.0's static archives (listed in `Sources/BuildScripts/lumiere/archives.txt`), this fork's patched `Libmpv`,
and this fork's build of FFmpeg (MPVKit's configure options plus the `ac3` and `eac3` encoders and the `acompressor` and `alimiter` filters). This file lists every component inside it, its exact version, its license, and where its source code is.
Sparkle, Lumière's updater, is listed at the end.

The versions are the ones MPVKit 1.0.0 builds: `Sources/BuildScripts/XCFrameworkBuild/main.swift` names each
dependency build repository release (`mpvkit/*-build`), and that repository's
`Sources/BuildScripts/XCFrameworkBuild/main.swift` at the release tag names the upstream tag it clones.

## Source offer (LGPL components)

The release [`1.0.0-lumiere.6`](https://github.com/Gaulomatic/MPVKit/releases/tag/1.0.0-lumiere.6) carries one
source archive per LGPL component and the build recipe of each dependency build repository that built one, at the
tag MPVKit 1.0.0 uses (`<repository>-<tag>.tar.gz`), all produced by `Sources/BuildScripts/lumiere/collect-sources.sh`,
with SHA-256 sums in `SHA256SUMS`. Together with the build scripts and patches in this repository at that tag, they
are the complete recipe for the LGPL parts of `Libmpv.framework`. `RELINKING.md` explains how to rebuild them and
relink the framework.

| Component | Version | License | Source (release asset) | Build recipe |
|---|---|---|---|---|
| mpv | 0.41.0 | LGPL-2.1-or-later (`-Dgpl=false`) | `mpv-0.41.0.tar.gz` + `mpv-0.41.0-patches.tar.gz` (MPVKit's and Lumière's patches) | this repository, `Sources/BuildScripts/XCFrameworkBuild/main.swift`, `Sources/BuildScripts/patch/libmpv` |
| FFmpeg (libavcodec, libavdevice, libavfilter, libavformat, libavutil, libswresample, libswscale) | n8.1.2 | LGPL-3.0-or-later (`--enable-version3`, no `--enable-gpl`) | `FFmpeg-n8.1.2.tar.gz` | this repository, `Sources/BuildScripts/XCFrameworkBuild/main.swift` (configure flags, including the `ac3` and `eac3` encoders and the `acompressor` and `alimiter` filters this fork adds; its one source edit, in `libavcodec/videotoolbox.c`, is done by that script) |
| GnuTLS, with its included libtasn1 (LGPL-2.1-or-later) and gnulib's libunistring modules (LGPL-3.0-or-later or GPL-2.0-or-later) | 3.8.11 | LGPL-2.1-or-later | `gnutls-3.8.11.tar.xz` | `gnutls-build-3.8.11.tar.gz` ([mpvkit/gnutls-build 3.8.11](https://github.com/mpvkit/gnutls-build/tree/3.8.11)) |
| Nettle (libnettle, libhogweed) | 3.10 (tag `nettle_3.10_release_20240616`) | LGPL-3.0-or-later or GPL-2.0-or-later | `nettle-3.10.tar.gz` | `gnutls-build-3.8.11.tar.gz` ([mpvkit/gnutls-build 3.8.11](https://github.com/mpvkit/gnutls-build/tree/3.8.11)) |
| GNU MP | 6.2.1 (mirror `alisw/GMP`, tag `v6.2.1`) | LGPL-3.0-or-later or GPL-2.0-or-later | `gmp-6.2.1.tar.gz` | `gnutls-build-3.8.11.tar.gz` ([mpvkit/gnutls-build 3.8.11](https://github.com/mpvkit/gnutls-build/tree/3.8.11)) |
| libbluray, with its embedded libudfread 1.2.0 (LGPL-2.1-or-later) | 1.4.0 | LGPL-2.1-or-later | `libbluray-1.4.0.tar.xz` + `libbluray-1.4.0-0001-fix-no-dadisk.patch`, `libbluray-1.4.0-0002-fix-no-fork-and-exec.patch` | `libbluray-build-1.4.0.tar.gz` ([mpvkit/libbluray-build 1.4.0](https://github.com/mpvkit/libbluray-build/tree/1.4.0)) |
| GNU FriBidi | 1.0.16 | LGPL-2.1-or-later | `fribidi-1.0.16.tar.gz` | `libass-build-0.17.5.tar.gz` ([mpvkit/libass-build 0.17.5](https://github.com/mpvkit/libass-build/tree/0.17.5)) |
| libplacebo, with its submodules (glad, fast_float, Vulkan-Headers, jinja, markupsafe; the permissive parts compiled in are listed below) | 7.360.1 | LGPL-2.1-or-later | `libplacebo-7.360.1.tar.xz` | `libplacebo-build-7.360.1.tar.gz` ([mpvkit/libplacebo-build 7.360.1](https://github.com/mpvkit/libplacebo-build/tree/7.360.1)) |
| uchardet | 0.0.8 | MPL-1.1 or GPL-2.0-or-later or LGPL-2.1-or-later; used under LGPL-2.1-or-later | `uchardet-0.0.8.tar.gz` | `libuchardet-build-0.0.8.tar.gz` ([mpvkit/libuchardet-build 0.0.8](https://github.com/mpvkit/libuchardet-build/tree/0.0.8)) |

The dual-licensed components (Nettle, GNU MP, libunistring) are used under the LGPL-3.0-or-later.

## Permissive components

These need no source offer; the links point at the exact upstream version.

| Component | Version | License | Source | Build recipe |
|---|---|---|---|---|
| OpenSSL (libssl, libcrypto) | 3.3.5 | Apache-2.0 | [openssl/openssl `openssl-3.3.5`](https://github.com/openssl/openssl/tree/openssl-3.3.5) | [mpvkit/openssl-build 3.3.5](https://github.com/mpvkit/openssl-build/tree/3.3.5) |
| libass | 0.17.5 | ISC | [libass/libass `0.17.5`](https://github.com/libass/libass/tree/0.17.5) | [mpvkit/libass-build 0.17.5](https://github.com/mpvkit/libass-build/tree/0.17.5) |
| FreeType | 2.14.3 | FTL (FreeType License; dual-licensed with GPL-2.0-or-later) | [freetype/freetype `VER-2-14-3`](https://github.com/freetype/freetype/tree/VER-2-14-3) | [mpvkit/libass-build 0.17.5](https://github.com/mpvkit/libass-build/tree/0.17.5) |
| HarfBuzz | 14.2.0 | MIT ("Old MIT") | [harfbuzz/harfbuzz `14.2.0`](https://github.com/harfbuzz/harfbuzz/tree/14.2.0) | [mpvkit/libass-build 0.17.5](https://github.com/mpvkit/libass-build/tree/0.17.5) |
| libunibreak | 6.1 | Zlib | [adah1972/libunibreak `libunibreak_6_1`](https://github.com/adah1972/libunibreak/tree/libunibreak_6_1) | [mpvkit/libass-build 0.17.5](https://github.com/mpvkit/libass-build/tree/0.17.5) |
| MoltenVK | 1.4.2 | Apache-2.0 | [KhronosGroup/MoltenVK `v1.4.2`](https://github.com/KhronosGroup/MoltenVK/tree/v1.4.2) | [mpvkit/moltenvk-build 1.4.2](https://github.com/mpvkit/moltenvk-build/tree/1.4.2) |
| SPIRV-Cross (in MoltenVK) | `6c09849f` | Apache-2.0 | [KhronosGroup/SPIRV-Cross](https://github.com/KhronosGroup/SPIRV-Cross/tree/6c09849fe88c48eaed08413aa022aaa136a3a057) | MoltenVK `ExternalRevisions` |
| SPIRV-Tools (in MoltenVK) | `0d6fd73c` | Apache-2.0 | [KhronosGroup/SPIRV-Tools](https://github.com/KhronosGroup/SPIRV-Tools/tree/0d6fd73ca73830ccab5fa1f00ed5ed40124e2c55) | MoltenVK `ExternalRevisions` |
| SPIRV-Headers (in MoltenVK) | `29981f65` | MIT | [KhronosGroup/SPIRV-Headers](https://github.com/KhronosGroup/SPIRV-Headers/tree/29981f65241605e08b0ede4cfeb999fe3b723c6a) | MoltenVK `ExternalRevisions` |
| Vulkan-Headers (in MoltenVK) | `e3b1eec0` | Apache-2.0 OR MIT | [KhronosGroup/Vulkan-Headers](https://github.com/KhronosGroup/Vulkan-Headers/tree/e3b1eec08173d6b825cd3ac88c885a63b621504a) | MoltenVK `ExternalRevisions` |
| cereal (in MoltenVK) | `a56bad8b` | BSD-3-Clause | [USCiLab/cereal](https://github.com/USCiLab/cereal/tree/a56bad8bbb770ee266e930c95d37fff2a5be7fea) | MoltenVK `ExternalRevisions` |
| shaderc (libshaderc_combined) | 2025.5 | Apache-2.0 | [google/shaderc `v2025.5`](https://github.com/google/shaderc/tree/v2025.5) | [mpvkit/libshaderc-build 2025.5.0](https://github.com/mpvkit/libshaderc-build/tree/2025.5.0) |
| glslang (in shaderc) | `7a47e253` | BSD-3-Clause, BSD-2-Clause, MIT, Apache-2.0, GPL-3.0-or-later with the Bison exception | [KhronosGroup/glslang](https://github.com/KhronosGroup/glslang/tree/7a47e2531cb334982b2a2dd8513dca0a3de4373d) | shaderc `DEPS` |
| SPIRV-Tools (in shaderc) | `262bdab4` | Apache-2.0 | [KhronosGroup/SPIRV-Tools](https://github.com/KhronosGroup/SPIRV-Tools/tree/262bdab48146c937467f826699a40da0fdfc0f1a) | shaderc `DEPS` |
| SPIRV-Headers (in shaderc) | `b824a462` | MIT | [KhronosGroup/SPIRV-Headers](https://github.com/KhronosGroup/SPIRV-Headers/tree/b824a462d4256d720bebb40e78b9eb8f78bbb305) | shaderc `DEPS` |
| Vulkan-Headers (in libplacebo) | `450bd223` | Apache-2.0 | [KhronosGroup/Vulkan-Headers](https://github.com/KhronosGroup/Vulkan-Headers/tree/450bd2232225d6c7728a4108055ac2e37cef6475) | libplacebo submodule |
| OpenGL and EGL loader generated by glad (in libplacebo) | glad 2.0.8 (`73db193f`) | (WTFPL OR CC0-1.0) AND Apache-2.0 (the Khronos API registries) | [Dav1dde/glad](https://github.com/Dav1dde/glad/tree/73db193f853e2ee079bf3ca8a64aa2eaf6459043); generated during libplacebo's build | libplacebo submodule |
| fast_float (in libplacebo) | 8.2.2 (`97b54ca9`) | Apache-2.0 OR BSL-1.0 OR MIT | [fastfloat/fast_float `v8.2.2`](https://github.com/fastfloat/fast_float/tree/v8.2.2) | libplacebo submodule |
| Little CMS | 2.17 | MIT | [mm2/Little-CMS `lcms2.17`](https://github.com/mm2/Little-CMS/tree/lcms2.17) | [mpvkit/lcms2-build 2.17.0](https://github.com/mpvkit/lcms2-build/tree/2.17.0) |
| libdovi (dovi_tool), with the Rust standard library and its crates (MIT or dual/triple licenses that include MIT) | 3.3.2 | MIT | [quietvoid/dovi_tool `libdovi-3.3.2`](https://github.com/quietvoid/dovi_tool/tree/libdovi-3.3.2) | [mpvkit/libdovi-build 3.3.2](https://github.com/mpvkit/libdovi-build/tree/3.3.2) |
| dav1d | 1.5.3 | BSD-2-Clause | [videolan/dav1d `1.5.3`](https://github.com/videolan/dav1d/tree/1.5.3) | [mpvkit/libdav1d-build 1.5.3](https://github.com/mpvkit/libdav1d-build/tree/1.5.3) |
| LuaJIT (includes Lua 5.1 code) | 2.1.1784580905 (branch `v2.1` at `2460b3ff`) | MIT | [LuaJIT/LuaJIT](https://github.com/LuaJIT/LuaJIT/tree/2460b3ff93a1c955de3d62cfc825de7d68dc272e) | [mpvkit/libluajit-build 2.1.0-fix](https://github.com/mpvkit/libluajit-build/tree/2.1.0-fix) |
| Independent JPEG Group code (in FFmpeg's libavcodec) | as in FFmpeg n8.1.2 | IJG | inside `FFmpeg-n8.1.2.tar.gz` | — |

`libluajit-build` builds the head of LuaJIT's `v2.1` branch; the commit above is the one whose version string
(`LuaJIT 2.1.1784580905`) is in the built library.

## Component under another license

uavs3d is under its own license, the Open-Intelligence Open Source License V1.1 (`COPYING` in its source). Its
conditions apply; see its text.

| Component | Version | License | Source | Build recipe |
|---|---|---|---|---|
| uavs3d | 1.0 | Open-Intelligence Open Source License V1.1 | [uavs3/uavs3d `1.0`](https://github.com/uavs3/uavs3d/tree/1.0) | [mpvkit/libuavs3d-build 1.2.1-fix](https://github.com/mpvkit/libuavs3d-build/tree/1.2.1-fix) |

## Not part of the framework

| Component | Version | License | Source |
|---|---|---|---|
| Sparkle (Lumière's updater, a separate framework), with its bundled bsdiff, sais-lite, ed25519 and SUSignatureVerifier code | 2.10.1 | MIT (bundled code: BSD-2-Clause, MIT, Zlib) | [sparkle-project/Sparkle `2.10.1`](https://github.com/sparkle-project/Sparkle/tree/2.10.1) |

MPVKit's GPL variants (`*-GPL` archives, libsmbclient) are not used.
