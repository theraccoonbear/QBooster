/* Driver for conformance/pending/cv_short.bas. ON ERROR GOTO / RESUME NEXT
 * are not in the runtime yet, so the driver replaces qbrt_error with one
 * that jumps back to its own handler; the real one stops the program. */
#include "qbrt.h"

#include <setjmp.h>
#include <string.h>

static jmp_buf handler;
static int err_code;

void qbrt_error(int code) {
    err_code = code;
    longjmp(handler, 1);
}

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
        if (setjmp(handler) == 0) {       \
            r = (call);                   \
        } else {                          \
            text(" err");                 \
            num(err_code);                \
            nl();                         \
        }                                 \
        qbrt_tmp_cleanup();               \
    } while (0)

void qbrt_program(void) {
    volatile double r = 0;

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
