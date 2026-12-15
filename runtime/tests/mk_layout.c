/* Driver for conformance/pending/mk_layout.bas: the same calls qbooster would generate. */
#include "qbrt.h"

#include <string.h>

static void text(const char *s) { qbrt_print(qbrt_str_lit(s, (int32_t)strlen(s))); }
static void num(int64_t v) { qbrt_print_num(qbrt_str_i64(v)); }

/* Sub Dump (s As String) */
static void dump(qbrt_str *s) {
    num(s->len);
    for (int32_t i = 0; i < s->len; i++)
        num((unsigned char)s->chr[i]);
    qbrt_print_newline();
    qbrt_tmp_cleanup();
}

static void heading(const char *s) {
    text(s);
    qbrt_print_newline();
    qbrt_tmp_cleanup();
}

void qbrt_program(void) {
    volatile double v, z;
    float n;

    heading("MKI$");
    dump(qbrt_mki(0));
    dump(qbrt_mki(1));
    dump(qbrt_mki(-1));
    dump(qbrt_mki(256));
    dump(qbrt_mki(-2));
    dump(qbrt_mki(32767));
    dump(qbrt_mki(-32768));
    dump(qbrt_mki(0x1234));
    dump(qbrt_mki((int16_t)70000));
    dump(qbrt_mki((int16_t)qbrt_qbr_double_to_long(3.7)));
    dump(qbrt_mki((int16_t)qbrt_qbr_double_to_long(2.5)));
    dump(qbrt_mki((int16_t)qbrt_qbr_double_to_long(-2.5)));

    heading("MKL$");
    dump(qbrt_mkl(0));
    dump(qbrt_mkl(1));
    dump(qbrt_mkl(-1));
    dump(qbrt_mkl(0x12345678));
    dump(qbrt_mkl(2147483647));
    dump(qbrt_mkl(INT32_MIN));
    dump(qbrt_mkl(65536));
    dump(qbrt_mkl(qbrt_qbr_double_to_long(3.5)));
    dump(qbrt_mkl(qbrt_qbr_double_to_long(2.5)));

    heading("MKS$");
    dump(qbrt_mks(0));
    dump(qbrt_mks(1));
    dump(qbrt_mks(1.5f));
    dump(qbrt_mks(-0.1f));
    dump(qbrt_mks(3.25f));
    dump(qbrt_mks(1e-45f));
    dump(qbrt_mks(3.4e38f));
    dump(qbrt_mks(16777217.0f));

    heading("MKD$");
    dump(qbrt_mkd(0));
    dump(qbrt_mkd(1));
    dump(qbrt_mkd(1.5));
    dump(qbrt_mkd(-0.1));
    dump(qbrt_mkd(3.14159265358979));
    dump(qbrt_mkd(1e-310));
    dump(qbrt_mkd(1.7976931348623157e308));

    heading("specials");
    z = 0;
    v = 1e308;
    v = v * 10;
    dump(qbrt_mkd(v));
    dump(qbrt_mkd(-v));
    dump(qbrt_mkd(v - v));
    dump(qbrt_mkd(-z));
    n = (float)v;
    dump(qbrt_mks(n));
    dump(qbrt_mks(-n));
    dump(qbrt_mks((float)-z));
    n = (float)(v - v);
    dump(qbrt_mks(n));

    qbrt_system(0);
}
