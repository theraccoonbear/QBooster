# ADR-1042: PNG goes through the stb_image and stb_image_write files qb64pe links

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #42, #43, #38; ADR-0009, ADR-0016

## Context

SSS loads 30 embedded PNGs with `_LOADIMAGE(_EMBEDDED$(...), 32, "memory")`, and its render tests save screenshots with `_SAVEIMAGE` and compare them by pixels. The runtime may depend only on a C compiler.

qb64pe 4.5.0 implements both statements in `internal/c/parts/video/image/image.cpp` (`func__loadimage`, `sub__saveimage`). Decoding tries stb_image v2.30 first, then tiny_webp, sg_pcx, qoi, sg_curico and nanosvg; PNG files are always stb_image's. Saving a PNG calls `stbi_write_png` from stb_image_write v1.16 with `stbi_write_png_compression_level = 100`. Both stb files are single-file C libraries under "MIT or public domain", built by qb64pe with no configuration macros (`stb/stb_image.cpp`).

stb_image's PNG path has choices a fresh decoder could make differently: it ignores CRCs, the Adler-32 checksum, `gAMA`, `sRGB` and `cHRM`; it reduces 16-bit samples to their high byte; it scales grey depths below 8 by 0xFF/0x55/0x11 and applies `tRNS` with the same scaling; it rejects a file without IEND.

## Decision

- `runtime/gfx/stb/` holds `stb_image.h` and `stb_image_write.h` copied unchanged from the qb64pe 4.5.0 install. `runtime/gfx/qbrt_stb.c` is the only file that includes them, with `STB_IMAGE_STATIC`, `STB_IMAGE_WRITE_STATIC`, `STBI_ONLY_PNG`, `STBI_NO_STDIO`, `STBI_WRITE_NO_STDIO`, `STBI_NO_LINEAR`, `STBI_NO_HDR` and `STBI_NO_SIMD`, so it needs no I/O header and exports only `qbrt_png_decode`, `qbrt_png_encode` and `qbrt_png_free`. `-Wunused-function` is off in that file alone: the unused static parts of stb, and the HDR writer stb_image_write declares but leaves out without stdio, are reported at the end of the file.
- `runtime/gfx/qbrt_imagefile.c` ports `func__loadimage` and `sub__saveimage` for 32-bit images: argument checks, requirement parsing, `\` to `/`, the extension rule, and the errors. Files go through `platform.h` (ADR-0009): the file form reads the whole file and decodes it from memory, as stb would from the file.
- Data stb_image's PNG path rejects returns -1, unless its signature belongs to a format another qb64pe loader reads (JPEG, BMP, GIF, PSD, PIC, PNM, HDR, QOI, WebP, PCX, ICO/CUR, SVG): that fails fast (ADR-0016). So do modes 33, 256 and 257 (and no mode while `_DEST` is not 32-bit), `HARDWARE` and scaler requirements, `_SAVEIMAGE` to another format, and `_SAVEIMAGE` of a text image (`_SAVEIMAGE` without a handle saves the display page, a text page until `SCREEN` exists: #46).

## Consequences

- Loaded pixels equal qb64pe's for any PNG, and saved files are byte-identical to qb64pe's, so a case can check a saved file's bytes as well as its reloaded pixels (`img_save`).
- About 9700 lines of vendored code; upgrading qb64pe means copying its stb files again and re-blessing the image cases.
- TGA has no signature: TGA data returns -1 here where qb64pe would load it. SSS uses PNG only.
- `_LOADIMAGE` matches its arguments by position, unlike the generic builtin rule that skips optional arguments from the left; `_SAVEIMAGE` likewise (`compiler/src/bi_gfx.c`).

## Evidence

`conformance/img_png_forms.bas` (every colour type and depth, `tRNS`, Adam7), `img_png_load.bas` (file and memory forms, failures, requirements, handles), `img_png_sss.bas` (SSS's forms), `img_save.bas` (file bytes, reloaded pixels, names, errors), `conformance/failfast/loadimage_*.bas`, `saveimage_*.bas`. A one-off probe loading all 35 PNG paths named in SSS's `sss.bas` printed identical sizes and pixel checksums from qb64pe and qbooster builds.
