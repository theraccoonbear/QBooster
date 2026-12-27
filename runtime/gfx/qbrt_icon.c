/*
 * _ICON: a port of sub__icon in QB64-PE 4.5.0 internal/c/libqb.cpp.
 *
 * Without an argument the window gets the two icons built into libqb (16 and
 * 32 pixels, made as images on the first call and kept: their handles are
 * ordinary image handles, so a later _NEWIMAGE does not reuse them). With a
 * handle both icons are that image, with two the second is the small one.
 * Each handle is checked first: a handle that is not an image is error 258, a
 * text image error 5. A $CONSOLE:ONLY program has no window, so libqb compiles
 * the body out and the call does nothing, bad handles included. Nor does it do
 * anything when evaluating an argument raised an error (icon_arg_error).
 *
 * libqb applies the icon only on Windows. Here the backend is told through
 * qbrt_plat_window_icon with the main image (the small icon is checked and
 * has no use).
 */
#include "qbrt_gfx_internal.h"
#include "../platform.h"

#include <string.h>

extern const uint8_t qbrt_gfx_icon16[16 * 16 * 4];
extern const uint8_t qbrt_gfx_icon32[32 * 32 * 4];

static int32_t icon16_handle, icon32_handle;

static int32_t embedded(int32_t *handle, int32_t n, const uint8_t *data) {
    if (!*handle) {
        int32_t h = qbrt_newimage(n, n, 32, 1);
        if (h >= 0)
            return 0;
        memcpy(qbrt_gfx_imgs[-h].px, data, (size_t)n * (size_t)n * 4);
        *handle = h;
    }
    return *handle;
}

void qbrt_icon(int32_t icon, int32_t small, int32_t passed) {
    int32_t handle[2], idx[2], k;
    qbrt_img *im;
    const uint32_t *px;
    if (qbrt_new_error || !qbrt_gfx_has_window())
        return;
    if (!(passed & 2))
        small = icon;
    if (!(passed & 1)) {
        embedded(&icon16_handle, 16, qbrt_gfx_icon16);
        embedded(&icon32_handle, 32, qbrt_gfx_icon32);
        icon = icon32_handle;
        small = icon16_handle;
    }
    handle[0] = icon;
    handle[1] = small;
    for (k = 0; k < 2; k++) {
        idx[k] = qbrt_gfx_resolve(handle[k]);
        if (idx[k] < 0)
            return;
        if (qbrt_gfx_imgs[idx[k]].text) {
            qbrt_error(5);
            return;
        }
    }
    im = &qbrt_gfx_imgs[idx[0]];
    px = im->px8 ? qbrt_gfx_display_pixels(im) : im->px;
    if (px)
        qbrt_plat_window_icon(px, im->width, im->height);
}
