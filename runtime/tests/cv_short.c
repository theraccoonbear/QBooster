/* Driver for conformance/pending/cv_short.bas. A failing call records the
 * error in qbrt_new_error and returns; the driver stands in for qbrt_check()
 * and the ON ERROR handler by printing the code, clearing it and going on
 * to the next statement (RESUME NEXT). */
#include "qbrt.h"

#include <string.h>

static qbrt_str *lit(const char *x) { return qbrt_str_lit(x, (int32_t)strlen(x)); }
static void text(const char *x) { qbrt_print(lit(x)); }
static void num(int64_t v) { qbrt_print_num(qbrt_str_i64(v)); }
static void nl(void) { qbrt_print_newline(); qbrt_tmp_cleanup(); }

/* One statement `r = CVx(...)` after `Print "label";`; the handler prints
 * " err" and the code, then resumes at the next statement. */
#define TRY(label, call)                  \
    do {                                  \
        text(label);                      \
        qbrt_tmp_cleanup();               \
        double v_ = (call);               \
        if (qbrt_new_error) {             \
            int32_t code_ = qbrt_new_error; \
            qbrt_new_error = 0;           \
            text(" err");                 \
            num(code_);                   \
            nl();                         \
        } else {                          \
            r = v_;                       \
        }                                 \
        qbrt_tmp_cleanup();               \
    } while (0)

void qbrt_program(void) {
    double r = 0;

    TRY("a", qbrt_cvi(lit("A")));
    TRY("b", qbrt_cvi(lit("")));
    TRY("c", qbrt_cvl(lit("ABC")));
    TRY("d", qbrt_cvs(lit("ABC")));
    TRY("e", qbrt_cvd(lit("ABCDEFG")));
    TRY("f", qbrt_cvi(qbrt_mkl(1)));
    qbrt_print_num(qbrt_str_double(r)); nl();
    TRY("g", qbrt_cvl(qbrt_mki(1)));
    TRY("h", qbrt_cvd(qbrt_mks(1)));
    TRY("i", qbrt_cvd(qbrt_mkd(1)));
    qbrt_print_num(qbrt_str_double(r)); nl();

    qbrt_system(0);
}
