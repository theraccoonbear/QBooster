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
- `runtime/gfx/qbrt_printstring.c`
- `runtime/gfx/qbrt_putimage.c`
- `runtime/gfx/qbrt_window.c`

Other runtime files (for example `runtime/core/qbrt_file.c`, `qbrt_input.c`, `qbrt_error.c`, `qbrt_array.c`, `qbrt_string.c`, `qbrt_gosub.c`) reproduce libqb's logic and error behaviour and cite the libqb functions they follow; `runtime/gfx/qbrt_font_data.c` holds libqb's built-in 8x8 and 8x16 font bitmaps (`file_charset8_raw`, `file_chrset16_raw`). The same notice applies to all of them.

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

The toolchains' own runtime libraries (devkitPro, vitasdk, Emscripten) carry the licences recorded in ADR-1379 and ADR-1382.

Programs that qbooster compiles are the program author's; QBooster's `LICENSE` does not cover them. A program linked with `libqbrt.a` includes the runtime, which is MIT-licensed together with the notices above.
