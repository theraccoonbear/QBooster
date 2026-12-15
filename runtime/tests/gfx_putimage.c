/* Driver for conformance/pending/gfx_putimage.bas: the same calls qbooster would generate. */
#include "gfx_driver.h"

/* _PUTIMAGE forms by the arguments given */
#define PUT_AT(x, y, s, d) qbrt_putimage(x, y, 0, 0, s, d, 0, 0, 0, 0, 1 | 8 | 32)
#define PUT_RECT(x1, y1, x2, y2, s, d) qbrt_putimage(x1, y1, x2, y2, s, d, 0, 0, 0, 0, 1 | 4 | 8 | 32)
#define PUT_AT_SRC(x, y, s, d, sx1, sy1, sx2, sy2) \
    qbrt_putimage(x, y, 0, 0, s, d, sx1, sy1, sx2, sy2, 1 | 8 | 32 | 64 | 512)
#define PUT_RECT_SRC(x1, y1, x2, y2, s, d, sx1, sy1, sx2, sy2) \
    qbrt_putimage(x1, y1, x2, y2, s, d, sx1, sy1, sx2, sy2, 1 | 4 | 8 | 32 | 64 | 512)
#define PUT_RECT_SRC1(x1, y1, x2, y2, s, d, sx1, sy1) \
    qbrt_putimage(x1, y1, x2, y2, s, d, sx1, sy1, 0, 0, 1 | 4 | 8 | 32 | 64)

static void Show(int32_t img, const char *title) {
    int16_t x, y;
    qbrt_str *s = qbrt_str_new_var();
    uint32_t c;
    qbrt_source(img);
    qbrt_dest(qbrt_console());
    LINE_OUT(title);
    for (y = 0; y <= qbrt_height(img, 1) - 1; y++) {
        qbrt_str_set(s, L(""));
        for (x = 0; x <= qbrt_width(img, 1) - 1; x++) {
            c = (uint32_t)qbrt_qbr(qbrt_point(x, y));
            if (c == 0)
                append(s, L(" .."));
            else
                append(s, qbrt_str_add(L(" "), right(qbrt_str_add(L("0"), hex(c & 0xFFu)), 2)));
        }
        P(s);
        NL();
    }
}

static void Wipe(int32_t img) {
    qbrt_dest(img);
    qbrt_dontblend(0, 0);
    qbrt_line(0, 0, (float)(qbrt_width(img, 1) - 1), (float)(qbrt_height(img, 1) - 1), 0, 2, 0, 1 | 8);
    qbrt_blend(0, 0);
}

static void dump(int32_t img) {
    int16_t x, y;
    for (y = 0; y <= 3; y++) {
        for (x = 0; x <= 5; x++) {
            P(hex((uint64_t)qbrt_qbr(qbrt_point(x, y)))), PL(" ");
            qbrt_tmp_cleanup();
        }
        NL();
    }
    (void)img;
}

void qbrt_program(void) {
    int32_t src, dst, big;
    int16_t x, y, k;

    src = qbrt_newimage(4, 3, 32, 1);
    qbrt_dest(src);
    for (y = 0; y <= 2; y++)
        for (x = 0; x <= 3; x++)
            qbrt_pset(x, y, qbrt_rgb32_3(0, 0, 16 * (y + 1) + x + 1), 2);
    dst = qbrt_newimage(12, 10, 32, 1);

    Wipe(dst);
    PUT_AT(0, 0, src, dst), PUT_AT(5, 1, src, dst), PUT_AT(-2, 7, src, dst), PUT_AT(10, -1, src, dst);
    PUT_AT(9.5, 8.5, src, dst);
    PUT_AT(-4, 0, src, dst), PUT_AT(12, 0, src, dst);
    Show(dst, "(x,y),src,dst");

    Wipe(dst);
    PUT_RECT(0, 0, 7, 5, src, dst), PUT_RECT(11, 0, 8, 2, src, dst), PUT_RECT(8, 9, 11, 7, src, dst);
    PUT_RECT(2, 9, 0, 6, src, dst);
    Show(dst, "(x1,y1)-(x2,y2),src,dst: stretch, mirror, flip, both");

    Wipe(dst);
    PUT_RECT(-3, -2, 6, 4, src, dst), PUT_RECT(8, 5, 14, 13, src, dst), PUT_RECT(6, 9, 2, 5, src, dst);
    Show(dst, "stretched and clipped");

    Wipe(dst);
    PUT_RECT(0, 0, 1, 1, src, dst), PUT_RECT(3, 0, 5, 0, src, dst), PUT_RECT(7, 0, 7, 0, src, dst);
    PUT_RECT(9, 0, 10, 5, src, dst), PUT_RECT(0, 3, 6, 4, src, dst);
    PUT_RECT(0, 6, 2.6, 8.4, src, dst);
    Show(dst, "shrinking");

    Wipe(dst);
    PUT_AT_SRC(0, 0, src, dst, 1, 1, 2, 2), PUT_AT_SRC(4, 0, src, dst, 3, 0, 0, 1), PUT_AT_SRC(9, 0, src, dst, 0, 2, 2, 0);
    PUT_AT_SRC(0, 4, src, dst, -1, -1, 2, 1), PUT_AT_SRC(5, 4, src, dst, 2, 1, 6, 5);
    PUT_AT_SRC(-1, 8, src, dst, 0, 0, 3, 1);
    PUT_AT_SRC(10, 7, src, dst, 0, 0, 3, 2);
    Show(dst, "(x,y),src,dst,(sx1,sy1)-(sx2,sy2)");

    Wipe(dst);
    PUT_RECT_SRC(0, 0, 3, 2, src, dst, 0, 0, 3, 2), PUT_RECT_SRC(5, 0, 6, 1, src, dst, 2, 2, 3, 1);
    PUT_RECT_SRC(8, 0, 11, 5, src, dst, 1, 0, 2, 2);
    PUT_RECT_SRC(0, 4, 5, 8, src, dst, 3, 2, 0, 0), PUT_RECT_SRC(11, 9, 7, 7, src, dst, 0, 0, 1, 1);
    Show(dst, "(x1,y1)-(x2,y2),src,dst,(sx1,sy1)-(sx2,sy2)");

    Wipe(dst);
    PUT_RECT_SRC1(0, 0, 2, 1, src, dst, 1, 1), PUT_RECT_SRC1(6, 3, 4, 0, src, dst, 0, 0);
    PUT_RECT_SRC1(8, 0, 11, 2, src, dst, 2, 1);
    Show(dst, "(x1,y1)-(x2,y2),src,dst,(sx1,sy1)");

    Wipe(dst);
    qbrt_putimage(0, 0, 0, 0, src, dst, 1, 0, 2, 1, 8 | 32 | 64 | 512);
    Show(dst, ",src,dst,(sx1,sy1)-(sx2,sy2)");

    Wipe(dst);
    qbrt_putimage(0, 0, 0, 0, src, dst, 0, 0, 0, 0, 8 | 32);
    Show(dst, ",src,dst: whole onto whole");
    big = qbrt_newimage(4, 3, 32, 1);
    Wipe(big);
    qbrt_putimage(0, 0, 0, 0, src, big, 0, 0, 0, 0, 8 | 32);
    Show(big, ",src,dst: same size");

    LINE_OUT("blending: alpha 0 1 127 128 200 255 over FF102030, 80FFFFFF, 00000000, 01ABCDEF");
    qbrt_freeimage(src, 1), qbrt_freeimage(big, 1);
    src = qbrt_newimage(6, 1, 32, 1);
    qbrt_dest(src), qbrt_dontblend(0, 0);
    qbrt_pset(0, 0, 0x00C86407u, 2), qbrt_pset(1, 0, 0x01C86407u, 2), qbrt_pset(2, 0, 0x7FC86407u, 2);
    qbrt_pset(3, 0, 0x80C86407u, 2), qbrt_pset(4, 0, 0xC8C86407u, 2), qbrt_pset(5, 0, 0xFFC86407u, 2);
    qbrt_blend(0, 0);
    big = qbrt_newimage(6, 4, 32, 1);
    for (k = 0; k <= 3; k++) {
        qbrt_dest(big), qbrt_dontblend(0, 0);
        qbrt_line(0, 0, 5, 0, 0xFF102030u, 0, 0, 1 | 8), qbrt_line(0, 1, 5, 1, 0x80FFFFFFu, 0, 0, 1 | 8);
        qbrt_line(0, 2, 5, 2, 0, 0, 0, 1 | 8), qbrt_line(0, 3, 5, 3, 0x01ABCDEFu, 0, 0, 1 | 8);
        qbrt_blend(0, 0);
        if (k == 1)
            qbrt_dontblend(src, 1);
        if (k == 2)
            qbrt_blend(src, 1), qbrt_dontblend(big, 1);
        if (k == 3)
            qbrt_dontblend(src, 1), qbrt_dontblend(big, 1);
        for (y = 0; y <= 3; y++)
            PUT_AT(0, y, src, big);
        qbrt_source(big), qbrt_dest(qbrt_console());
        if (k == 0)
            LINE_OUT("both blend");
        else if (k == 1)
            LINE_OUT("source dontblend");
        else if (k == 2)
            LINE_OUT("destination dontblend");
        else
            LINE_OUT("neither");
        dump(big);
    }
    qbrt_blend(src, 1), qbrt_blend(big, 1);
    qbrt_dest(big), qbrt_dontblend(0, 0);
    qbrt_line(0, 0, 5, 3, 0xFF102030u, 2, 0, 1 | 8);
    qbrt_blend(0, 0);
    PUT_RECT(0, 0, 5, 1, src, big), PUT_RECT(5, 2, 0, 3, src, big), PUT_AT_SRC(0, 3, src, big, 5, 0, 0, 0);
    qbrt_source(big), qbrt_dest(qbrt_console());
    LINE_OUT("stretched, mirrored");
    dump(big);
    qbrt_system(0);
}
