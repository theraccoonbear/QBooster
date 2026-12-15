/* Driver for conformance/pending/rt_example.bas: the same calls qbooster would generate. */
#include "qbrt.h"

void qbrt_program(void) {
    qbrt_print(qbrt_str_lit("rt example", 10));
    qbrt_print_newline();
    qbrt_tmp_cleanup();

    qbrt_print(qbrt_str_lit("a", 1));
    qbrt_print_num(qbrt_str_i64(1));
    qbrt_print(qbrt_str_lit("b", 1));
    qbrt_print_newline();
    qbrt_tmp_cleanup();

    qbrt_print_num(qbrt_str_i64(1));
    qbrt_print_tab();
    qbrt_print_num(qbrt_str_i64(2));
    qbrt_print_newline();
    qbrt_tmp_cleanup();

    qbrt_system(0);
}
