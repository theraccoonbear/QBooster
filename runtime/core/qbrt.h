/*
 * qbrt.h - runtime API used by C code that qbooster generates.
 *
 * Numeric semantics follow what qb64pe 4.5.0 generates on Linux x86-64
 * (see docs/adr/0001-*.md and conformance/). Where a helper mirrors a
 * QB64-PE libqb function, its comment names the original.
 */
#ifndef QBRT_H
#define QBRT_H

#include <math.h>
#include <stdint.h>

/* ---- strings ------------------------------------------------------------ */

typedef struct qbrt_str {
    char *chr;
    int32_t len;
    int32_t cap;
    uint8_t tmp; /* 1 = statement temporary, freed by qbrt_tmp_cleanup() */
} qbrt_str;

qbrt_str *qbrt_str_new_var(void);                    /* empty, owned by a variable */
qbrt_str *qbrt_str_lit(const char *s, int32_t len); /* temporary copy of a literal */
qbrt_str *qbrt_str_add(qbrt_str *a, qbrt_str *b);    /* temporary a + b */
void qbrt_str_set(qbrt_str *dst, qbrt_str *src);     /* dst = src (copy) */
int32_t qbrt_str_eq(qbrt_str *a, qbrt_str *b);       /* -1 true, 0 false */
int32_t qbrt_str_ne(qbrt_str *a, qbrt_str *b);
int32_t qbrt_str_lt(qbrt_str *a, qbrt_str *b);
int32_t qbrt_str_gt(qbrt_str *a, qbrt_str *b);
int32_t qbrt_str_le(qbrt_str *a, qbrt_str *b);
int32_t qbrt_str_ge(qbrt_str *a, qbrt_str *b);
void qbrt_tmp_cleanup(void); /* free every temporary string */
/* Frees temporaries after a condition is evaluated; returns v != 0. */
int qbrt_tmp_cleanup_cond(long double v);

/* STR$ (mirrors qbs_str() overloads in libqb/src/qbs_str.cpp) */
qbrt_str *qbrt_str_i64(int64_t v);
qbrt_str *qbrt_str_u64(uint64_t v);
qbrt_str *qbrt_str_single(float v);
qbrt_str *qbrt_str_double(double v);
qbrt_str *qbrt_str_float(long double v);

/* ---- console PRINT ------------------------------------------------------ */

void qbrt_print(qbrt_str *s);     /* the text as is */
void qbrt_print_num(qbrt_str *s); /* a formatted number: the text plus one space */
void qbrt_print_tab(void);        /* the ',' separator */
void qbrt_print_newline(void);

/* ---- program control and errors ----------------------------------------- */

void qbrt_program(void);   /* defined by the generated code */
void qbrt_end(void);       /* END */
void qbrt_system(int code); /* SYSTEM */
void qbrt_error(int code);  /* runtime error (stub: reports and exits 1) */
void qbrt_unimplemented(const char *what); /* a form not implemented yet: reports and exits 1 */

/* ---- numeric helpers ----------------------------------------------------- */

/* Round to nearest, ties to even, as the x87 FISTP in libqb/include/rounding.h
 * does under the default control word. */
static inline int64_t qbrt_qbr(long double f) {
    int big = 0;
    if (f > 9223372036854775807.0L) {
        big = 1;
        f = f - 9223372036854775808.0L;
    }
    int64_t i;
    if (isnan(f) || f >= 9223372036854775808.0L || f < -9223372036854775808.0L)
        i = INT64_MIN; /* x87 "integer indefinite" */
    else
        i = (int64_t)llrintl(f);
    if (big)
        return (int64_t)((uint64_t)i | 0x8000000000000000u);
    return i;
}

static inline int32_t qbrt_qbr_float_to_long(float f) {
    if (isnan(f) || f >= 2147483648.0f || f < -2147483648.0f)
        return INT32_MIN;
    long long r = llrintf(f);
    if (r > INT32_MAX || r < INT32_MIN)
        return INT32_MIN;
    return (int32_t)r;
}

static inline int32_t qbrt_qbr_double_to_long(double f) {
    if (isnan(f) || f >= 2147483648.0 || f < -2147483648.0)
        return INT32_MIN;
    long long r = llrint(f);
    if (r > INT32_MAX || r < INT32_MIN)
        return INT32_MIN;
    return (int32_t)r;
}

/* x ^ y (pow2 in libqb/include/qbmath.h) */
static inline long double qbrt_pow2(long double x, long double y) {
    if (x < 0 && y != floorl(y)) {
        qbrt_error(5);
        return 0;
    }
    return powl(x, y);
}

/* CINT / CLNG (func_cint_double, func_clng_double, func_cint_int64, ...) */
static inline int32_t qbrt_cint_double(double v) {
    if (v < 32767.5 && v >= -32768.5)
        return qbrt_qbr_double_to_long(v);
    qbrt_error(6);
    return 0;
}
static inline int16_t qbrt_cint_i64(int64_t v) {
    if (v >= -32768 && v <= 32767)
        return (int16_t)v;
    qbrt_error(6);
    return 0;
}
static inline int32_t qbrt_clng_double(double v) {
    if (v < 2147483647.5 && v >= -2147483648.5)
        return qbrt_qbr_double_to_long(v);
    qbrt_error(6);
    return 0;
}
static inline int32_t qbrt_clng_i64(int64_t v) {
    if (v >= INT32_MIN && v <= INT32_MAX)
        return (int32_t)v;
    qbrt_error(6);
    return 0;
}

/* FIX (func_fix_double: truncation toward zero, in the operand's C type) */
static inline float qbrt_fixf(float v) { return v < 0 ? ceilf(v) : floorf(v); }
static inline double qbrt_fix(double v) { return v < 0 ? ceil(v) : floor(v); }
static inline long double qbrt_fixl(long double v) { return v < 0 ? ceill(v) : floorl(v); }

#include "../gfx/qbrt_gfx.h"

#endif
