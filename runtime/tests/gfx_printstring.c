/* Driver for conformance/pending/gfx_printstring.bas: the same calls qbooster would generate. */
#include "gfx_driver.h"

static uint32_t pt(int x, int y) { return (uint32_t)qbrt_qbr(qbrt_point((float)x, (float)y)); }

static void Glyphs(int32_t img, int16_t fnt) {
    int16_t c, x, y, b;
    uint32_t p;
    qbrt_str *s = qbrt_str_new_var();
    int32_t odd = 0;
    for (c = 0; c <= 255; c++) {
        qbrt_dest(img);
        qbrt_dontblend(0, 0);
        qbrt_line(0, 0, 7, 15, 0x12345678u, 2, 0, 1 | 8);
        qbrt_blend(0, 0);
        qbrt_printstring(0, 0, chr(c), 0, 0);
        qbrt_tmp_cleanup();
        qbrt_source(img);
        qbrt_str_set(s, L(""));
        for (y = 0; y <= 15; y++) {
            b = 0;
            for (x = 0; x <= 7; x++) {
                p = pt(x, y);
                if (p == 0xFFFFFFFFu)
                    b = b + (1 << (7 - x));
                else if (y >= fnt && p != 0x12345678u)
                    odd = odd + 1;
                else if (y < fnt && p != 0xFF000000u)
                    odd = odd + 1;
            }
            if (y < fnt)
                append(s, right(qbrt_str_add(L("0"), hex((uint16_t)b)), 2));
        }
        qbrt_dest(qbrt_console());
        PI(c), P(s);
        NL();
    }
    PL("pixels neither glyph, background nor untouched:"), PI(odd);
    NL();
}

static void Show(int32_t img, const char *title) {
    int16_t x, y;
    qbrt_str *s = qbrt_str_new_var();
    uint32_t p;
    qbrt_source(img);
    qbrt_dest(qbrt_console());
    LINE_OUT(title);
    for (y = 0; y <= qbrt_height(img, 1) - 1; y++) {
        qbrt_str_set(s, L(""));
        for (x = 0; x <= qbrt_width(img, 1) - 1; x++) {
            p = pt(x, y);
            if (p == 0xFF336699u)
                append(s, L("."));
            else if (p == 0xFFFFFF00u)
                append(s, L("F"));
            else if (p == 0xFF0000FFu)
                append(s, L("B"));
            else
                append(s, L("?"));
        }
        P(s);
        NL();
    }
}

static void Canvas(int32_t img) {
    qbrt_dest(img);
    qbrt_line(0, 0, (float)(qbrt_width(img, 1) - 1), (float)(qbrt_height(img, 1) - 1), 0xFF336699u, 2, 0, 1 | 8);
}

static void ps(float x, float y, const char *s) {
    qbrt_printstring(x, y, L(s), 0, 0);
    qbrt_tmp_cleanup();
}

void qbrt_program(void) {
    int32_t img, can, t;
    int16_t k, m;

    img = qbrt_newimage(8, 16, 32, 1);
    qbrt_dest(img), t = qbrt_font_get(0, 0), qbrt_dest(qbrt_console());
    PL("font 16 (default for a 32-bit _NEWIMAGE, font"), PI(t), PL(")");
    NL();
    Glyphs(img, 16);
    qbrt_font_set(14, img, 1);
    LINE_OUT("font 14");
    Glyphs(img, 14);
    qbrt_font_set(8, img, 1);
    qbrt_dest(img), t = qbrt_font_get(0, 0), qbrt_dest(qbrt_console());
    PL("font 8"), PI(t);
    NL();
    Glyphs(img, 8);

    can = qbrt_newimage(24, 18, 32, 1);
    for (m = 1; m <= 3; m++) {
        Canvas(can);
        qbrt_color(0xFFFFFF00u, 0xFF0000FFu, 0, 0, 1 | 2);
        if (m == 1)
            qbrt_printmode(2, 0, 0);
        if (m == 2)
            qbrt_printmode(3, 0, 0);
        if (m == 3)
            qbrt_printmode(1, 0, 0);
        ps(1, 1, "Ab#");
        if (m == 1)
            Show(can, "_KEEPBACKGROUND");
        if (m == 2)
            Show(can, "_ONLYBACKGROUND");
        if (m == 3)
            Show(can, "_FILLBACKGROUND");
    }

    Canvas(can);
    qbrt_color(0xFFFFFF00u, 0xFF0000FFu, 0, 0, 1 | 2);
    ps(-3, -5, "XY");
    ps(19, 9, "Z");
    ps(9, 30, "Q");
    ps(-20, 0, "W");
    ps(5, 5, "");
    Show(can, "negative and partial offsets");

    Canvas(can);
    ps(2.7f, 1.2f, "%");
    ps(12.5f, -0.9f, "%");
    Show(can, "fractional positions");
    Canvas(can);
    ps(-0.5f, 2.9f, "/");
    ps(14.9f, -1.5f, "/");
    Show(can, "fractional negative positions");

    Canvas(can);
    qbrt_font_set(8, 0, 0);
    ps(0, 0, "hi");
    qbrt_font_set(16, 0, 0);
    ps(16, 1, "j");
    Show(can, "_FONT 8 then 16 on the destination");

    LINE_OUT("alpha colours");
    for (k = 0; k <= 3; k++) {
        Canvas(can);
        if (k == 0)
            qbrt_color(0x80FF0000u, 0x40000000u, 0, 0, 1 | 2);
        if (k == 1)
            qbrt_color(0x7F00FF00u, 0xC0FFFFFFu, 0, 0, 1 | 2);
        if (k == 2)
            qbrt_color(0xFFFF0000u, 0, 0, 0, 1 | 2);
        if (k == 3)
            qbrt_color(0x01FFFFFFu, 0xFE000000u, 0, 0, 1 | 2);
        qbrt_printstring(0, 0, qbrt_str_add(chr(219), L(" ")), 0, 0);
        qbrt_tmp_cleanup();
        qbrt_source(can), qbrt_dest(qbrt_console());
        P(hex(pt(1, 1))), PL(" "), P(hex(pt(12, 1))), PL(" "), P(hex(pt(1, 15))), PL(" "), P(hex(pt(20, 3)));
        NL();
    }
    qbrt_dest(can), qbrt_dontblend(0, 0);
    qbrt_color(0x80FF0000u, 0x40000000u, 0, 0, 1 | 2);
    qbrt_printstring(0, 0, qbrt_str_add(chr(219), L(" ")), 0, 0);
    qbrt_tmp_cleanup();
    qbrt_source(can), qbrt_dest(qbrt_console());
    PL("dontblend "), P(hex(pt(1, 1))), PL(" "), P(hex(pt(12, 1))), PL(" "), P(hex(pt(20, 3)));
    NL();

    LINE_OUT("image argument");
    qbrt_dest(can), qbrt_blend(0, 0), qbrt_color(0xFFFFFF00u, 0xFF0000FFu, 0, 0, 1 | 2);
    Canvas(can);
    qbrt_dest(img);
    qbrt_printstring(4, 2, L("k"), can, 2);
    qbrt_tmp_cleanup();
    t = qbrt_dest_get();
    qbrt_dest(qbrt_console());
    PI(t), PI(img);
    NL();
    qbrt_printstring(14, 2, L("k"), can, 2);
    qbrt_tmp_cleanup();
    PI(qbrt_dest_get());
    NL();
    Show(can, "printed through the image argument, with that image's colours");
    qbrt_system(0);
}
