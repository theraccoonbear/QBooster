/* Helpers shared by the graphics drivers (runtime/tests/gfx_*.c): string
 * built-ins the runtime does not have yet (HEX$, CHR$, RIGHT$) and short
 * names for the PRINT calls. Temporary, like the drivers (ADR-0004). */
#ifndef GFX_DRIVER_H
#define GFX_DRIVER_H

#include "qbrt.h"

#include <string.h>

static inline qbrt_str *L(const char *s) { return qbrt_str_lit(s, (int32_t)strlen(s)); }

/* HEX$ of a value that fits the type's unsigned range */
static inline qbrt_str *hex(uint64_t v) {
    char buf[17];
    int n = 16;
    buf[16] = 0;
    do {
        buf[--n] = "0123456789ABCDEF"[v & 15];
        v >>= 4;
    } while (v);
    return qbrt_str_lit(buf + n, 16 - n);
}

static inline qbrt_str *chr(int c) {
    char b = (char)c;
    return qbrt_str_lit(&b, 1);
}

static inline qbrt_str *right(qbrt_str *s, int32_t n) {
    if (n >= s->len)
        return s;
    return qbrt_str_lit(s->chr + s->len - n, n);
}

static inline void P(qbrt_str *s) { qbrt_print(s); }
static inline void PL(const char *s) { qbrt_print(L(s)); }
static inline void PI(int64_t v) { qbrt_print_num(qbrt_str_i64(v)); }
static inline void PD(double v) { qbrt_print_num(qbrt_str_double(v)); }
static inline void NL(void) {
    qbrt_print_newline();
    qbrt_tmp_cleanup();
}
static inline void LINE_OUT(const char *s) {
    PL(s);
    NL();
}
/* s = s + t */
static inline void append(qbrt_str *s, qbrt_str *t) { qbrt_str_set(s, qbrt_str_add(s, t)); }

#endif
