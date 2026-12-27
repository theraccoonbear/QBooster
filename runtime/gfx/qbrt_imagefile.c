/*
 * _LOADIMAGE and _SAVEIMAGE for PNG files (ADR-1042).
 *
 * Port of func__loadimage and sub__saveimage in QB64-PE 4.5.0
 * internal/c/parts/video/image/image.cpp, reduced to 32-bit images and PNG.
 * The codec is the one qb64pe links (qbrt_stb.c): same decoder, same pixels;
 * same encoder at the same compression level, same file bytes
 * (conformance/img_png_forms, img_save). Files are read and written through
 * platform.h (ADR-0009).
 */
#include "qbrt_gfx_internal.h"
#include "../core/qbrt.h"
#include "../platform.h"

#include <ctype.h>
#include <stdlib.h>
#include <string.h>

/* qb64pe's INVALID_IMAGE_HANDLE */
#define INVALID_HANDLE (-1)

/* A NUL-terminated copy of s with its separators made the host's (filepath_fix_directory). */
char *qbrt_gfx_fixed_path(const qbrt_str *s) {
    char *p = malloc((size_t)s->len + 1);
    if (!p)
        abort();
    memcpy(p, s->chr, (size_t)s->len);
    p[s->len] = 0;
    qbrt_plat_path_fix(p);
    return p;
}

/* An upper- or lower-case copy of s, NUL-terminated. */
static char *case_copy(const qbrt_str *s, int upper) {
    char *p = malloc((size_t)s->len + 1);
    int32_t i;
    if (!p)
        abort();
    for (i = 0; i < s->len; i++) {
        unsigned char c = (unsigned char)s->chr[i];
        p[i] = (char)(upper ? toupper(c) : tolower(c));
    }
    p[s->len] = 0;
    return p;
}

/* Reads a whole file; NULL if it cannot be opened or read. */
unsigned char *qbrt_gfx_read_file(const char *path, size_t *len) {
    int h = qbrt_plat_file_open(path, QBRT_FILE_READ);
    int64_t size;
    unsigned char *buf;
    long n;
    if (h < 0)
        return NULL;
    size = qbrt_plat_file_size(h);
    if (size < 0 || size > INT32_MAX) {
        qbrt_plat_file_close(h);
        return NULL;
    }
    buf = malloc((size_t)size + 1);
    if (!buf)
        abort();
    n = size ? qbrt_plat_file_read(h, 0, buf, (size_t)size) : 0;
    qbrt_plat_file_close(h);
    if (n < 0 || n != (long)size) {
        free(buf);
        return NULL;
    }
    *len = (size_t)size;
    return buf;
}

static int has_prefix(const unsigned char *d, size_t n, const char *sig, size_t k) {
    return n >= k && !memcmp(d, sig, k);
}

/* Data the other loaders func__loadimage tries after stb_image's PNG path
 * would recognise by its signature: stb_image's JPEG, BMP, GIF, PSD, PIC,
 * PNM and HDR, tiny_webp, sg_pcx, qoi, sg_curico and nanosvg. TGA has no
 * signature and is not detected (ADR-1042). */
static int other_format(const unsigned char *d, size_t n) {
    size_t i;
    if (has_prefix(d, n, "\xFF\xD8", 2) || has_prefix(d, n, "BM", 2) || has_prefix(d, n, "GIF8", 4) ||
        has_prefix(d, n, "8BPS", 4) || has_prefix(d, n, "\x53\x80\xF6\x34", 4) || has_prefix(d, n, "P5", 2) ||
        has_prefix(d, n, "P6", 2) || has_prefix(d, n, "#?RADIANCE", 10) || has_prefix(d, n, "#?RGBE", 6) ||
        has_prefix(d, n, "qoif", 4) || has_prefix(d, n, "\x0A", 1) || has_prefix(d, n, "\0\0\1\0", 4) ||
        has_prefix(d, n, "\0\0\2\0", 4))
        return 1;
    if (n >= 12 && !memcmp(d, "RIFF", 4) && !memcmp(d + 8, "WEBP", 4))
        return 1;
    for (i = 0; i + 4 <= n; i++)
        if (!memcmp(d + i, "<svg", 4))
            return 1;
    return 0;
}

static const char *const scaler_names[] = {"NONE", "SXBR2", "SXBR3", "SXBR4", "MMPX2", "HQ2XA", "HQ2XB", "HQ3XA", "HQ3XB"};

int32_t qbrt_loadimage(qbrt_str *name, int32_t bpp, qbrt_str *req, int32_t passed) {
    int memory = 0;
    unsigned char *file = NULL, *rgba;
    const unsigned char *data;
    size_t len, i, n;
    int x = 0, y = 0;
    int32_t handle;
    qbrt_img *im;

    qbrt_gfx_init();
    if (qbrt_new_error || !name->len)
        return INVALID_HANDLE;
    if (passed & 1) {
        if (bpp == 33 || bpp == 256 || bpp == 257) {
            qbrt_unimplemented("_LOADIMAGE with a mode other than 32");
            return INVALID_HANDLE;
        }
        if (bpp != 32) {
            qbrt_error(5);
            return INVALID_HANDLE;
        }
    } else if (qbrt_gfx_wp()->compatible_mode != 32) {
        qbrt_unimplemented("_LOADIMAGE with a mode other than 32");
        return INVALID_HANDLE;
    }
    if ((passed & 2) && req->len) {
        char *r = case_copy(req, 1);
        int hardware = strstr(r, "HARDWARE") != NULL;
        memory = strstr(r, "MEMORY") != NULL;
        for (i = 0; i < sizeof scaler_names / sizeof *scaler_names; i++)
            if (strstr(r, scaler_names[i]))
                break;
        free(r);
        if (hardware || (i > 0 && i < sizeof scaler_names / sizeof *scaler_names)) {
            qbrt_unimplemented("_LOADIMAGE with a HARDWARE or scaler requirement");
            return INVALID_HANDLE;
        }
    }

    if (memory) {
        data = (const unsigned char *)name->chr;
        len = (size_t)name->len;
    } else {
        char *path = qbrt_gfx_fixed_path(name);
        file = qbrt_gfx_read_file(path, &len);
        free(path);
        if (!file)
            return INVALID_HANDLE;
        data = file;
    }
    rgba = len <= INT32_MAX ? qbrt_png_decode(data, (int)len, &x, &y) : NULL;
    if (!rgba) {
        int other = other_format(data, len);
        free(file);
        if (other)
            qbrt_unimplemented("_LOADIMAGE of an image format other than PNG");
        return INVALID_HANDLE;
    }
    free(file);

    handle = qbrt_newimage(x, y, 32, 1);
    if (handle >= INVALID_HANDLE) {
        qbrt_png_free(rgba);
        return INVALID_HANDLE;
    }
    im = &qbrt_gfx_imgs[-handle];
    n = (size_t)x * (size_t)y;
    for (i = 0; i < n; i++) {
        const unsigned char *p = rgba + i * 4;
        im->px[i] = (uint32_t)p[3] << 24 | (uint32_t)p[0] << 16 | (uint32_t)p[1] << 8 | p[2];
    }
    qbrt_png_free(rgba);
    return handle;
}

static const char *const save_formats[] = {"png", "qoi", "bmp", "tga", "jpg", "hdr", "gif", "ico"};
#define NFORMATS (sizeof save_formats / sizeof *save_formats)

unsigned char *qbrt_png_encode_argb(const uint32_t *px, int w, int h, int *len) {
    size_t i, n = (size_t)w * (size_t)h;
    unsigned char *rgba = malloc(n ? n * 4 : 1), *png;
    if (!rgba)
        abort();
    for (i = 0; i < n; i++) {
        uint32_t c = px[i];
        rgba[i * 4] = (unsigned char)(c >> 16);
        rgba[i * 4 + 1] = (unsigned char)(c >> 8);
        rgba[i * 4 + 2] = (unsigned char)c;
        rgba[i * 4 + 3] = (unsigned char)(c >> 24);
    }
    png = qbrt_png_encode(rgba, w, h, len);
    free(rgba);
    return png;
}

void qbrt_saveimage(qbrt_str *name, int32_t handle, qbrt_str *req, int32_t passed) {
    size_t format = 0, i, flen;
    char *path;
    int32_t idx;
    qbrt_img *im;
    unsigned char *png;
    int png_len = 0, h, ok;

    qbrt_gfx_init();
    if (qbrt_new_error)
        return;
    if (!name->len) {
        qbrt_error(64);
        return;
    }
    if (passed & 1) {
        idx = qbrt_gfx_resolve(handle);
        if (idx < 0)
            return;
    } else {
        idx = qbrt_gfx_display_index;
    }
    if ((passed & 2) && req->len) {
        char *r = case_copy(req, 0);
        for (i = 0; i < NFORMATS; i++)
            if (strstr(r, save_formats[i])) {
                format = i;
                break;
            }
        free(r);
    }

    path = qbrt_gfx_fixed_path(name);
    flen = strlen(path);
    for (i = 0; flen > 4 && i < NFORMATS; i++) {
        size_t k;
        for (k = 0; k < 4; k++)
            if (tolower((unsigned char)path[flen - 4 + k]) != (k ? save_formats[i][k - 1] : '.'))
                break;
        if (k == 4) {
            format = i;
            break;
        }
    }
    if (flen <= 4 || i == NFORMATS) {
        char *p = realloc(path, flen + 5);
        if (!p)
            abort();
        path = p;
        p[flen] = '.';
        memcpy(p + flen + 1, save_formats[format], 4);
    }
    if (format != 0) {
        free(path);
        qbrt_unimplemented("_SAVEIMAGE to a format other than PNG");
        return;
    }
    im = &qbrt_gfx_imgs[idx];
    if (im->text) {
        /* the cells drawn with the font and the palette, as libqb's
         * sub__saveimage does (conformance/gfx_saveimage_text*.bas) */
        int32_t tw, th;
        uint32_t *conv = qbrt_gfx_text_pixels(im, &tw, &th);
        if (!conv) {
            free(path);
            qbrt_error(7);
            return;
        }
        png = qbrt_png_encode_argb(conv, tw, th, &png_len);
        free(conv);
    } else if (im->px8) {
        /* the entries as they are: a PALETTE entry has alpha 0 */
        size_t n = (size_t)im->width * (size_t)im->height, k;
        uint32_t *conv = malloc(n * 4);
        if (!conv) {
            free(path);
            qbrt_error(7);
            return;
        }
        for (k = 0; k < n; k++)
            conv[k] = im->pal[im->px8[k]];
        png = qbrt_png_encode_argb(conv, im->width, im->height, &png_len);
        free(conv);
    } else {
        png = qbrt_png_encode_argb(im->px, im->width, im->height, &png_len);
    }
    ok = 0;
    if (png) {
        h = qbrt_plat_file_open(path, QBRT_FILE_WRITE | QBRT_FILE_CREATE | QBRT_FILE_TRUNCATE);
        if (h >= 0) {
            ok = qbrt_plat_file_write(h, 0, png, (size_t)png_len) == 0;
            qbrt_plat_file_close(h);
        }
        qbrt_png_free(png);
    }
    free(path);
    if (!ok)
        qbrt_error(5);
}
