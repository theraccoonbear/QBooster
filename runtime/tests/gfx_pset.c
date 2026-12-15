/* Driver for conformance/pending/gfx_pset.bas: the same calls qbooster would generate. */
#include "gfx_driver.h"

static qbrt_str *hexpoint(float x, float y) { return hex((uint64_t)qbrt_qbr(qbrt_point(x, y))); }

void qbrt_program(void) {
    int32_t img, big, x, y, a, al[6];
    int16_t i, j;
    uint32_t d[4], c;
    qbrt_str *s = qbrt_str_new_var();
    int64_t h;
    double p;

    d[0] = 0, d[1] = 0xFF102030u, d[2] = 0x80FFFFFFu, d[3] = 0x01ABCDEFu;
    al[0] = 0, al[1] = 1, al[2] = 127, al[3] = 128, al[4] = 200, al[5] = 255;

    img = qbrt_newimage(8, 2, 32, 1);
    LINE_OUT("blend: rows are destinations, columns alpha 0 1 127 128 200 255");
    for (j = 0; j <= 1; j++) {
        for (i = 0; i <= 3; i++) {
            qbrt_dest(img);
            qbrt_dontblend(0, 0);
            for (x = 0; x <= 5; x++)
                qbrt_pset((float)x, 0, d[i], 2);
            if (j == 0)
                qbrt_blend(0, 0);
            for (x = 0; x <= 5; x++)
                qbrt_pset((float)x, 0, qbrt_rgba32(200, 100, 7, al[x]), 2);
            qbrt_source(img);
            qbrt_str_set(s, L(""));
            for (x = 0; x <= 5; x++)
                append(s, qbrt_str_add(hexpoint((float)x, 0), L(" ")));
            qbrt_dest(qbrt_console());
            P(s);
            NL();
        }
        if (j == 0)
            LINE_OUT("dontblend: the same");
    }

    LINE_OUT("coordinates");
    qbrt_dest(img), qbrt_blend(0, 0);
    qbrt_line(0, 0, 7, 1, 0, 2, 0, 1 | 8);
    qbrt_pset(2.5f, 0, 0xFF000001u, 2), qbrt_pset(3.5f, 0, 0xFF000002u, 2), qbrt_pset(-0.5f, 1, 0xFF000003u, 2);
    qbrt_pset(-0.6f, 1, 0xFF000004u, 2);
    qbrt_pset(7.4f, 1.5f, 0xFF000005u, 2), qbrt_pset(8, 0, 0xFF000006u, 2), qbrt_pset(0, -1, 0xFF000007u, 2);
    qbrt_pset(5.5f, 0.5f, 0xFF000008u, 2);
    qbrt_source(img);
    qbrt_dest(qbrt_console());
    qbrt_str_set(s, L(""));
    for (y = 0; y <= 1; y++)
        for (x = 0; x <= 7; x++)
            append(s, qbrt_str_add(hexpoint((float)x, (float)y), L(" ")));
    P(s);
    NL();
    PD(qbrt_point(-1, 0)), PD(qbrt_point(8, 0)), PD(qbrt_point(0, 2)), PD(qbrt_point(0, -1)), PD(qbrt_point(7.5f, 0));
    PD(qbrt_point(6.5f, 0)), PD(qbrt_point(-0.5f, 0)), PD(qbrt_point(2.5f, 0));
    NL();
    p = qbrt_point(1000000, 0), c = (uint32_t)qbrt_qbr(qbrt_point(-1, -1));
    PD(p), PI(c);
    NL();

    LINE_OUT("default colour and STEP");
    qbrt_dest(img);
    qbrt_line(0, 0, 7, 1, 0, 2, 0, 1 | 8);
    qbrt_pset(0, 0, 0, 0);
    qbrt_color(0x80402010u, 0, 0, 0, 1);
    qbrt_pset(1, 0, 0, 0);
    qbrt_color(0xFF112233u, 0, 0, 0, 1);
    qbrt_pset(2, 0, 0, 0);
    qbrt_pset(1, 1, 0xFFABCDEFu, 1 | 2);
    qbrt_pset(1, -1, 0, 1);
    qbrt_pset(0.5f, 0.5f, 0xFF000009u, 1 | 2);
    qbrt_dest(qbrt_console());
    qbrt_str_set(s, L(""));
    for (y = 0; y <= 1; y++)
        for (x = 0; x <= 7; x++)
            append(s, qbrt_str_add(hexpoint((float)x, (float)y), L(" ")));
    P(s);
    NL();

    LINE_OUT("checksums: every source alpha over source channel 0-255 and 32 destination values");
    big = qbrt_newimage(256, 32, 32, 1);
    qbrt_source(big);
    for (a = 0; a <= 255; a++) {
        qbrt_dest(big);
        qbrt_dontblend(0, 0);
        for (y = 0; y <= 31; y++)
            for (x = 0; x <= 255; x++)
                qbrt_pset((float)x, (float)y,
                          qbrt_rgba32(y * 8 + 7 * (y & 1), 255 - y * 8, (x + y * 8) & 255, y * 8 + 3), 2);
        qbrt_blend(0, 0);
        for (y = 0; y <= 31; y++)
            for (x = 0; x <= 255; x++)
                qbrt_pset((float)x, (float)y, qbrt_rgba32(x, x ^ 85, 255 - x, a), 2);
        h = 0;
        for (y = 0; y <= 31; y++) {
            for (x = 0; x <= 255; x++) {
                c = (uint32_t)qbrt_qbr(qbrt_point((float)x, (float)y));
                h = (h * 31 + c) & 0xFFFFFFFFLL;
            }
        }
        qbrt_dest(qbrt_console());
        PI(a), P(hex((uint64_t)h));
        NL();
    }
    qbrt_freeimage(big, 1);

    LINE_OUT("checksum: every source alpha over every destination alpha");
    big = qbrt_newimage(256, 256, 32, 1);
    qbrt_source(big);
    qbrt_dest(big);
    qbrt_dontblend(0, 0);
    for (y = 0; y <= 255; y++)
        for (x = 0; x <= 255; x++)
            qbrt_pset((float)x, (float)y, qbrt_rgba32(90, 180, 45, y), 2);
    qbrt_blend(0, 0);
    for (y = 0; y <= 255; y++)
        for (x = 0; x <= 255; x++)
            qbrt_pset((float)x, (float)y, qbrt_rgba32(200, 10, 130, x), 2);
    qbrt_dest(qbrt_console());
    for (y = 0; y <= 255; y++) {
        h = 0;
        for (x = 0; x <= 255; x++) {
            c = (uint32_t)qbrt_qbr(qbrt_point((float)x, (float)y));
            h = (h * 31 + c) & 0xFFFFFFFFLL;
        }
        if ((y & 15) == 0 || y == 255) {
            PI(y), P(hex((uint64_t)h)), PL(" "), P(hexpoint(0, (float)y)), PL(" "), P(hexpoint(127, (float)y));
            PL(" "), P(hexpoint(128, (float)y)), PL(" "), P(hexpoint(255, (float)y));
        } else {
            PI(y), P(hex((uint64_t)h));
        }
        NL();
    }
    qbrt_system(0);
}
