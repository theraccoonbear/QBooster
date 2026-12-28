/*
 * _CLIPBOARD$ and _CLIPBOARDIMAGE (docs/adr/1709-*.md), after sub__clipboard,
 * func__clipboard, sub__clipboardimage and func__clipboardimage in QB64-PE
 * 4.5.0 internal/c/parts/os/clipboard.
 *
 * The program's own store holds the last text and the last image. Text is also
 * offered to the system clipboard and read from it (platform.h); where there is
 * none, or it cannot be reached, the store alone answers. An image stays in the
 * store on every platform.
 *
 * As in libqb the clipboard holds a text or an image, each replacing the other,
 * and the last text is still what _CLIPBOARD$ gives after an image
 * (clipboard_window). A text read back from the clipboard of a display ends at
 * its first NUL byte (clipboard_window); a console program with no display
 * reads back every byte it set (clipboard_text).
 */
#include "qbrt_gfx_internal.h"
#include "../platform.h"

#include <stdlib.h>
#include <string.h>

static char *text; /* the last text, NUL-terminated */
static size_t text_len;
static uint32_t *image; /* 0xAARRGGBB; NULL while the clipboard holds no image */
static int32_t image_w, image_h;
/* The system clipboard's text when the image was set: the image does not go
 * there, so only a text that differs from this one has replaced the image. */
static char *stale;

static void keep_text(char *s, size_t len) {
    free(text);
    text = s;
    text_len = len;
}

static void drop_image(void) {
    free(image);
    free(stale);
    image = NULL;
    stale = NULL;
}

/* Takes a newer text from the system clipboard into the store. */
static void refresh(void) {
    char *s = qbrt_plat_clipboard_text();
    int display = s || qbrt_gfx_has_window();
    if (s && *s && !(image && stale && !strcmp(s, stale))) {
        keep_text(s, strlen(s));
        drop_image();
        return;
    }
    free(s);
    if (text && !image && display)
        text_len = strlen(text);
}

void qbrt_clipboard_set(qbrt_str *t) {
    char *copy = malloc((size_t)t->len + 1);
    if (!copy)
        return;
    memcpy(copy, t->chr, (size_t)t->len);
    copy[t->len] = 0;
    keep_text(copy, (size_t)t->len);
    drop_image();
    qbrt_plat_clipboard_set_text(text);
}

qbrt_str *qbrt_clipboard(void) {
    refresh();
    return text ? qbrt_str_lit(text, (int32_t)text_len) : qbrt_str_lit("", 0);
}

void qbrt_clipboardimage_set(int32_t handle) {
    int32_t idx, w, h;
    const qbrt_img *im;
    uint32_t *px;
    if (qbrt_new_error)
        return;
    idx = qbrt_gfx_resolve(handle);
    if (idx < 0)
        return;
    im = &qbrt_gfx_imgs[idx];
    if (im->text) {
        px = qbrt_gfx_text_pixels(im, &w, &h);
    } else {
        size_t i, n = (size_t)im->width * (size_t)im->height;
        w = im->width;
        h = im->height;
        px = malloc(n * 4);
        if (px && im->px8) {
            for (i = 0; i < n; i++)
                px[i] = im->pal[im->px8[i]];
        } else if (px) {
            memcpy(px, im->px, n * 4);
        }
    }
    if (!px)
        return;
    drop_image();
    stale = qbrt_plat_clipboard_text();
    image = px;
    image_w = w;
    image_h = h;
}

int32_t qbrt_clipboardimage(void) {
    int32_t handle;
    if (qbrt_new_error)
        return -1;
    refresh();
    if (!image)
        return -1;
    handle = qbrt_newimage(image_w, image_h, 32, 1);
    if (handle < -1)
        memcpy(qbrt_gfx_imgs[-handle].px, image, (size_t)image_w * (size_t)image_h * 4);
    return handle;
}
