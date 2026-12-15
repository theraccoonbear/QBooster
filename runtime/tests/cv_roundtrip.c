/* Driver for conformance/pending/cv_roundtrip.bas: the same calls qbooster would generate.
 * Mid$/Right$ are the string library's (issue #4); here they slice the bytes. */
#include "qbrt.h"

#include <string.h>

static qbrt_str *lit(const char *x) { return qbrt_str_lit(x, (int32_t)strlen(x)); }
static qbrt_str *bytes(const char *x, int32_t n) { return qbrt_str_lit(x, n); }
static void text(const char *x) { qbrt_print(lit(x)); }
static void num(int64_t v) { qbrt_print_num(qbrt_str_i64(v)); }
static void sng(float v) { qbrt_print_num(qbrt_str_single(v)); }
static void dbl(double v) { qbrt_print_num(qbrt_str_double(v)); }
static void nl(void) { qbrt_print_newline(); qbrt_tmp_cleanup(); }
static void heading(const char *x) { text(x); nl(); }
static qbrt_str *mid(qbrt_str *t, int32_t start, int32_t len) {
    if (start - 1 + len > t->len)
        len = t->len - (start - 1);
    return qbrt_str_lit(t->chr + start - 1, len);
}

void qbrt_program(void) {
    volatile double v, z;
    qbrt_str *t;

    heading("round trips");
    num(qbrt_cvi(qbrt_mki(0))); num(qbrt_cvi(qbrt_mki(1))); num(qbrt_cvi(qbrt_mki(-5)));
    num(qbrt_cvi(qbrt_mki(32767))); num(qbrt_cvi(qbrt_mki(-32768))); nl();
    num(qbrt_cvl(qbrt_mkl(0))); num(qbrt_cvl(qbrt_mkl(-70000))); num(qbrt_cvl(qbrt_mkl(2147483647)));
    num(qbrt_cvl(qbrt_mkl(INT32_MIN))); nl();
    sng(qbrt_cvs(qbrt_mks(0))); sng(qbrt_cvs(qbrt_mks(3.25f))); sng(qbrt_cvs(qbrt_mks(-0.5f)));
    sng(qbrt_cvs(qbrt_mks(0.1f))); sng(qbrt_cvs(qbrt_mks(16777217.0f))); sng(qbrt_cvs(qbrt_mks(1e-45f))); nl();
    dbl(qbrt_cvd(qbrt_mkd(0))); dbl(qbrt_cvd(qbrt_mkd(-2.5))); dbl(qbrt_cvd(qbrt_mkd(0.1)));
    dbl(qbrt_cvd(qbrt_mkd(3.14159265358979))); dbl(qbrt_cvd(qbrt_mkd(1e-310))); nl();
    num(-(qbrt_cvd(qbrt_mkd(0.1)) == 0.1));
    num(-(qbrt_cvs(qbrt_mks(0.1f)) == 0.1f));
    num(-(qbrt_cvs(qbrt_mks(0.1f)) == 0.1f)); nl();

    heading("specials");
    z = 0;
    v = 1e308;
    v = v * 10;
    num(-(qbrt_cvd(qbrt_mkd(v)) == v)); num(-(qbrt_cvd(qbrt_mkd(-v)) == -v));
    num(-((double)qbrt_cvs(qbrt_mks((float)v)) == v)); num(-((double)qbrt_cvs(qbrt_mks((float)-v)) == -v)); nl();
    {
        double a = qbrt_cvd(qbrt_mkd(v - v)), b = qbrt_cvd(qbrt_mkd(v - v));
        num(-(a == b));
    }
    dbl(qbrt_cvd(qbrt_mkd(-z))); nl();

    heading("raw byte strings");
    num(qbrt_cvi(lit("AB"))); num(qbrt_cvi(bytes("\xff\xff", 2))); num(qbrt_cvi(bytes("\x00\x80", 2)));
    num(qbrt_cvi(bytes("\x00\x00", 2))); nl();
    num(qbrt_cvl(lit("ABCD"))); num(qbrt_cvl(bytes("\xff\xff\xff\x7f", 4))); num(qbrt_cvl(bytes("\x00\x00\x00\x80", 4))); nl();
    sng(qbrt_cvs(bytes("\x00\x00\xc0\x3f", 4))); sng(qbrt_cvs(lit("ABCD"))); nl();
    dbl(qbrt_cvd(bytes("\x00\x00\x00\x00\x00\x00\xf8\x3f", 8))); dbl(qbrt_cvd(lit("ABCDEFGH"))); nl();

    heading("longer than the width");
    num(qbrt_cvi(lit("ABCD"))); num(qbrt_cvi(qbrt_mkl(1))); num(qbrt_cvi(qbrt_mkl(65536 + 7))); nl();
    num(qbrt_cvl(lit("ABCDEFGH"))); num(qbrt_cvl(qbrt_mkd(1))); nl();
    sng(qbrt_cvs(lit("ABCDEF"))); sng(qbrt_cvs(qbrt_mkd(1))); nl();
    dbl(qbrt_cvd(lit("ABCDEFGHIJ"))); dbl(qbrt_cvd(qbrt_str_add(qbrt_mks(1), qbrt_mks(2)))); nl();
    num(qbrt_cvi(qbrt_str_add(qbrt_mki(4), qbrt_mki(9)))); num(qbrt_cvl(qbrt_str_add(qbrt_mki(1), qbrt_mki(1)))); nl();

    heading("concatenated records");
    t = qbrt_str_new_var();
    qbrt_str_set(t, qbrt_str_add(qbrt_str_add(qbrt_str_add(qbrt_mki(-3), qbrt_mkl(100000)), qbrt_mks(2.5f)), qbrt_mkd(-1.25)));
    qbrt_tmp_cleanup();
    num(t->len); nl();
    num(qbrt_cvi(mid(t, 1, 2))); num(qbrt_cvl(mid(t, 3, 4))); sng(qbrt_cvs(mid(t, 7, 4))); dbl(qbrt_cvd(mid(t, 11, 8))); nl();
    num(qbrt_cvi(t)); num(qbrt_cvl(mid(t, 3, t->len))); sng(qbrt_cvs(mid(t, t->len - 11, 12))); dbl(qbrt_cvd(mid(t, t->len - 7, 8))); nl();

    qbrt_system(0);
}
