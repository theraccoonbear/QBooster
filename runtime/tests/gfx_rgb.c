/* Driver for conformance/pending/gfx_rgb.bas: the same calls qbooster would generate. */
#include "gfx_driver.h"

void qbrt_program(void) {
    int32_t v[9] = {-70000, -1, 0, 1, 127, 128, 255, 256, 70000};
    uint32_t c[6];
    int16_t i, r, g, b;
    int32_t img;
    qbrt_str *s = qbrt_str_new_var();

    LINE_OUT("_RGB32 and _RGBA32 clamping");
    for (i = 0; i <= 8; i++) {
        PI(v[i]);
        P(hex(qbrt_rgb32_3(v[i], 0, 0))), PL(" "), P(hex(qbrt_rgb32_3(0, v[i], 0))), PL(" ");
        P(hex(qbrt_rgb32_3(0, 0, v[i]))), PL(" ");
        qbrt_tmp_cleanup();
        P(hex(qbrt_rgb32_1(v[i]))), PL(" "), P(hex(qbrt_rgb32_2(v[i], 100))), PL(" ");
        P(hex(qbrt_rgb32_2(100, v[i]))), PL(" ");
        qbrt_tmp_cleanup();
        P(hex(qbrt_rgb32_4(1, 2, 3, v[i]))), PL(" "), P(hex(qbrt_rgba32(v[i], 2, 3, 4))), PL(" ");
        P(hex(qbrt_rgba32(1, 2, 3, v[i])));
        NL();
    }
    P(hex(qbrt_rgb32_3(qbrt_qbr_float_to_long(2.5f), qbrt_qbr_float_to_long(3.5f), qbrt_qbr_float_to_long(254.5f))));
    PL(" ");
    P(hex(qbrt_rgba32(qbrt_qbr_float_to_long(0.5f), qbrt_qbr_float_to_long(1.5f), qbrt_qbr_float_to_long(-0.5f),
                      qbrt_qbr_float_to_long(127.5f))));
    NL();

    LINE_OUT("channel extraction");
    c[0] = 0, c[1] = 0xFFFFFFFFu, c[2] = 0x12345678u, c[3] = 0x80FF7F01u, c[4] = 0x7F000080u, c[5] = 0xFFu;
    for (i = 0; i <= 5; i++) {
        P(hex(c[i])), PI(qbrt_alpha32(c[i])), PI(qbrt_red32(c[i])), PI(qbrt_green32(c[i])), PI(qbrt_blue32(c[i]));
        NL();
    }

    LINE_OUT("_RGB and _RGBA with a 32-bit destination");
    img = qbrt_newimage(4, 4, 32, 1);
    qbrt_dest(img);
    for (i = 0; i <= 8; i++) {
        c[0] = qbrt_rgb(v[i], 7, 9, 0, 0);
        c[1] = qbrt_rgba(v[i], 7, 9, 200, 0, 0);
        c[2] = qbrt_rgba(1, 2, 3, v[i], 0, 0);
        c[3] = qbrt_rgb(3, v[i], v[i], 0, 0);
        qbrt_dest(qbrt_console());
        P(hex(c[0])), PL(" "), P(hex(c[1])), PL(" "), P(hex(c[2])), PL(" "), P(hex(c[3]));
        NL();
        qbrt_dest(img);
    }
    qbrt_dest(qbrt_console());

    LINE_OUT("_RGB and _RGBA with a text destination (nearest of 16 palette entries)");
    for (r = 0; r <= 255; r += 51) {
        qbrt_str_set(s, L(""));
        for (g = 0; g <= 255; g += 51) {
            for (b = 0; b <= 255; b += 51)
                append(s, hex(qbrt_rgb(r, g, b, 0, 0)));
            append(s, L(" "));
        }
        P(s);
        NL();
    }
    for (r = 0; r <= 255; r += 85) {
        qbrt_str_set(s, L(""));
        for (g = 0; g <= 255; g += 85) {
            for (b = 0; b <= 255; b += 85) {
                append(s, qbrt_str_add(hex(qbrt_rgba(r, g, b, 0, 0, 0)), hex(qbrt_rgb(r + 20, g - 20, b + 30, 0, 0))));
            }
            append(s, L(" "));
        }
        P(s);
        NL();
    }
    PI(qbrt_rgb(170, 0, 0, 0, 0)), PI(qbrt_rgb(85, 85, 255, 0, 0)), PI(qbrt_rgb(255, 255, 255, 0, 0));
    PI(qbrt_rgb(-5, 300, 128, 0, 0)), PI(qbrt_rgba(128, 128, 128, 255, 0, 0));
    NL();

    LINE_OUT("explicit image argument");
    P(hex(qbrt_rgb(10, 20, 30, img, 1))), PL(" "), P(hex(qbrt_rgba(10, 20, 30, 40, img, 1)));
    PI(qbrt_rgb(10, 20, 200, 0, 1)), PI(qbrt_rgba(200, 200, 0, 9, 0, 1)), PI(qbrt_rgb(0, 170, 170, qbrt_console(), 1));
    NL();
    qbrt_dest(0);
    c[0] = qbrt_rgb(255, 85, 85, 0, 0);
    c[1] = qbrt_rgb(255, 255, 85, img, 1);
    c[2] = qbrt_rgb32_3(1, 2, 3);
    qbrt_dest(qbrt_console());
    PI(c[0]), P(hex(c[1])), PL(" "), P(hex(c[2]));
    NL();
    qbrt_system(0);
}
