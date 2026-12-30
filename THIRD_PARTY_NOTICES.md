# Third-party notices

QBooster is MIT-licensed (`LICENSE`). This file lists the third-party code that is ported or vendored in this repository, with each source's licence and copyright notice, and the software and assets with other licences that travel with some builds or test fixtures.

## Code in the repository

### QB64-PE (libqb and the code qb64pe generates)

Source: https://github.com/QB64-Phoenix-Edition/QB64pe, version 4.5.0 (`internal/c/libqb.cpp`, `internal/c/libqb/`, and the C++ that `source/qb64pe.bas` generates). Licence: MIT (`licenses/license_qb64.txt` of that repository, "License of QB64-PE runtime"; `licenses/README.md` lists it as covering `internal/c/libqb.cpp`, `internal/c/libqb/` and `internal/c/qbx.cpp`).

Where it is ported: the runtime's behaviour follows libqb throughout, and these files are ports of its code and say so in a header carrying this notice:

- `runtime/core/qbrt_data.c`
- `runtime/core/qbrt_encode.c` (its URL functions, from `internal/support/include/afterlastline.bm`; its Base64, CRC-32, Adler-32 and MD5 code is independent)
- `runtime/core/qbrt_keys.c`
- `runtime/core/qbrt_mem.c`
- `runtime/core/qbrt_mouse.c`
- `runtime/core/qbrt_numfmt.c`
- `runtime/core/qbrt_using.c`
- `runtime/core/qbrt_val.c`
- `runtime/gfx/qbrt_draw.c`
- `runtime/gfx/qbrt_image.c`
- `runtime/gfx/qbrt_lineedit.c`
- `runtime/gfx/qbrt_printstring.c`
- `runtime/gfx/qbrt_putimage.c`
- `runtime/gfx/qbrt_text.c`
- `runtime/gfx/qbrt_window.c`

Other runtime files (for example `runtime/core/qbrt_file.c`, `qbrt_input.c`, `qbrt_error.c`, `qbrt_array.c`, `qbrt_string.c`, `qbrt_gosub.c`) reproduce libqb's logic and error behaviour and cite the libqb functions they follow; `runtime/gfx/qbrt_font_data.c` holds libqb's built-in 8x8 and 8x16 font bitmaps (`file_charset8_raw`, `file_chrset16_raw`) and `runtime/gfx/qbrt_palette_data.c` its default 256-colour and EGA palettes (`file_qb64_pal`, `file_qb64ega_pal`). The same notice applies to all of them.

```
Copyright 2007-2022 Galleon & The QB64 Team
Copyright 2022-2023 QB64 Phoenix Edition Team

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```

### stb_image v2.30 and stb_image_write v1.16

Vendored unchanged in `runtime/gfx/stb/` (the files qb64pe 4.5.0 links; ADR-1042). Source: https://github.com/nothings/stb. Licence: MIT or public domain (the choice of the user; the full text of both alternatives is at the end of each file). Under the MIT alternative:

```
Copyright (c) 2017 Sean Barrett

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### libretro.h

`runtime/backends/libretro/libretro.h`, the libretro API header. Source: https://github.com/libretro/RetroArch. Licence: MIT, which the header states applies to the header only. Notice from the header:

```
Copyright (C) 2010-2024 The RetroArch team

Permission is hereby granted, free of charge,
to any person obtaining a copy of this software and associated documentation files (the "Software"),
to deal in the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software,
and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED,
INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```

### Mbed TLS 3.6.8

Vendored unmodified in `third_party/mbedtls/` (`include/`, `library/` and `LICENSE`, written by `scripts/vendor-mbedtls.sh`; ADR-1505). Source: https://github.com/Mbed-TLS/mbedtls, release `mbedtls-3.6.8` (the 3.6 long-term-support line), tarball `mbedtls-3.6.8.tar.bz2`, SHA-256 `bc54b818e87f49c0b3281dd85d24adaede0e63b4e822e3fbd49c005a38b9595b`. Licence: "Apache-2.0 OR GPL-2.0-or-later" (the SPDX line of every file and the opening of `LICENSE`, which holds both texts); QBooster takes it under Apache-2.0. The release has no `NOTICE` file. Every source file carries "Copyright The Mbed TLS Contributors". Only the configuration (`third_party/mbedtls/qbrt_mbedtls_config.h`, QBooster's own, MIT) and the build rules are QBooster's.

Where it enters: `runtime/backends/http/qbrt_http_mbedtls.c`, the HTTP and HTTPS backend of native Linux builds, which are the default there, and of the Android APK (ADR-1520) and the iOS app (ADR-1521). A program that makes no HTTP call links none of it. A binary that contains it is a combined work under the Apache-2.0 terms, whose text is `third_party/mbedtls/LICENSE`; the licence requires that text to accompany a redistribution. The notice that travels with the one-file Linux download is the text of this section and a pointer to `third_party/mbedtls/LICENSE`; embedding it in the executable is not done yet.

### REVOLUTION

`apps/revolution/REVOLUTI.BAS`, a program written about 1995 by Don Smith, with two lines added in 2026 that let the march take its time; the sound case `conformance/sound/revolution_tune.bas` has its tune. Licence: MIT (`apps/revolution/LICENSE`); its page on the gallery carries the text.

```
MIT License

Copyright (c) 1995 Don Smith

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Assets in the repository

`conformance/assets/sss/` holds unmodified PNG copies from Super-Spaceguy-Shooter (SSS) used as test fixtures. They are not part of QBooster's code and are not covered by `LICENSE`: five are SSS original assets under CC BY-SA 4.0 (attribution: Super-Spaceguy-Shooter, theraccoonbear), and `planet-06-clean.png` is CC0 (Voidweaver.space). Per-file detail: `conformance/assets/sss/README.md`.

## Software that builds bundle or link

These are fetched at build time, never committed, and carry their own licences. A build that bundles them is a combined work under their terms.

| Software | Where it enters | Licence |
|---|---|---|
| RetroArch (v1.22.2, `tools/switch/retroarch.ref`) | the Switch `.nro`, which runs QBooster's libretro core inside it | GPL-3.0: `COPYING` at tag `v1.22.2` is the GNU GPL version 3 |
| Super-Spaceguy-Shooter (pinned by `sss.ref`) | the SSS game builds | GPL-3.0: GitHub reports the `LICENSE` of `theraccoonbear/Super-Spaceguy-Shooter` as GPL-3.0 (its assets carry their own licences) |
| SDL2 | the `sdl2` backend and the builds that use it | zlib: `LICENSE.txt` at upstream tags `release-2.32.10` and `release-2.28.5` (the versions ADR-1379 names for the Wii U, Wii and GameCube packages) is the zlib licence, Copyright (C) 1997-2025 and 1997-2023 Sam Lantinga; the dev image's `libsdl2-dev` 2.30.0+dfsg-1ubuntu3.1 lists zlib/libpng for the main code in its Debian copyright file, with other licences for some bundled parts. devkitPro's ports (`switch-sdl2` and others) are forks whose own licence files were not read |
| libcurl | `make HTTP=curl` builds | curl licence: the dev image's `libcurl4-openssl-dev` 8.5.0-2ubuntu10.16 lists `License: curl` for all of upstream (Copyright 1997-2022 Daniel Stenberg et al.); upstream `COPYING` is the same permissive notice. It links OpenSSL, whose licence is not covered here |

The desktop downloads of SSS (macOS, Linux and Steam Deck; ADR-1462) link SDL2 2.32.10 statically, built unchanged from its release source (`SDL2-2.32.10.tar.gz`, SHA-256 `5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165`). The zlib licence permits static linking and redistribution in binary form: its notice must stay with source distributions, and an acknowledgment in a product's documentation is appreciated but not required.

Not listed as linked: FFmpeg. devkitPro's `switch-ffmpeg` portlib (FFmpeg 7.1) is configured `--enable-gpl` and its PKGBUILD declares `license=('GPL')`, and it is present in the devkitA64 image, but RetroArch v1.22.2's `Makefile.libnx` does not set `HAVE_FFMPEG`, so the `.nro` built from it does not link FFmpeg. A build that does enable it takes on FFmpeg's GPL terms.

The toolchains' own runtime libraries (devkitPro, vitasdk, Emscripten) are listed per artifact in the next section.

## Shipped artifacts

What each artifact CI uploads (`.github/workflows/ci.yml`) links or bundles. Facts come from the build scripts, the pinned toolchain images (`scripts/dev.sh` with `QBOOSTER_DEV_TARGET`), the CI-built `.nro` files (`strings`), and upstream licence files at the pinned tag or version. Entries marked "unverified" were not established; no link map or `nm` of a shipped binary was available except where stated. Static archives contribute only the members a program references, so "on the link line" is weaker than "linked": the evidence column says which.

### Common to every `sss-*` artifact

| Component | Version | Licence | Source of the fact |
|---|---|---|---|
| QBooster runtime (`libqbrt.a`) and the C that qbooster generates | this repository | MIT (`LICENSE`), with the notices above for the QB64-PE ports, `stb_image`, `stb_image_write` (`runtime/gfx/qbrt_stb.c` compiles both) and the libqb font data (`runtime/gfx/qbrt_font_data.c`; its header names the libqb arrays, and QB64-PE's MIT licence is the one recorded above) | repository; QB64-PE licence read in the first section |
| Super-Spaceguy-Shooter (SSS) program, translated to C | pinned by `sss.ref` (`3588875674207e0417d4c73a7640b2afcb4648c7`) | GPL-3.0 (`LICENSE` of `theraccoonbear/Super-Spaceguy-Shooter`, as in the table above) | `sss.ref`; the SSS checkout's `LICENSE` |
| SSS assets (music, models, PNGs, narrators, `cmudict-0.txt`) | same pin | the game's own about text (`assets/gametext.txt`) and the table "Asset credits" of its `README.md` credit Voidweaver.space (planet imagery, CC0), OpenAI's ChatGPT (title and emperor art; the README refers to OpenAI's usage policy) and the CMU Pronouncing Dictionary ("Copyright (C) 1993-2015 Carnegie Mellon University", BSD-style notice in the README and in the head of `cmudict-0.txt`). The README puts the other art, writing and audio, as original assets, under CC BY-SA 4.0. Per-asset provenance beyond those texts is unverified | at the pin: `assets/gametext.txt`, block `about`; `README.md`, "Asset credits"; head of `assets/cmudict-0.txt` |

An `sss-*` artifact is therefore a combined work containing GPL-3.0 code. Source for it is: QBooster at the commit of the CI run that built it (https://github.com/theraccoonbear/QBooster) and SSS at the commit in `sss.ref` (https://github.com/theraccoonbear/Super-Spaceguy-Shooter). The page published at `apps/sss/` (artifact `site`) can be built from a newer commit of SSS: its `credits.html`, the gallery's card and `apps.json` name it ([ADR-1773](docs/adr/1773-the-published-sss-follows-master.md)). The artifacts do not carry licence texts inside them (the `sss-switch` directory holds no licence, readme or notice file); this file is the notice for them.

The public `nightly` release (ADR-1506) republishes these artifacts under stable names (the tree artifacts as tar.gz archives) with release notes that give the QBooster, SSS and RetroArch source commits above; it adds no component of its own.

### sss-switch (RetroArch `.nro` with QBooster's libretro core)

Built by `scripts/switch-nro.sh` (ADR-1382) in the devkitA64 image pinned by `tools/switch/devkita64.ref` (`devkitpro/devkita64:20260219`, digest prefix `1fc388c3`). Directory contents: `switch/sss.nro`, `switch/sss/sss.args` and `switch/sss/assets/` (SSS data).

GPL obligation: RetroArch is GPL-3.0 and is the program the `.nro` is. Its source is https://github.com/libretro/RetroArch at tag `v1.22.2`, commit `69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576` (`tools/switch/retroarch.ref`; `git ls-remote` returns that commit for the tag). The build exports that tree unmodified (`git archive`) and adds QBooster's core as `libretro_libnx.a`. Whether each RetroArch file says "version 3 only" or "or later" was not checked.

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| RetroArch | v1.22.2 (`69a4f0ea`) | GPL-3.0: `COPYING` is "GNU GENERAL PUBLIC LICENSE Version 3, 29 June 2007" | it is the program; `1.22.2` is in the `.nro`'s strings | `COPYING` at that commit |
| QBooster core, runtime, generated SSS C | this repository | MIT; SSS part GPL-3.0 | linked via `libretro_libnx.a` | repository |
| RetroArch built-in zlib | 1.2.8 (string in the `.nro`) | zlib licence (`libretro-common/include/compat/zlib/zlib.h`) | `HAVE_BUILTINZLIB=1` in `Makefile.libnx` | RetroArch tree |
| RetroArch vendored code: rcheevos | at the tag | MIT, "Copyright (c) 2018 RetroAchievements.org" (`deps/rcheevos/LICENSE`) | `rc_*` strings in the `.nro` | RetroArch tree |
| RetroArch vendored code: ibxm | at the tag | BSD-style, "Copyright (c) 2015, Martin Cameron" (`deps/ibxm/licence.txt`) | replay string in the `.nro` | RetroArch tree |
| RetroArch vendored code: libchdr | at the tag | BSD-style notice in the head of `libretro-common/formats/libchdr/libchdr_chd.c` ("Copyright Aaron Giles"); only the head of the file was read | "cdlz (CD LZMA)" string in the `.nro` | RetroArch tree |
| RetroArch vendored code: stb_vorbis, dr_mp3, 7-Zip/LZMA SDK | at the tag | `dr_mp3.h`: public domain or Unlicense dedication (minimp3 part: CC0). 7-Zip: version 19.00, licence text not read. `stb_vorbis`: not read | `HAVE_STB_VORBIS`, `HAVE_DR_MP3`, `HAVE_7ZIP` in `Makefile.libnx`; stb_vorbis path in the `.nro` strings | RetroArch tree |
| Mozilla CA bundle (`libretro-common/net/cacert.h`, as data) | extract dated 7 Jun 2017 | no licence text in the file (Mozilla certificate data); unverified | 156 `BEGIN CERTIFICATE` lines in the `.nro` | RetroArch tree; the `.nro` |
| libnx | 4.12.0-1 | ISC: `LICENSE.md` at `v4.12.0`, "Copyright 2017-2018 libnx Authors" | `-lnx`, `-specs=.../libnx/switch.specs`; `libnx_audren` in the `.nro` | switchbrew/libnx tag `v4.12.0` |
| switch-mesa (EGL, GLES, nouveau driver, libglapi) | 20.1.0-5 (Mesa 20.1.0-rc3) | MIT, "Copyright (C) 1999-2007 Brian Paul" (`docs/license.html`); Khronos headers and Boost c11 threads have their own notices; the SGI B licence applies only to `src/glx`, not linked | `-lEGL -lglapi`; "Mesa 20.1.0-rc3" in the `.nro` | `mesa-20.1.0-rc3.tar.xz` (digest matches the PKGBUILD) |
| libdrm_nouveau | 1.0.1-2 | MIT, "Copyright 2012 Red Hat Inc." | `-ldrm_nouveau`; nouveau firmware path in the `.nro` | devkitPro/libdrm_nouveau tag `v1.0.1` |
| mbedTLS (switch-mbedtls) | 2.28.10-1 | "Apache-2.0 OR GPL-2.0-or-later" (`/opt/devkitpro/portlibs/switch/licenses/switch-mbedtls/LICENSE` in the image) | `mbedtls-2.28.10/library/ssl_*.c` paths in the `.nro` | the image |
| newlib (libc, libm, libpthread, libsysbase) | 4.6.0.20260123-4 | a collection of per-file licences, mostly BSD-3-Clause: `COPYING.NEWLIB` (opens "The newlib subdirectory is a collection of software from several sources") and `COPYING.LIBGLOSS`. Its LGPL notices (21, 22) are marked for `*-linux*` and `i[3456]86-*-linux*` targets only; whether any such file is in this `libc.a` was not checked. devkitPro's libsysbase patch has no licence file that was found | newlib source paths (`dtoa.c`, `mprec.c`) in the `.nro` | `newlib-4.6.0.20260123.tar.gz` (digest matches the PKGBUILD) |
| libgcc, libstdc++ | GCC 15.2.0 | GPL-3.0-or-later with the GCC Runtime Library Exception 3.1 (`COPYING.RUNTIME`, "Version 3.1, 31 March 2009") | `std::vector` and `std::deque` messages in the `.nro`; `libgcc.a` is implicit in every link | `libgcc2.c` and `COPYING.RUNTIME` at `releases/gcc-15.2.0` |

Not linked (evidence: not in `Makefile.libnx` `HAVE_*` set or absent from the `.nro`'s strings; not proven by a link map): FFmpeg (GPL, see above), libvpx, libopus, liblzma, libbz2, libpng, portlib zlib (all named on the `-l` line), libcurl, hidapi. `devkitA64` gcc, binutils and `switch-tools` (`nacptool`, `elf2nro`, ISC) are build tools and are not shipped.

### sss-switch-native (`.nro` over the SDL2 backend)

Built by `scripts/switch-app.sh` (ADR-1383, ADR-1414) in the same image. Assets are packed in the `.nro`'s RomFS. The default icon is libnx's `default_icon.jpg` (its licence was not read: unverified).

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| QBooster runtime and generated SSS C | this repository | as above | `qbrt` and `stbi__` strings in the `.nro` | repository |
| SDL2 (devkitPro `switch-sdl2`) | 2.28.5-4 (SDL2-2.28.5 plus devkitPro's patch) | upstream `LICENSE.txt` at `release-2.28.5` is the zlib licence, "Copyright (C) 1997-2023 Sam Lantinga". The pacman metadata of the port says `LGPL`, which does not match upstream and was not reconciled; the patch's new Switch files showed no licence headers | `libSDL2.a` on the link line (`sdl2-config --static-libs`); `SDL2-2.28.5/src/video/switch` paths in the `.nro` | upstream tag; pacman metadata in the image |
| Code vendored in SDL2 2.28.5 | same | `src/libm`: Sun Microsystems fdlibm ("Copyright (C) 1993 by Sun Microsystems, Inc." permission notice); `src/stdlib/SDL_malloc.c`: public domain (Doug Lea); `src/hidapi`: GPL-3.0, BSD or original HIDAPI licence at the user's choice | members exist in `libSDL2.a`; whether they reach the `.nro` is unverified | SDL tree |
| libnx, switch-mesa, libdrm_nouveau, newlib, libgcc, libstdc++ | as in sss-switch | as in sss-switch | `-lEGL -lstdc++ -lglapi -ldrm_nouveau -lnx`; Mesa, nvmap and libstdc++ strings in the `.nro` | as above |

No mbedTLS, libpng, zlib, FFmpeg or freetype strings are in this `.nro` (the PNG decoder is `stb_image`).

### sss-vita (RetroArch `.vpk`)

Built by `scripts/vita-vpk.sh` (ADR-1430) in vitasdk's image pinned by `tools/vita/vitasdk.ref` (`vitasdk/vitasdk:latest@sha256:0b197841...`). The `.vpk` holds `eboot.bin` and `sce_sys/param.sfo`, everything statically linked into the eboot; `data/sss/` holds SSS data. Evidence below is from a linker map of a RetroArch build with the dummy core in place of QBooster's (`HAVE_STATIC_DUMMY=1`) in the pinned image, not from the CI artifact itself.

GPL obligation: as for sss-switch (RetroArch `v1.22.2`, commit `69a4f0ea`, the same `retroarch.ref`). RetroArch vendors Pigs-In-A-Blanket for the Vita (`deps/Pigs-In-A-Blanket/LICENSE`: GPL-3.0). Two LGPL components are statically linked (below); their relinking terms were not assessed here.

| Component | Version | Licence | Linked: evidence (linker map) | Source of the fact |
|---|---|---|---|---|
| RetroArch | v1.22.2 (`69a4f0ea`) | GPL-3.0 (`COPYING`) | its objects | tag source |
| Pigs-In-A-Blanket (vendored) | at the tag | GPL-3.0; `sha1.c` by Steve Reid, public domain | `deps/Pigs-In-A-Blanket/src` x5; `libScePiglet_stub.a` generated from its `nids.yml` | tag source |
| rcheevos, 7-Zip/LZMA SDK, yxml | at the tag | MIT ("Copyright (c) 2018 RetroAchievements.org"); public domain (Igor Pavlov); MIT ("Copyright (c) 2013-2014 Yoran Heling") | loaded from `deps/` | tag source |
| libretro-common | at the tag | per-file MIT text (`file_path.c`, `reverb.c`, `eq.c` read) | loaded | tag source |
| snes_ntsc 0.2.2 (`blargg_ntsc_snes.o`) | at the tag | LGPL-2.1 or later, "Copyright (C) 2006-2007 Shay Green" | loaded | tag source |
| other RetroArch video filters (27 objects) | at the tag | GPL-3.0-or-later headers (`2xsai.c` read) | loaded | tag source |
| stb_truetype 1.06, stb_rect_pack 0.06 | at the tag | public domain | included per the build's `.depend` files | tag source |
| stb_vorbis | at the tag | no licence text in the header: unverified | included per `.depend` | tag source |
| vitasdk newlib (`libc.a`, `libm.a`, `crt0.o`) | commit `64aa7aa3` (image `version_info.txt`) | per-file collection: `COPYING.NEWLIB` (56 notices) | 1394 and 280 member references | vitasdk/newlib at that commit |
| pthread-embedded (`libpthread.a`) | `11d2e572` | LGPL-2.0 or later overall (README); Vita patches MIT (`COPYING.vita`, "Copyright (c) 2016 Davee") | 330 member references | upstream files |
| zlib | 1.4-1 | zlib licence (`zlib.h`, "Copyright (C) 1995-2026 Jean-loup Gailly and Mark Adler") | 63 member references | the image |
| libgcc | GCC 15.2.0 | GPL-3.0-or-later with the GCC Runtime Library Exception 3.1 (read upstream; the image has no copy) | 90 member references (division, soft-float, unwind) | `COPYING.RUNTIME` at `releases/gcc-15.2.0` |
| vitasdk system stubs (`libSce*_stub.a`) and headers | vita-headers `ebc8f4f7`, vita-toolchain `c527abce` | MIT ("Copyright 2017 vitasdk"; "Copyright (c) 2015 Sergi Granell / Danielle Church") | import tables, many member references | upstream files |
| taiHEN stub (`libtaihen_stub.a`) | package taihen 0.11-1 | MIT if built from yifanlu/taiHEN v0.11 ("Copyright (c) 2016 Yifan Lu"); that the package comes from that repository is unverified | 36 member references | upstream file |

Not linked: libpng (named on the link line, zero members), libstdc++ (zero members), vitaGL, vitashark, SDL2 and libvita2d. The qemu image used by `vita-newlib` is a test tool and is not in the `.vpk`.

### sss-vita-native (`.vpk` over the SDL2 backend)

Built by `scripts/vita-app.sh` (ADR-1442) in the same vitasdk image as sss-vita. The `.vpk` holds `eboot.bin`, `sce_sys/param.sfo` and `assets/` (SSS data); everything else is statically linked into the eboot. There is no RetroArch in it. Evidence below is the link line (`sdl2-config --static-libs` and the package metadata in the image) and the linked ELF's symbols (`arm-vita-eabi-nm`, `-objdump`) of a local build; the CI artifact itself was not inspected.

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| QBooster runtime and generated SSS C | this repository | as above | `qbrt_` symbols in the ELF | repository |
| SDL2 (vitasdk `sdl2_vitagl`) | 2.32.8-2 | zlib: `/usr/local/vitasdk/arm-vita-eabi/share/licenses/SDL2/LICENSE.txt` in the image, "Copyright (C) 1997-2025 Sam Lantinga"; the package's `%LICENSE%` is `Zlib` | `libSDL2.a` on the link line; `SDL_VITA_JoystickDriver` and `VITA_PollTouch` in the ELF's inputs | the image |
| vitaGL | `0.0.0.r1574.ga226645-1` (package) | LGPL-3.0 as GitHub reports it for `Rinnegatamante/vitaGL` (`COPYING`); the file's text was not read and the package metadata has no licence field | `-lvitaGL` on the link line; its C++ needs `-lstdc++` to link | GitHub API; the image |
| vitaShaRK | 1.7-1 | LGPL-3.0: `LICENSE` of `Rinnegatamante/vitaShaRK` read (opens "GNU LESSER GENERAL PUBLIC LICENSE Version 3, 29 June 2007"); that the package is built from that repository's master is unverified | `-lvitashark` | upstream file |
| libmathneon | `0.0.0.r11.g0faab81-1` (package) | unverified: `Rinnegatamante/math-neon` reports no licence to GitHub and a `LICENSE` file was not found at master | `-lmathneon`; `sincosf_neon_hfp`, `tanf_neon_hfp` in the ELF | package metadata |
| SceShaccCgExt | 1.0.1-2 | LGPL-2.1: `LICENSE` of `bythos14/SceShaccCgExt` read (opens "GNU LESSER GENERAL PUBLIC LICENSE Version 2.1, February 1999"); that the package is built from that repository's master is unverified | `-lSceShaccCgExt` | upstream file |
| taiHEN stub, vitasdk system stubs, vitasdk newlib, pthread-embedded, zlib, libgcc | as in sss-vita | as in sss-vita | `-ltaihen_stub`, `-lSce*_stub`, `-lpthread` on the link line | as in sss-vita |
| libstdc++ | GCC 15.2.0 | GPL-3.0-or-later with the GCC Runtime Library Exception 3.1, as for the Switch entries | `-lstdc++` added by `scripts/vita-app.sh` because vitaGL's objects need it | link failure without it |

The `.vpk` does not contain `libshacccg.suprx`. vitaGL's shader compiler needs it on the console, extracted from the system by the person who installs the app (vitaGL's README, as ADR-1430 records; not checked on a device). Whether the LGPL components' relinking terms are met by a statically linked eboot was not assessed here.

### web (Emscripten build)

Built by `scripts/web-build.sh` (ADR-1064, ADR-1066) in the image from `tools/container/install-emscripten-image.sh` (Emscripten 7.0.5, release `0c579737`). Output: `index.html`, `page.js`, `config.js`, `jspi/` and `asyncify/` (`NAME.js`, `NAME.wasm`), `NAME.data` and `NAME.data.js` (SSS assets), `sizes.txt`. The browser backend does not use SDL. Linking evidence is from `emcc -v` on a stand-in program, not from the real `.wasm`; which archive members are pulled is unverified.

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| Emscripten runtime JS (generated glue, `src/lib/*.js` such as `libidbfs.js`) | 7.0.5 | "available under 2 licenses, the MIT license and the University of Illinois/NCSA Open Source License", Copyright (c) 2010-2014 Emscripten authors (`LICENSE`); `libidbfs.js` header "SPDX-License-Identifier: MIT" | bundled in the generated JS | `/opt/emsdk/install/emscripten/LICENSE` in the image |
| Node-derived path code | 7.0.5 | MIT, "Copyright Joyent, Inc. and other Node contributors" (named in the Emscripten `LICENSE`) | whether it enters the output for `ENVIRONMENT=web` is unverified | the same |
| musl libc (with libm) | bundled in Emscripten | MIT, "Copyright (c) 2005-2020 Rich Felker, et al."; the same `COPYRIGHT` lists TRE (2-clause BSD), Sun Microsystems, David Schultz, Steven G. Kargl, Bruce D. Evans, Stephen L. Moshier and Arm Limited math code, and Lynn Ochs's smoothsort | `-lc` on the wasm-ld line; the members pulled are unverified | `system/lib/libc/musl/COPYRIGHT` in the image |
| dlmalloc | 2.8.6 | public domain / CC0 (`system/lib/dlmalloc.c` header) | `-ldlmalloc` on the link line | the image |
| compiler-rt builtins | LLVM tree bundled in Emscripten | Apache-2.0 with LLVM Exceptions (`LICENSE.TXT`), legacy University of Illinois/NCSA and MIT dual licence for older files | `-lclang_rt.builtins` | the image |
| Emscripten C libraries (`libemcc`, `libhtml5`, `libal`, `libstubs`, `libnoexit`, `libsockets`, `libGL-getprocaddr`) | 7.0.5 | the Emscripten licence above (per-file headers not read except `emmalloc.c`) | named on the link line | `emcc -v` in the image |
| SSS assets | as above | as above | `NAME.data` | as above |

Not linked on the C link line: libc++, libc++abi and libunwind (Apache-2.0 with LLVM Exceptions; present in the Emscripten tree), unverified for the real build.

### web-app-ide (the browser IDE, on the Pages site only)

Built by `scripts/web-ide.sh` and `scripts/web-ide-publish.sh` (ADR-1711, ADR-1767). The licence texts below are in the page itself, in `licenses/`, and linked from its `credits.html`.

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| QB64-PE's IDE and compiler front end (`source/qb64pe.bas` and what it includes), translated to C with a few lines added, and 13 support files as they are | 4.5.0 | MIT, "Copyright 2007-2022 Galleon & The QB64 Team", "Copyright 2022-2023 QB64 Phoenix Edition Team" | it is the page's program; the files are listed in `tools/web-ide/stage.sha256` | ADR-1767; `licenses/license_qb64.txt` of the install |
| `gl.h` of the MinGW-w64 runtime, one of those files | in QB64-PE 4.5.0 | public domain, no copyright | `tools/web-ide/stage.sha256` | the file's head |
| QBooster's runtime, translator and page; the kit's Emscripten libraries, musl and LLVM runtime parts | this repository; the pinned emsdk | as for `web` above | `run/files.json` of the page | `scripts/web-kit.sh` |
| Clang and LLD (LLVM's code generator and its support library in them), compiled to WebAssembly, used by the page to build programs | llvm-project `57e4f60633e86b57c995d8415ee79b26f9f30c7c`, unchanged | Apache-2.0 with LLVM Exceptions; in the support library also BLAKE3 (CC0 or Apache-2.0), the regular expressions (BSD, Henry Spencer), ConvertUTF, the names of the Unicode characters (Unicode's licences), xxHash (BSD 2-clause), regstrlcpy (ISC), MD5 (Alexander Peslyak's short permissive licence) | `scripts/web-llvm.sh`; the page's `licenses/compiler/manifest.json` | the texts are taken from the sources of that commit by the build and are in `licenses/compiler/` |
| Emscripten's glue, its C library with musl and dlmalloc, compiler-rt, libc++ and libc++abi in that compiler | the pinned emsdk (7.0.5) | MIT or University of Illinois/NCSA; musl's MIT with the parts its `COPYRIGHT` lists; dlmalloc: public domain / CC0; Apache-2.0 with LLVM Exceptions | the link of `scripts/web-llvm.sh` | the same |
| The compiler's own headers for C, in the kit | llvm-project, the same commit | Apache-2.0 with LLVM Exceptions | `kit/clang/include` in `run/files.json` | `licenses/kit/LLVM.txt` |

### sss-apk (Android)

Built by `scripts/android-build.sh` (ADR-1072) from the pinned inputs in `tools/container/install-android-image.sh`: NDK r29 (`29.0.14206865`, SHA-256 `4abbbcdc...`), SDL2 `2.32.10` (SHA-256 `5f5993c5...`; both digests were re-checked against the downloads). The Android image is not present locally, so licence files were read from the downloaded archives and upstream. The APK holds `libmain.so` and `libSDL2.so` per ABI (`arm64-v8a`, `x86_64`), a dex of SDL's Java and `QbrtActivity.java`, and icons; no assets. Since ADR-1520 `libmain.so` contains Mbed TLS.

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| SDL2 (`libSDL2.so`) and SDL's Java side | 2.32.10 | zlib licence, "Copyright (C) 1997-2025 Sam Lantinga" (`LICENSE.txt`); the Java files carry no header (treated as covered by it: unverified) | bundled | SDL tarball |
| SDL hidapi for Android (`src/hidapi/android/hid.cpp`) | 2.32.10 | SDL zlib-style header, "Copyright (C) 2021 Valve Corporation" (the GPL/BSD/original choice in `src/hidapi/LICENSE.txt` applies to the other hidapi backends, not compiled here) | in `Android.mk`; the reason libc++ is linked | `Android.mk`; file header |
| Other third-party-licensed SDL files in `Android.mk`'s globs | 2.32.10 | `imKStoUCS.c` MIT-style (Jamey Sharp, Josh Triplett, Red Hat, Oracle); `SDL_rotate.c` zlib-style (Andreas Schiffler, SDL_gfx); `yuv_rgb_std.c` BSD-3-Clause (Adrien Descamps); `controller_type.c` zlib-style (Valve) | compiled by globs; presence in the final `.so` unverified | file headers |
| SDL launcher icons | 2.32.10 | no licence file found: unverified | bundled | `android-project/` |
| libc++ (static) | NDK r29's LLVM 21 (`clang-r563880c`, base `386af4a5`) | Apache-2.0 with LLVM Exceptions (`libcxx/LICENSE.TXT` at that commit) | `APP_STL=c++_static`; `libc++_static.a` is in the NDK; `libc++_shared.so` is not shipped | NDK `AndroidVersion.txt`; upstream file |
| libc++abi, libunwind, compiler-rt builtins | same | Apache-2.0 with LLVM Exceptions | the NDK files exist; the exact link line was not observed (the downloaded NDK was not run): unverified | NDK archive; upstream files |
| NDK `cpufeatures` | r29 | `NOTICE` says Apache-2.0; `cpu-features.c` carries a BSD-style header; the two disagree | referenced only for 32-bit ARM builds, not for the built ABIs: unverified whether linked | NDK files; `SDL_cpuinfo.c` |
| Mbed TLS (TLS 1.2 and 1.3 client, X.509, PSA crypto subset) | 3.6.8 (as in the Mbed TLS section above) | Apache-2.0 OR GPL-2.0-or-later, taken under Apache-2.0 | linked into `libmain.so` through `build/android/ABI/libqbrt-mbedtls.a`, only the members a program that calls HTTP references (ADR-1520) | `scripts/android-build.sh`; `third_party/mbedtls/LICENSE` |
| The device's root certificates | the device's | not part of the APK | read at run time from `/apex/com.android.conscrypt/cacerts`, else `/system/etc/security/cacerts` (ADR-1520) | `runtime/backends/http/qbrt_http_mbedtls.c` |
| bionic (libc, libm, libdl, liblog, libandroid, OpenSL ES, GLES) | the device's | system, not bundled | `LOCAL_LDLIBS`, `-llog -lm` | build scripts |
| QBooster runtime, SSS | as above | as above | `libmain.so` | as above |

SDL's `src/libm` (Sun fdlibm) is not in `Android.mk`'s source list, and `SDL_malloc.c` compiles to nothing because `HAVE_MALLOC` is defined for Android. `android.jar` is a compile-time stub and is not bundled.

### sss-ios-unsigned-ipa (iOS)

Built by `scripts/ios-build.sh` with `scripts/ios-sdl2.sh` and `scripts/macos-ios-deps.sh` (ADR-1073) on a macOS runner. The IPA holds `Payload/sss.app/sss`, `Info.plist` and `PkgInfo`; SSS data is embedded in the C. Nothing here was inspected on a built binary (no `otool` output was available).

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| SDL2 (`libSDL2.a`, `libSDL2main.a`) | 2.32.10 (SHA-256 `5f5993c5...`) | zlib licence (as above); `SDL_uikit_main.c` is public domain | static (`-DSDL_STATIC=ON -DSDL_SHARED=OFF`) | `ios-sdl2.sh`; SDL tarball |
| SDL's vendored files | 2.32.10 | as in sss-apk, plus `src/libm` (Sun fdlibm) and `src/hidapi/ios/hid.m` (Valve, zlib-style) | in SDL's CMake source globs; presence in the executable unverified | `CMakeLists.txt`; file headers |
| Mbed TLS (TLS 1.2 and 1.3 client, X.509 parsing, PSA crypto subset) | 3.6.8 (as in the Mbed TLS section above) | Apache-2.0 OR GPL-2.0-or-later, taken under Apache-2.0 | static, in `libqbrt-mbedtls.a`, only the members a program that calls HTTP references (ADR-1521); root certificates are the OS's, judged through Security.framework, not read from a file | `Makefile`; `qbrt_http_trust_apple.c` |
| Apple frameworks (CoreVideo, CoreAudio, AudioToolbox, AVFoundation, CoreBluetooth, CoreGraphics, CoreMotion, Foundation, GameController, Metal, OpenGLES, QuartzCore, UIKit, CoreHaptics, plus Security and CoreFoundation for HTTPS, ADR-1521) and libSystem | Xcode on the runner (not pinned in the repository) | Apple SDK terms; system, not bundled | listed in ADR-1073 from `sdl2-config --static-libs` | ADR-1073 |
| QBooster runtime, SSS | as above | as above | the executable | as above |

### sss-linux-x86_64 (one executable in a tarball, ADR-1462, ADR-1505)

Built by `scripts/steamdeck-sdl2.sh` and `scripts/steamdeck-pack.sh` (ADR-1380, ADR-1462) in Valve's Steam Runtime 3 "sniper" SDK image (`steamrt/sniper/sdk:3.0.20261209.273065`, digest prefix `538467fc`). The tarball `sss-linux-x86_64.tar.gz` holds one file, `sss`: no launcher, `lib/` directory or `.args`. SDL2 is linked statically (`-DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_DEPS_SHARED=ON`), so SDL2 itself is not a separate file. `steamdeck-pack.sh` fails if the program needs any library other than libc, libm, libdl, libpthread, librt and the loader, and `single-binary-check.sh --os linux` checks the tarball in CI, so no libcurl, OpenSSL, libstdc++ or libgcc_s is shipped. Contents come from reading the scripts and ADR-1462; no built tarball was inspected for this file.

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| SDL2 (`libSDL2.a`) | 2.32.10 (SHA-256 `5f5993c5...`, re-checked) | zlib licence, "Copyright (C) 1997-2025 Sam Lantinga" (`LICENSE.txt`); the licence permits static linking and does not require shipping its text in a binary | linked statically into `sss`; built by `steamdeck-sdl2.sh` | the scripts; `LICENSE.txt` |
| Mbed TLS (TLS 1.2 and 1.3 client, X.509, PSA crypto subset) | 3.6.8 (SHA-256 of the tarball `bc54b818...`) | Apache-2.0 OR GPL-2.0-or-later, taken under Apache-2.0; text in `third_party/mbedtls/LICENSE`; "Copyright The Mbed TLS Contributors" | statically linked: `HTTP=mbedtls` is the default on native Linux (ADR-1505), and SSS's `curl_qb64` calls reference the backend; only the archive members it needs are linked (`mbedtls_` symbols in `nm`) | `third_party/mbedtls/`, `scripts/vendor-mbedtls.sh` |
| The device's root certificates | the device's | not part of the download | read at run time from `/etc/ssl/certs/ca-certificates.crt` and the other system paths (ADR-1505) | `runtime/backends/http/qbrt_http_mbedtls.c` |
| Code vendored in SDL2 2.32.10 | same | `src/hidapi` (GPL-3.0, BSD or original HIDAPI licence at the user's choice; "Copyright (c) 2010, Alan Ott, Signal 11 Software"); `src/libm` (Sun fdlibm notice); `src/stdlib/SDL_malloc.c` (public domain, Doug Lea); `src/video/yuv2rgb` (BSD-3-Clause, Adrien Descamps); `src/events/imKStoUCS.c` (MIT-style); Wayland protocol XML (MIT-style, Kristian Hoegsberg and others) | in SDL's build globs; which end up as machine code in `sss` is unverified | SDL tarball |
| X11, Wayland, libdecor, PulseAudio, PipeWire, ALSA, libudev, D-Bus, JACK, DRM | the device's | system libraries SDL opens with `dlopen`; not bundled | `steamdeck-sdl2.sh` header; ADR-1380 | ADR-1380 |
| glibc | 2.31-13+deb11u14 in the image | LGPL-2.1 or later; dynamic, supplied by the device | `NEEDED` only | image `/usr/share/doc/libc6/copyright` |
| libgcc (static helper objects) | GCC 10.3.0 (image) | GPL-3.0-or-later with the GCC Runtime Library Exception 3.1 (`/usr/share/doc/libgcc-10-dev/copyright`) | normal gcc behaviour; objects actually linked not inspected: unverified | the image |
| QBooster runtime, SSS | as above | as above | the program | as above |

The archlinux image used to run the tarball in CI contributes nothing to the artifact.

### sss-macos (one executable in a zip)

Built by `scripts/macos-sss.sh` (ADR-1462) on the `macos-latest` runner (arm64; Xcode on the runner, not pinned in the repository). `sss-macos-arm64.zip` holds one file, `sss`, with only the linker's ad hoc signature; deployment target macOS 11.0. SDL2 2.32.10 (SHA-256 `5f5993c5...`) is built from its release source and linked statically through `SDL2_CONFIG`. Homebrew's SDL2 (sdl2-compat over SDL3) is used by the test suites only and is not in the artifact. HTTP is the default `HTTP=curl` (ADR-1509): it links the macOS SDK's libcurl, which at run time is `/usr/lib/libcurl.4.dylib` of the OS; no libcurl is shipped.

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| SDL2 (`libSDL2.a`) | 2.32.10 | zlib licence, as in sss-linux-x86_64 | linked statically | `macos-sss.sh`; ADR-1462 |
| Code vendored in SDL2 | 2.32.10 | as in sss-linux-x86_64 where the macOS build globs compile it (including `src/hidapi/mac`, "Copyright (c) 2010, Alan Ott, Signal 11 Software", under the same choice of licences); which end up in `sss` is unverified | in SDL's build globs | SDL tarball |
| Apple frameworks (CoreVideo, Cocoa, IOKit, ForceFeedback, Carbon, CoreAudio, AudioToolbox, AVFoundation, Foundation, GameController, Metal, QuartzCore, CoreHaptics, AppKit, CoreFoundation, CoreGraphics, CoreServices), `libSystem.B.dylib`, `libobjc.A.dylib` | the runner's macOS | Apple SDK terms; system, not bundled | `otool -L` of the executable in CI run 50070246670 (read from ADR-1462's evidence, not re-read) | ADR-1462 |
| QBooster runtime, SSS | as above | as above | the executable | as above |

### sss-windows-x86_64 (one `sss.exe` in a zip)

Built by `scripts/windows-sss.sh` (ADR-1462) in the CI `windows` job's `sss` part: MSYS2 UCRT64 with MinGW-w64 gcc 16.2.0 (Rev7, Built by MSYS2 project). `sss-windows-x86_64.zip` holds one file, `sss.exe` (22068219 bytes in CI run 50123182642), a console-subsystem program. SDL2 2.32.10 (SHA-256 `5f5993c5...`) is built from its release source with its `configure` script (`--disable-shared --enable-static`) and linked with `-static`, so libgcc and winpthreads, where referenced, are in the executable. HTTP is the default `HTTP=winhttp` (ADR-1509): it imports `winhttp.dll` of Windows; no libcurl or TLS library is shipped. The imports, from `objdump -p` in the CI run before ADR-1509, are Windows' own: ADVAPI32, GDI32, IMM32, KERNEL32, ole32, OLEAUT32, SETUPAPI, SHELL32, USER32, VERSION, WINMM and the `api-ms-win-crt-*` forwarders (convert, environment, filesystem, heap, locale, math, private, runtime, stdio, string, time, utility); no MinGW DLL.

The package facts below are the step summary of that run (`pacman -Qi` of the MinGW-w64 packages the build script lists).

| Component | Version | Licence | Linked or bundled: evidence | Source of the fact |
|---|---|---|---|---|
| SDL2 (`libSDL2.a`) | 2.32.10 | zlib licence, as in sss-linux-x86_64 | linked statically | `windows-sss.sh`; ADR-1462 |
| Code vendored in SDL2 | 2.32.10 | as in sss-linux-x86_64 where the Windows build compiles it; which end up in `sss.exe` is unverified | in SDL's build globs | SDL tarball |
| MinGW-w64 C runtime (`mingw-w64-ucrt-x86_64-crt`) | 14.0.0.r777.g38da246f8-2 | pacman licence field `spdx:ZPL-2.1`; the licence files were not read | the startup objects and import libraries are linked statically (normal MinGW-w64 behaviour; member list not inspected: unverified) | CI step summary |
| MinGW-w64 headers (`mingw-w64-ucrt-x86_64-headers`) | 14.0.0.r777.g38da246f8-2 | pacman licence field `spdx:ZPL-2.1 AND LGPL-2.1-or-later`; compile-time only; licence files not read | compiled in through macros and inline functions only where used: unverified | CI step summary |
| winpthreads (`mingw-w64-ucrt-x86_64-winpthreads`) | 14.0.0.r777.g38da246f8-2 | pacman licence field `spdx:MIT AND BSD-3-Clause` | statically linked by `-static`; the import list names no `libwinpthread-1.dll`; members actually linked not inspected: unverified | CI step summary; `objdump -p` |
| libgcc (GCC runtime objects) | GCC 16.2.0 | GPL-3.0-or-later with the GCC Runtime Library Exception 3.1 (as recorded for GCC elsewhere in this file); the `mingw-w64-ucrt-x86_64-gcc-libs` package did not appear in the step summary's package query, and its licence field was not read: unverified | the import list names no `libgcc_s` DLL; objects linked not inspected | CI step summary; `objdump -p` |
| Windows system DLLs and the Universal CRT forwarders | the user's Windows | Microsoft terms; system, not bundled | `objdump -p` import list | CI run 50123182642 |
| QBooster runtime, SSS | as above | as above | `sss.exe` | as above |

The licence directories that `/ucrt64/share/licenses` lists in the job (`crt`, `gcc`, `headers`, `libgcc`, `libwinpthread`, `winpthreads`, `zlib`, `zstd`) were listed, not read; `zlib` and `zstd` belong to the toolchain and are not linked into `sss.exe` (no zlib or zstd import and no reference in the build; unverified beyond that).

### sss-wiiu (RetroArch `.rpx`/`.elf`)

Built by `scripts/wiiu-rpx.sh` (ADR-1431, PR #456) in the devkitPPC image pinned by `tools/wiiu/devkitppc.ref` (`devkitpro/devkitppc:20261102`, digest prefix `04bab308`). The artifact is `build/wiiu/sss/sd/` (`wiiu/apps/sss/sss.rpx`, `sss.elf` for the Homebrew Launcher, SSS data, `sss.args`) plus `fma.txt`. Evidence is from `Makefile.wiiu` and a linker map of a RetroArch build with the dummy core in place of QBooster's (`HAVE_STATIC_DUMMY=1`) in the pinned image, read from the PR branch; it is not from the CI artifact. The file was written from the PR branch and applies once #456 is on main.

GPL obligation: as for sss-switch (RetroArch `v1.22.2`, commit `69a4f0ea`, GPL-3.0; the `.rpx` is converted by RetroArch's own `elf2rpl`, built from source and not shipped).

| Component | Version | Licence | Linked: evidence (linker map) | Source of the fact |
|---|---|---|---|---|
| RetroArch and its Wii U port | v1.22.2 (`69a4f0ea`) | GPL-3.0 (`COPYING`) | `wiiu/main.o`, `wiiu/system/*`, `wiiu/fs/*`, `wiiu/hbl.o` loaded | tag source; map |
| QBooster core, runtime, generated SSS C | this repository | as above | via `libretro_wiiu.a` | repository |
| devkitPPC newlib (`libc.a`, `libm.a`, `libsysbase.a`, crt files) | 4.6.0.20260123-4 | per-file collection: `COPYING.NEWLIB` in the upstream tarball opens "The newlib subdirectory is a collection of software from several sources". The image has no licence file for it and devkitPro's patch was not read: unverified | 1386, 471 and 321 member references | `newlib-4.6.0.20260123.tar.gz`; map |
| libgcc, libstdc++ | GCC 16.2.0-1 | GPL-3.0-or-later with the GCC Runtime Library Exception 3.1 (`COPYING.RUNTIME` at `releases/gcc-16.2.0`; the image has no copy; package metadata `spdx:GPL-3.0-or-later`) | 351 and 1330 member references (libstdc++ through SPIRV-Cross) | upstream file; map |
| zlib (`libz.a`) | 1.3.1-1 | zlib licence (`portlibs/ppc/licenses/ppc-zlib/LICENSE`, "(C) 1995-2022 Jean-loup Gailly and Mark Adler") | 199 member references | the image; map |
| SPIRV-Cross (vendored in RetroArch `deps/`) | at the tag | "Apache-2.0 OR MIT" (`spirv_cross.cpp` header, "Copyright 2015-2021 Arm Limited"); `deps/SPIRV-Cross/LICENSE` is Apache-2.0 | 7 objects loaded | tag source; map |
| libfat (vendored) | at the tag | BSD-style, "Copyright (c) 2006 Michael "Chishm" Chisholm" (`fatfile.c`) | 10 objects loaded | tag source; map |
| libiosuhax (vendored) | at the tag | zlib-style, "Copyright (C) 2016 by Dimok" (`iosuhax.c`) | 3 objects loaded | tag source; map |
| rcheevos, 7-Zip/LZMA SDK, yxml, stb headers, libretro-common, video and DSP filters | at the tag | as in sss-vita (including the LGPL-2.1-or-later `snes_ntsc` filter; filter licences were sampled, not all read) | loaded | tag source; map |

Not linked: libpng (named on the link line, zero members), wut 1.9.2 (zlib licence, `LICENSE.txt` at `v1.9.2`; present in the image only) and `wiiu-sdl2` 2.32.10-2 (pacman licence field says `LGPL`; its licence file was not read: unverified; present in the image only). `wut-tools` 1.3.5 (GPL-2.0 per the image's `COPYING`) and the qemu-ppc image used by the `wiiu-linux` harness are build and test tools and are not shipped. The licence of RetroArch's bundled `wiiu/wut/elf2rpl/main.cpp`, a build tool, is unverified (no header).

Programs that qbooster compiles are the program author's; QBooster's `LICENSE` does not cover them. A program linked with `libqbrt.a` includes the runtime, which is MIT-licensed together with the notices above.
