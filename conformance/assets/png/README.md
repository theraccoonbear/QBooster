# PNG fixtures

Small PNGs made for `img_png_forms`, `img_png_load` and `img_save`, one per colour type, bit depth and transparency form. Expected pixels come only from qb64pe (`scripts/bless.sh`); these files are inputs, never re-derived.

Made with ImageMagick 7.1.2-34. Two 13x9 sources (an odd width, so sub-byte rows end mid-byte):

- `base.png`: `magick -seed 7 -size 13x9 plasma:fractal -depth 8 base.png` (opaque)
- `rgba_src.png`: `base.png` with a white-to-black vertical gradient as alpha (`-compose CopyOpacity`)

| File | PNG form | Made from |
|---|---|---|
| `png_grey1/2/4/8/16.png` | colour type 0, depth 1/2/4/8/16 | `base.png -colorspace Gray -depth N -define png:color-type=0 -define png:bit-depth=N` |
| `png_grey4_trns.png`, `png_grey8_trns.png` | type 0 with `tRNS` | the grey file, `-alpha set -transparent` the colour of pixel (0,0) |
| `png_greya8/16.png` | type 4, depth 8/16 | `rgba_src.png -colorspace Gray -define png:color-type=4` |
| `png_rgb8/16.png` | type 2, depth 8/16 | `base.png` as `PNG24:` / `PNG48:` |
| `png_rgb8_trns.png` | type 2 with `tRNS` | `base.png`, the colour of pixel (0,0) made transparent |
| `png_rgba8/16.png` | type 6, depth 8/16 | `rgba_src.png` as `PNG32:` / `PNG64:` |
| `png_pal1/2/4/8.png` | type 3, depth 1/2/4/8, no `tRNS` | `base.png -colors 2/4/12/40` with `png:bit-depth` |
| `png_pal4_trns.png` | type 3, depth 4, partial `tRNS` | `base.png -colors 6` with a 2-level alpha, `-depth 4` |
| `png_pal8_trns.png` | type 3, depth 8, partial `tRNS` | `rgba_src.png` (ImageMagick's default choice) |
| `png_rgba8_adam7.png`, `png_pal4_adam7.png` | Adam7 interlace | as `png_rgba8` / `png_pal4`, `-interlace PNG` |
| `bad_truncated.png` | first 200 bytes of `png_rgba8.png` (cut inside IDAT) | `head -c 200` |
| `bad_noiend.png` | `png_rgba8.png` without its IEND chunk | `head -c -12` |
| `bad_crc.png` | `png_rgba8.png` with the IEND CRC set to zero | `head -c -4`, then four NUL bytes |
| `bad_text.txt` | not an image | one line of text |

Ancillary chunks were excluded (`-strip` or `png:exclude-chunks`), except `tIME` in the 16-bit RGB files.
