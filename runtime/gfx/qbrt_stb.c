/*
 * The PNG codec qb64pe links (ADR-1042): stb_image v2.30 and stb_image_write
 * v1.16 from QB64-PE 4.5.0 internal/c/parts/video/image/stb/, vendored
 * unchanged in stb/ (licence: MIT or public domain, at the end of each file).
 * Everything stb defines is static; this file exports only the qbrt_png_*
 * calls of qbrt_gfx_internal.h. stb_image_write declares its HDR writer even
 * when STBI_WRITE_NO_STDIO leaves it out, and unused static functions are
 * reported at the end of the file, so the warning stays off for the whole
 * file.
 */
#include "qbrt_gfx_internal.h"

#if defined(__GNUC__)
#pragma GCC diagnostic ignored "-Wunused-function"
#endif
#define STB_IMAGE_STATIC
#define STBI_ONLY_PNG
#define STBI_NO_STDIO
#define STBI_NO_LINEAR
#define STBI_NO_HDR
#define STBI_NO_SIMD
#define STB_IMAGE_IMPLEMENTATION
#include "stb/stb_image.h"
#define STB_IMAGE_WRITE_STATIC
#define STBI_WRITE_NO_STDIO
#define STB_IMAGE_WRITE_IMPLEMENTATION
#include "stb/stb_image_write.h"

unsigned char *qbrt_png_decode(const unsigned char *data, int len, int *w, int *h) {
    int comp = 0;
    return stbi_load_from_memory(data, len, w, h, &comp, 4);
}

unsigned char *qbrt_png_encode(const unsigned char *rgba, int w, int h, int *len) {
    stbi_write_png_compression_level = 100; /* sub__saveimage */
    return stbi_write_png_to_mem(rgba, 0, w, h, 4, len);
}

void qbrt_png_free(void *p) { free(p); }
