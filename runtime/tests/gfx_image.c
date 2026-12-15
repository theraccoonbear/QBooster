/* Driver for conformance/pending/gfx_image.bas: the same calls qbooster would generate. */
#include "gfx_driver.h"

void qbrt_program(void) {
    int32_t a, b, c, d, e, f, g, t, u, h[10];
    int16_t i;

    PL("start"), PI(qbrt_dest_get()), PI(qbrt_source_get()), PI(qbrt_console());
    NL();
    PL("text sizes"), PI(qbrt_width(0, 0)), PI(qbrt_height(0, 0)), PI(qbrt_width(0, 1)), PI(qbrt_height(0, 1));
    PI(qbrt_width(qbrt_console(), 1)), PI(qbrt_height(qbrt_console(), 1));
    NL();

    a = qbrt_newimage(10, 5, 32, 1), b = qbrt_newimage(3, 4, 32, 1), c = qbrt_newimage(1, 1, 32, 1);
    PL("new"), PI(a), PI(b), PI(c), PI(qbrt_width(a, 1)), PI(qbrt_height(a, 1)), PI(qbrt_width(b, 1));
    PI(qbrt_height(b, 1)), PI(qbrt_width(c, 1)), PI(qbrt_height(c, 1));
    NL();
    qbrt_freeimage(b, 1);
    d = qbrt_newimage(2, 7, 32, 1);
    PL("reuse"), PI(d), PI(qbrt_width(d, 1)), PI(qbrt_height(d, 1));
    NL();
    qbrt_freeimage(a, 1), qbrt_freeimage(c, 1);
    e = qbrt_newimage(2, 2, 32, 1), f = qbrt_newimage(3, 3, 32, 1), g = qbrt_newimage(640, 480, 32, 1);
    PL("lifo"), PI(e), PI(f), PI(g);
    NL();

    qbrt_dest(e), t = qbrt_dest_get(), u = qbrt_width(0, 0), qbrt_dest(qbrt_console());
    PL("dest"), PI(t), PI(u);
    NL();
    qbrt_dest(e), qbrt_freeimage(e, 1), t = qbrt_dest_get(), qbrt_dest(qbrt_console());
    PL("dest after free"), PI(t);
    NL();
    qbrt_source(f), t = qbrt_source_get(), qbrt_source(qbrt_console());
    PL("source"), PI(t);
    NL();
    qbrt_source(f), qbrt_freeimage(f, 1), t = qbrt_source_get(), qbrt_source(qbrt_console());
    PL("source after free"), PI(t);
    NL();
    qbrt_dest(0), t = qbrt_dest_get(), u = qbrt_width(0, 0), qbrt_dest(qbrt_console());
    PL("dest 0"), PI(t), PI(u);
    NL();
    qbrt_source(0), t = qbrt_source_get(), qbrt_source(qbrt_console());
    PL("source 0"), PI(t), PI(qbrt_source_get());
    NL();
    qbrt_dest(g), t = qbrt_height(0, 0), u = qbrt_width(0, 0), qbrt_dest(qbrt_console());
    PL("640x480"), PI(u), PI(t);
    NL();

    PL("blend"), PI(qbrt_blend_get(g, 1));
    NL();
    qbrt_dontblend(g, 1), PI(qbrt_blend_get(g, 1));
    NL();
    qbrt_blend(g, 1), PI(qbrt_blend_get(g, 1));
    NL();
    qbrt_dest(g), qbrt_dontblend(0, 0), t = qbrt_blend_get(0, 0), qbrt_dest(qbrt_console());
    PI(t), PI(qbrt_blend_get(g, 1));
    NL();
    qbrt_dest(g), qbrt_blend(0, 0), t = qbrt_blend_get(0, 0), qbrt_dest(qbrt_console());
    PI(t), PI(qbrt_blend_get(g, 1)), PI(qbrt_blend_get(0, 1)), PI(qbrt_blend_get(qbrt_console(), 1));
    NL();

    qbrt_dontblend(g, 1), qbrt_freeimage(g, 1);
    a = qbrt_newimage(5, 5, 32, 1);
    PL("fresh after freeing a dontblend image"), PI(a), PI(qbrt_blend_get(a, 1));
    NL();
    qbrt_source(a);
    PL("initial pixels"), PD(qbrt_point(0, 0)), PD(qbrt_point(4, 4)), PD(qbrt_point(2, 3));
    NL();
    qbrt_source(qbrt_console());

    for (i = 0; i <= 9; i++)
        h[i] = qbrt_newimage(i + 1, 2 * i + 1, 32, 1);
    for (i = 0; i <= 9; i += 2)
        qbrt_freeimage(h[i], 1);
    for (i = 0; i <= 9; i += 2)
        h[i] = qbrt_newimage(3, 3, 32, 1);
    for (i = 0; i <= 9; i++) {
        PI(h[i]), PI(qbrt_width(h[i], 1)), PI(qbrt_height(h[i], 1));
        NL();
    }
    qbrt_system(0);
}
