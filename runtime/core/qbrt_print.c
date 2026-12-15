/* Console PRINT. Behaviour of qb64pe 4.5.0 $CONSOLE:ONLY on Linux:
 * no wrapping at 80 columns, and the ',' separator writes one space
 * (conformance/print_separators.bas). */
#include "qbrt.h"
#include "../platform.h"

void qbrt_print(qbrt_str *s) {
    if (s->len)
        qbrt_plat_console_write(s->chr, (size_t)s->len);
}

void qbrt_print_num(qbrt_str *s) {
    qbrt_print(s);
    qbrt_plat_console_write(" ", 1);
}

void qbrt_print_tab(void) {
    qbrt_plat_console_write(" ", 1);
}

void qbrt_print_newline(void) {
    qbrt_plat_console_write("\n", 1);
}
