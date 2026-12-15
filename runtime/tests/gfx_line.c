/* Driver for conformance/pending/gfx_line.bas: the same calls qbooster would generate. */
#include "gfx_driver.h"

#define LN(x1, y1, x2, y2, col) qbrt_line(x1, y1, x2, y2, col, 0, 0, 1 | 8)
#define BOX(x1, y1, x2, y2, col) qbrt_line(x1, y1, x2, y2, col, 1, 0, 1 | 8)
#define BOXF(x1, y1, x2, y2, col) qbrt_line(x1, y1, x2, y2, col, 2, 0, 1 | 8)

static qbrt_str *hexpoint(float x, float y) { return hex((uint64_t)qbrt_qbr(qbrt_point(x, y))); }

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
                append(s, L(" ."));
            else
                append(s, qbrt_str_add(L(" "), hex(c & 0xFFu)));
        }
        P(s);
        NL();
    }
}

static void Wipe(int32_t img) {
    qbrt_dest(img);
    qbrt_dontblend(0, 0);
    BOXF(0, 0, (float)(qbrt_width(img, 1) - 1), (float)(qbrt_height(img, 1) - 1), 0);
    qbrt_blend(0, 0);
}

void qbrt_program(void) {
    int32_t img;
    int16_t k;
    img = qbrt_newimage(12, 10, 32, 1);

    Wipe(img);
    LN(0, 0, 11, 0, 0xFF000001u), LN(11, 9, 0, 9, 0xFF000002u), LN(0, 1, 0, 8, 0xFF000003u), LN(11, 8, 11, 1, 0xFF000004u);
    LN(1, 1, 10, 8, 0xFF000005u), LN(10, 1, 1, 8, 0xFF000006u);
    Show(img, "axes and diagonals");

    Wipe(img);
    LN(0, 0, 11, 3, 0xFF000011u), LN(11, 5, 0, 9, 0xFF000012u), LN(2, 0, 4, 9, 0xFF000013u), LN(9, 9, 6, 0, 0xFF000014u);
    LN(5, 5, 5, 5, 0xFF000015u);
    Show(img, "shallow and steep, both directions, single point");

    Wipe(img);
    LN(-5, -3, 15, 12, 0xFF000021u), LN(-4, 9, 20, 1, 0xFF000022u), LN(3, -20, 6, 30, 0xFF000023u);
    LN(14, 2, -9, 7, 0xFF000024u);
    LN(30, 4, -30, 4, 0xFF000025u), LN(8, 40, 8, -40, 0xFF000026u), LN(-5, -5, -1, 20, 0xFF000027u);
    LN(13, 0, 20, 9, 0xFF000028u);
    Show(img, "clipped lines");

    Wipe(img);
    LN(-3, 2, 5, -6, 0xFF000031u), LN(5, 12, 15, 4, 0xFF000032u), LN(-2, 12, 3, 7, 0xFF000033u), LN(2, 4, -6, 5, 0xFF000034u);
    LN(9, 2, 17, 5, 0xFF000035u), LN(6, 6, 10, 13, 0xFF000036u), LN(4, -1, 7, 3, 0xFF000037u);
    Show(img, "clipped at one end");

    Wipe(img);
    BOX(1, 1, 4, 3, 0xFF000041u), BOXF(10, 8, 6, 5, 0xFF000042u), BOXF(-3, 6, 2, 20, 0xFF000043u);
    BOX(9, -4, 30, 2, 0xFF000044u);
    BOXF(40, 40, 50, 50, 0xFF000045u), BOXF(5, 0, 5, 0, 0xFF000046u), BOX(7, 1, 7, 3, 0xFF000047u);
    Show(img, "B and BF, reversed corners, clipped, offscreen");

    Wipe(img);
    BOXF(0, 0, 11, 9, 0xFF808080u);
    BOX(1, 1, 4, 4, 0x80FF0000u), BOX(6, 1, 10, 4, 0x7F00FF00u), BOX(1, 6, 4, 8, 0x400000FFu), BOXF(6, 6, 10, 8, 0xC0FFFFFFu);
    BOXF(2, 2, 3, 3, 0x80FFFFFFu), BOXF(7, 2, 9, 3, 0x7F000000u), BOXF(8, 7, 9, 7, 0);
    qbrt_source(img), qbrt_dest(qbrt_console());
    for (k = 0; k <= 9; k++) {
        P(hexpoint(k, k % 10)), PL(" "), P(hexpoint(k + 1, 1)), PL(" "), P(hexpoint(k, 7)), PL(" ");
        P(hexpoint(11 - k, 3));
        NL();
    }
    P(hexpoint(1, 1)), PL(" "), P(hexpoint(4, 4)), PL(" "), P(hexpoint(6, 1)), PL(" "), P(hexpoint(1, 6)), PL(" ");
    P(hexpoint(2, 7));
    NL();

    Wipe(img);
    qbrt_dest(img), qbrt_dontblend(0, 0);
    BOXF(0, 0, 11, 9, 0x40FF00FFu), BOX(2, 2, 8, 6, 0x80123456u);
    qbrt_source(img), qbrt_dest(qbrt_console());
    PL("dontblend"), P(hexpoint(0, 0)), PL(" "), P(hexpoint(2, 2)), PL(" "), P(hexpoint(5, 4));
    NL();

    Wipe(img);
    qbrt_dest(img);
    qbrt_line(0, 0, 11, 0, 0xFF000051u, 0, 0xFFFFF0F0u, 1 | 8 | 16);
    qbrt_line(0, 2, 11, 2, 0xFF000052u, 0, 0xFFFFAAAAu, 1 | 8 | 16);
    qbrt_line(0, 3, 9, 9, 0xFF000053u, 0, 0xFFFF8001u, 1 | 8 | 16);
    qbrt_line(-5, 5, 11, 5, 0xFF000054u, 0, 0xFFFFF000u, 1 | 8 | 16);
    qbrt_line(1, 6, 10, 8, 0xFF000055u, 1, 0xFFFFCCCCu, 1 | 8 | 16);
    Show(img, "styles");

    Wipe(img);
    qbrt_dest(img);
    qbrt_color(0xFF000061u, 0, 0, 0, 1);
    qbrt_line(0, 0, 3, 0, 0, 0, 0, 1), qbrt_line(0, 2, 3, 3, 0, 1, 0, 1), qbrt_line(5, 2, 6, 3, 0, 2, 0, 1);
    LN(1.5f, 5, 4.5f, 5, 0xFF000062u), BOXF(0.5f, 6.5f, 2.5f, 8.5f, 0xFF000063u), BOX(6.4f, 5.6f, 9.6f, 8.4f, 0xFF000064u);
    qbrt_line(0, 0, 11, 9, 0xFF000065u, 0, 0, 8), qbrt_line(-1, -1, -2, 0, 0xFF000066u, 0, 0, 1 | 4 | 2 | 8);
    Show(img, "default colour, rounding, LINE -(x,y) and STEP");
    qbrt_system(0);
}
