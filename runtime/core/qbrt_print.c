/* Console PRINT. Behaviour of qb64pe 4.5.0 $CONSOLE:ONLY on Linux:
 * no wrapping at 80 columns, and the ',' separator writes one space
 * (conformance/print_separators.bas). Like qbs_print(), nothing is written
 * while an error is pending, and the text ends at its first NUL byte
 * (qbs_print hands a C string to std::cout; conformance/string_compare.bas). */
#include "qbrt.h"
#include "../platform.h"
#include "../gfx/qbrt_gfx.h"

#include <string.h>

void qbrt_print(qbrt_str *s) {
    if (qbrt_new_error || !s->len || !qbrt_gfx_print_to_console())
        return;
    const char *nul = memchr(s->chr, 0, (size_t)s->len);
    size_t n = nul ? (size_t)(nul - s->chr) : (size_t)s->len;
    if (n)
        qbrt_plat_console_write(s->chr, n);
}

void qbrt_print_num(qbrt_str *s) {
    if (qbrt_new_error || !qbrt_gfx_print_to_console())
        return;
    qbrt_print(s);
    /* qb64pe prints qbs_str(x) + " " as one string: a NUL inside the number
     * text (infinities and NaN, whose formatter output carries NULs from its
     * work buffer) hides the space too (conformance/pow_inf_print.bas). */
    if (!memchr(s->chr, 0, (size_t)s->len))
        qbrt_plat_console_write(" ", 1);
}

void qbrt_print_tab(void) {
    if (qbrt_new_error || !qbrt_gfx_print_to_console())
        return;
    qbrt_plat_console_write(" ", 1);
}

void qbrt_print_newline(void) {
    if (qbrt_new_error || !qbrt_gfx_print_to_console())
        return;
    qbrt_plat_console_write("\n", 1);
}
