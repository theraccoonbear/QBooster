/*
 * STR$ and PRINT number formatting.
 *
 * This is a port of the qbs_str() overloads in QB64-PE's
 * internal/c/libqb/src/qbs_str.cpp (QB64-PE 4.5.0). The port keeps the
 * original's quirks on purpose, including the static work buffers shared by
 * the SINGLE and DOUBLE formatters: for infinities and NaN, "% .6E" writes a
 * short string and the algorithm then reads bytes left in the buffer by
 * earlier calls, so the output depends on call history. Matching qb64pe
 * byte for byte requires the same buffers.
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License:
 *
 * Permission is hereby granted, free of charge, to any person obtaining a
 * copy of this software and associated documentation files (the
 * "Software"), to deal in the Software without restriction, including
 * without limitation the rights to use, copy, modify, merge, publish,
 * distribute, sublicense, and/or sell copies of the Software, and to permit
 * persons to whom the Software is furnished to do so, subject to the
 * following conditions: The above copyright notice and this permission
 * notice shall be included in all copies or substantial portions of the
 * Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
 */
#include "qbrt.h"

#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static unsigned char fmt_buf[32];
static unsigned char fmt_buf2[32];
static char fmt_spec[8];

/* The C library's text for infinities and NaN differs between hosts (macOS
 * prints a NaN without the sign or space flag), so non-finite values are
 * written here as glibc on x86-64 writes them, the library qb64pe's blessed
 * output comes from: sign or space, then inf/nan in the conversion's case,
 * then the terminating NUL. Finite values go to the C library. */
static int fmt_num(char *buf, size_t size, const char *spec, int upper, double v) {
    if (isfinite(v))
        return snprintf(buf, size, spec, v);
    const char *t = isnan(v) ? (upper ? "NAN" : "nan") : (upper ? "INF" : "inf");
    buf[0] = signbit(v) ? '-' : ' ';
    memcpy(buf + 1, t, 4);
    return 4;
}

qbrt_str *qbrt_str_i64(int64_t v) {
    char b[24];
    int n = snprintf(b, sizeof b, "% " PRId64, v);
    return qbrt_str_lit(b, n);
}

qbrt_str *qbrt_str_u64(uint64_t v) {
    char b[24];
    int n = snprintf(b, sizeof b, " %" PRIu64, v);
    return qbrt_str_lit(b, n);
}

qbrt_str *qbrt_str_single(float value) {
    char out[64];
    int l, i, i2, i3, digits, exponent;
    l = fmt_num((char *)fmt_buf, sizeof fmt_buf, "% .6E", 1, value);
    if (l == 13) { /* two-digit exponent: widen to three */
        memmove(&fmt_buf[12], &fmt_buf[11], 2);
        fmt_buf[11] = '0';
    }
    digits = 7;
    for (i = 8; i >= 1; i--) {
        if (fmt_buf[i] == '0') {
            digits--;
        } else if (fmt_buf[i] != '.') {
            break;
        }
    }
    if (digits == 0)
        return qbrt_str_lit(" 0", 2);
    exponent = (fmt_buf[11] - 48) * 100 + (fmt_buf[12] - 48) * 10 + (fmt_buf[13] - 48);
    if (fmt_buf[10] == '-')
        exponent = -exponent;
    if (exponent <= 6 && (exponent - digits) >= -8)
        goto asdecimal;
    /* scientific: mantissa without trailing zeros, E, sign, 2-3 digits */
    i3 = 0;
    i2 = digits + 2;
    if (digits == 1)
        i2--; /* no decimal point */
    for (i = 0; i < i2; i++)
        out[i3++] = (char)fmt_buf[i];
    for (i = 9; i <= 10; i++)
        out[i3++] = (char)fmt_buf[i];
    exponent = abs(exponent);
    i2 = 12;
    if (exponent > 99)
        i2 = 11;
    for (i = i2; i <= 13; i++)
        out[i3++] = (char)fmt_buf[i];
    return qbrt_str_lit(out, i3);
asdecimal:
    i = -(exponent - digits + 1);
    if (i < 0)
        i = 0;
    fmt_spec[0] = '%';
    fmt_spec[1] = ' ';
    fmt_spec[2] = '.';
    fmt_spec[3] = (char)(i + 48);
    fmt_spec[4] = 'f';
    fmt_spec[5] = 0;
    l = fmt_num(out, sizeof out, fmt_spec, 0, value);
    if (out[1] == '0') { /* drop the leading zero of "0.xxx" */
        memmove(out + 1, out + 2, (size_t)(l - 2));
        l--;
    }
    return qbrt_str_lit(out, l);
}

qbrt_str *qbrt_str_double(double value) {
    char out[400];
    int l, i, i2, i3, digits, exponent;
    l = fmt_num((char *)fmt_buf, sizeof fmt_buf, "% .15E", 1, value);
    if (l == 22) {
        memmove(&fmt_buf[21], &fmt_buf[20], 2);
        fmt_buf[20] = '0';
    }
    /* a 16th significant digit of 9 means: round to 15 significant digits */
    if (fmt_buf[17] == '9') {
        fmt_num((char *)fmt_buf2, sizeof fmt_buf2, "% .14E", 1, value);
        memmove(fmt_buf, fmt_buf2, 17);
        fmt_buf[17] = '0';
    }
    fmt_buf[18] = 'D';
    digits = 16;
    for (i = 17; i >= 1; i--) {
        if (fmt_buf[i] == '0') {
            digits--;
        } else if (fmt_buf[i] != '.') {
            break;
        }
    }
    if (digits == 0)
        return qbrt_str_lit(" 0", 2);
    exponent = (fmt_buf[20] - 48) * 100 + (fmt_buf[21] - 48) * 10 + (fmt_buf[22] - 48);
    if (fmt_buf[19] == '-')
        exponent = -exponent;
    if (exponent <= 15 && (exponent - digits) >= -17)
        goto asdecimal;
    i3 = 0;
    i2 = digits + 2;
    if (digits == 1)
        i2--;
    for (i = 0; i < i2; i++)
        out[i3++] = (char)fmt_buf[i];
    for (i = 18; i <= 19; i++)
        out[i3++] = (char)fmt_buf[i];
    exponent = abs(exponent);
    i2 = 21;
    if (exponent > 99)
        i2 = 20;
    for (i = i2; i <= 22; i++)
        out[i3++] = (char)fmt_buf[i];
    return qbrt_str_lit(out, i3);
asdecimal:
    i = -(exponent - digits + 1);
    if (i < 0)
        i = 0;
    fmt_spec[0] = '%';
    fmt_spec[1] = ' ';
    fmt_spec[2] = '.';
    if (i > 9) {
        fmt_spec[3] = '1';
        fmt_spec[4] = (char)((i - 10) + 48);
    } else {
        fmt_spec[3] = '0';
        fmt_spec[4] = (char)(i + 48);
    }
    fmt_spec[5] = 'f';
    fmt_spec[6] = 0;
    l = fmt_num(out, sizeof out, fmt_spec, 0, value);
    if (out[1] == '0') {
        memmove(out + 1, out + 2, (size_t)(l - 2));
        l--;
    }
    return qbrt_str_lit(out, l);
}

/* qbs_str(long double) is "not fully implemented" upstream: it formats as
 * DOUBLE. */
qbrt_str *qbrt_str_float(long double value) {
    return qbrt_str_double((double)value);
}

/* _TOSTR$: the qbs__tostr overloads in libqb/src/qbs__tostr.cpp. Integers are
 * written without a leading space and ignore digits; floats use %.*G with
 * digits clamped to 1..7 (SINGLE), 1..16 (DOUBLE, E written D) or 1..19
 * (_FLOAT, E written F), 7/16/19 when digits is not given, and a negative
 * digits is error 5 with an empty result (conformance/tostr_ints,
 * tostr_floats, tostr_float_x87). Infinities and NaN are written as glibc
 * writes them (tostr_nan), whatever the host's C library. */
qbrt_str *qbrt_tostr_i64(int64_t v, int32_t digits, int32_t passed) {
    char b[32];
    (void)digits;
    (void)passed;
    int n = snprintf(b, sizeof b, "%" PRId64, v);
    return qbrt_str_lit(b, n);
}

qbrt_str *qbrt_tostr_u64(uint64_t v, int32_t digits, int32_t passed) {
    char b[32];
    (void)digits;
    (void)passed;
    int n = snprintf(b, sizeof b, "%" PRIu64, v);
    return qbrt_str_lit(b, n);
}

static int tostr_digits(int32_t *digits, int32_t passed, int32_t max) {
    if (!passed) {
        *digits = max;
        return 1;
    }
    if (*digits < 0) {
        qbrt_error(5);
        return 0;
    }
    if (*digits < 1)
        *digits = 1;
    if (*digits > max)
        *digits = max;
    return 1;
}

static int tostr_nonfinite(char *b, int neg, int nan) {
    int n = 0;
    if (neg)
        b[n++] = '-';
    memcpy(b + n, nan ? "NAN" : "INF", 4);
    return n + 3;
}

static qbrt_str *tostr_done(char *b, int n, char e) {
    if (n < 0 || n >= 32) {
        qbrt_error(51);
        n = 0;
    } else if (e) {
        char *ex = strrchr(b, 'E');
        if (ex)
            *ex = e;
    }
    return qbrt_str_lit(b, n);
}

qbrt_str *qbrt_tostr_single(float v, int32_t digits, int32_t passed) {
    char b[32];
    int n;
    if (!tostr_digits(&digits, passed, 7))
        return qbrt_str_lit("", 0);
    if (isfinite(v))
        n = snprintf(b, sizeof b, "%.*G", (int)digits, (double)v);
    else
        n = tostr_nonfinite(b, signbit(v) != 0, isnan(v));
    return tostr_done(b, n, 0);
}

qbrt_str *qbrt_tostr_double(double v, int32_t digits, int32_t passed) {
    char b[32];
    int n;
    if (!tostr_digits(&digits, passed, 16))
        return qbrt_str_lit("", 0);
    if (isfinite(v))
        n = snprintf(b, sizeof b, "%.*G", (int)digits, v);
    else
        n = tostr_nonfinite(b, signbit(v) != 0, isnan(v));
    return tostr_done(b, n, 'D');
}

qbrt_str *qbrt_tostr_float(long double v, int32_t digits, int32_t passed) {
    char b[32];
    int n;
    if (!tostr_digits(&digits, passed, 19))
        return qbrt_str_lit("", 0);
    if (isfinite(v))
        n = snprintf(b, sizeof b, "%.*LG", (int)digits, v);
    else
        n = tostr_nonfinite(b, signbit(v) != 0, isnan(v));
    return tostr_done(b, n, 'F');
}
