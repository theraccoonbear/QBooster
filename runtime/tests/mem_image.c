/* Driver for conformance/pending/mem_image.bas: the same calls qbooster would generate. */
#include "gfx_driver.h"

static void line(qbrt_mem *m) {
    PI(m->size), PI(m->type), PI(m->elementsize), PI(m->image), PI(m->sound), PI(qbrt_memexists(m));
    NL();
}

void qbrt_program(void) {
    int32_t img, img2, k, p1, p2, p3, v;
    qbrt_mem m, m2;
    int64_t o, e;
    uint8_t a;

    img = qbrt_newimage(3, 2, 32, 1);
    m = qbrt_memimage(img, 1);
    line(&m);
    qbrt_dest(img);
    qbrt_pset(1, 0, qbrt_rgba32(10, 20, 30, 255), 2);
    qbrt_pset(2, 1, qbrt_rgba32(200, 100, 50, 128), 2);
    qbrt_dest(qbrt_console());
    for (k = 0; k <= 7; k++)
        P(right(qbrt_str_add(L("0"), hex(qbrt_memget_u8(&m, m.offset + 4 + k))), 2));
    NL();
    o = m.offset + 3;
    e = m.offset + m.size;
    while (o < e) {
        a = qbrt_memget_u8(&m, o);
        v = a;
        a = (uint8_t)(v * 3 / 4);
        qbrt_memput_from(&m, o, &a, 1);
        o = o + 4;
    }
    qbrt_source(img);
    p1 = (int32_t)qbrt_qbr(qbrt_point(1, 0));
    p2 = (int32_t)qbrt_qbr(qbrt_point(2, 1));
    p3 = (int32_t)qbrt_qbr(qbrt_point(0, 0));
    qbrt_source(qbrt_console());
    P(hex((uint32_t)p1)), PL(" "), P(hex((uint32_t)p2)), PL(" "), P(hex((uint32_t)p3));
    NL();
    qbrt_memput_from(&m, m.offset, &(uint32_t){0xFF00FF00u}, 4);
    qbrt_source(img);
    p1 = (int32_t)qbrt_qbr(qbrt_point(0, 0));
    qbrt_source(qbrt_console());
    P(hex((uint32_t)p1));
    NL();
    m2 = qbrt_memimage(img, 1);
    PI(qbrt_memexists(&m2)), PI(m2.offset == m.offset ? -1 : 0), PI(m2.size);
    NL();
    qbrt_dest(img);
    m2 = qbrt_memimage(0, 0);
    qbrt_dest(qbrt_console());
    PI(m2.image), PI(m2.size);
    NL();
    img2 = qbrt_newimage(2, 2, 32, 1);
    m2 = qbrt_memimage(img2, 1);
    PI(m2.size), PI(m2.image);
    NL();
    qbrt_memfree(&m2);
    PL("after memfree"), PI(qbrt_memexists(&m2));
    NL();
    qbrt_freeimage(img, 1);
    PL("after freeimage"), PI(qbrt_memexists(&m)), PI(qbrt_memexists(&m2));
    NL();
    qbrt_freeimage(img2, 1);
    qbrt_system(0);
}
