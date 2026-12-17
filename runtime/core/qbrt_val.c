/*
 * VAL, HEX$, OCT$ and _BIN$.
 *
 * qbrt_val, qbrt_val_i64 and qbrt_val_u64 port qbs_val<long double>(),
 * qbs_val<int64_t>() and qbs_val<uint64_t>() in QB64-PE's
 * internal/c/libqb/src/qbs_val.cpp; qbrt_hex, qbrt_hex_float, qbrt_oct,
 * qbrt_oct_float, qbrt_bin and qbrt_bin_float port func_hex(),
 * func_hex_float(), func_oct(), func_oct_float(), func__bin() and
 * func__bin_float() in libqb/src/hexoctbin.cpp (QB64-PE 4.5.0).
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License (see
 * qbrt_numfmt.c for the full notice).
 */
#include "qbrt.h"

#include <stdio.h>
#include <string.h>

/* What qbs_val<T> returns, before the conversion to T: 0, a whole decimal number
 * (*iv and *neg, the sign apart), a float (*fv) or the bits of an &H, &O or &B
 * number (*iv). */
enum { VAL_ZERO, VAL_WHOLE, VAL_FLOAT, VAL_BITS };

static int val_parse(qbrt_str *s, uint64_t *iv, int *neg, long double *fv) {
    char digits[256];
    char built[300];
    uint64_t ival = 0;
    long double fval;
    int negate = 0, nsig = 0, msd_pos = 0, expv = 0, neg_exp = 0, nexp = 0, step = 0, i;
    char c;

    if (!s->len)
        return VAL_ZERO;
    for (i = 0; i < s->len; i++) {
        c = s->chr[i];
        switch (c) {
        case ' ':
        case '\t':
            continue;
        case '&':
            if (step == 0)
                goto non_decimal;
            goto finish;
        case '-':
            if (step == 0) {
                negate = 1;
                step = 1;
            } else if (step == 3) {
                neg_exp = 1;
                step = 4;
            } else {
                goto finish;
            }
            break;
        case '+':
            if (step == 0 || step == 3)
                step++;
            else
                goto finish;
            break;
        case '.':
            if (step > 1)
                goto finish;
            step = 2;
            break;
        case 'D':
        case 'E':
        case 'F':
        case 'd':
        case 'e':
        case 'f':
            if (step > 2)
                goto finish;
            step = 3;
            break;
        default:
            if (c >= '0' && c <= '9') {
                unsigned digit = (unsigned)(c - '0');
                if (step <= 1) {
                    step = 1;
                    if (nsig || c > '0') {
                        msd_pos++;
                        if (nsig < (int)sizeof digits)
                            digits[nsig] = c;
                        nsig++;
                        if (ival > UINT64_MAX / 10 || (ival == UINT64_MAX / 10 && digit > UINT64_MAX % 10))
                            ival = UINT64_MAX;
                        else
                            ival = ival * 10 + digit;
                    }
                } else if (step == 2) {
                    if (nsig == 0 && c == '0')
                        msd_pos--;
                    if (nsig || c > '0') {
                        if (nsig < (int)sizeof digits)
                            digits[nsig] = c;
                        nsig++;
                    }
                } else {
                    step = 4;
                    if (nexp || c > '0') {
                        if (nexp >= 18)
                            goto finish;
                        expv = expv * 10 + (int)digit;
                        nexp++;
                    }
                }
            } else {
                goto finish;
            }
        }
    }
finish:
    if (nsig == 0)
        return VAL_ZERO;
    if (expv == 0 && nsig == msd_pos) {
        *iv = ival;
        *neg = negate;
        return VAL_WHOLE;
    }
    if (neg_exp)
        expv = -expv;
    expv += msd_pos - 1;
    {
        int n = 0;
        if (nsig > (int)sizeof digits)
            nsig = (int)sizeof digits;
        if (negate)
            built[n++] = '-';
        for (int k = 0; k < nsig; k++) {
            if (k == 1)
                built[n++] = '.';
            built[n++] = digits[k];
        }
        built[n++] = 'E';
        snprintf(built + n, sizeof built - (size_t)n, "%i", expv);
    }
    fval = 0;
    sscanf(built, "%Lf", &fval);
    *fv = fval;
    return VAL_FLOAT;

non_decimal:
    if (i >= s->len - 2)
        return VAL_ZERO;
    {
        int64_t ndig = 0;
        c = s->chr[i + 1];
        if (c == 'H' || c == 'h') {
            for (i = i + 2; i < s->len; i++) {
                c = s->chr[i];
                if (c >= '0' && c <= '9')
                    c -= '0';
                else if (c >= 'A' && c <= 'F')
                    c -= 'A' - 10;
                else if (c >= 'a' && c <= 'f')
                    c -= 'a' - 10;
                else
                    break;
                ival = (ival << 4) | (uint64_t)c;
                if (ndig || c)
                    ndig++;
                if (ndig > 16) {
                    qbrt_error(6);
                    return VAL_ZERO;
                }
            }
            *iv = ival;
            return VAL_BITS;
        } else if (c == 'B' || c == 'b') {
            for (i = i + 2; i < s->len; i++) {
                c = s->chr[i];
                if (c != '0' && c != '1')
                    break;
                c -= '0';
                ival = (ival << 1) | (uint64_t)c;
                if (ndig || c)
                    ndig++;
                if (ndig > 64) {
                    qbrt_error(6);
                    return VAL_ZERO;
                }
            }
            *iv = ival;
            return VAL_BITS;
        } else if (c == 'O' || c == 'o') {
            for (i = i + 2; i < s->len; i++) {
                c = s->chr[i];
                if (c < '0' || c > '7')
                    break;
                c -= '0';
                ival = (ival << 3) | (uint64_t)c;
                if (ndig || c)
                    ndig++;
                if (ndig >= 22 && (ndig > 22 || s->chr[i - 21] > '1')) {
                    qbrt_error(6);
                    return VAL_ZERO;
                }
            }
            *iv = ival;
            return VAL_BITS;
        }
    }
    return VAL_ZERO;
}

/* A whole decimal number saturates to the _INTEGER64 range */
static int64_t val_whole_i64(uint64_t iv, int neg) {
    if (!neg && iv > INT64_MAX)
        return INT64_MAX;
    if (neg && iv > (uint64_t)INT64_MAX + 1)
        return INT64_MIN;
    return neg ? (int64_t)(0 - iv) : (int64_t)iv;
}

long double qbrt_val(qbrt_str *s) {
    uint64_t iv = 0;
    int neg = 0;
    long double fv = 0;
    switch (val_parse(s, &iv, &neg, &fv)) {
    case VAL_WHOLE: return (long double)val_whole_i64(iv, neg);
    case VAL_FLOAT: return fv;
    case VAL_BITS: return (long double)iv;
    default: return 0;
    }
}

/* The float case converts as the C++ return statement does: toward zero, and
 * a value out of the type's range is the host's conversion result. */
int64_t qbrt_val_i64(qbrt_str *s) {
    uint64_t iv = 0;
    int neg = 0;
    long double fv = 0;
    switch (val_parse(s, &iv, &neg, &fv)) {
    case VAL_WHOLE: return val_whole_i64(iv, neg);
    case VAL_FLOAT: return (int64_t)fv;
    case VAL_BITS: return (int64_t)iv;
    default: return 0;
    }
}

/* A whole decimal number keeps its digits and drops its sign (qbs_val<uint64_t>
 * returns them as they are) */
uint64_t qbrt_val_u64(qbrt_str *s) {
    uint64_t iv = 0;
    int neg = 0;
    long double fv = 0;
    switch (val_parse(s, &iv, &neg, &fv)) {
    case VAL_WHOLE: return iv;
    case VAL_FLOAT: return (uint64_t)fv;
    case VAL_BITS: return iv;
    default: return 0;
    }
}

qbrt_str *qbrt_hex(int64_t value, int32_t neg_size) {
    char buf[16];
    int32_t i, i2 = 0, i3 = 0, x;
    uint64_t v2 = (uint64_t)value;
    for (i = 1; i <= 16; i++) {
        if (v2 & 15)
            i2 = i;
        if ((v2 & 15) != 15) {
            i3 = i;
            if ((v2 & 8) == 0 && i != 16)
                i3++;
        }
        x = (int32_t)(v2 & 15);
        buf[16 - i] = (char)(x > 9 ? x + 55 : x + 48);
        v2 >>= 4;
    }
    if (!i2)
        return qbrt_str_lit("0", 1);
    if (value < 0) {
        if (i3 <= neg_size) {
            i2 = neg_size;
        } else {
            i2 = 16;
            if (i3 <= 8)
                i2 = 8;
            if (i3 <= 4)
                i2 = 4;
        }
    }
    return qbrt_str_lit(buf + (16 - i2), i2);
}

qbrt_str *qbrt_oct(int64_t value, int32_t neg_bits) {
    char buf[22];
    int32_t i, i2 = 0, i3, x, x2;
    int neg = (int)(((uint64_t)value >> 63) & 1);
    uint64_t v = (uint64_t)value, v2 = v;
    if (neg) {
        for (i = 1; i <= 64; i++) {
            if (!(v2 & 1))
                i2 = i;
            v2 >>= 1;
        }
        if (i2 >= neg_bits) {
            i3 = 64;
            if (i2 < 32)
                i3 = 32;
            if (i2 < 16)
                i3 = 16;
            i2 = i3;
        } else {
            i2 = neg_bits;
        }
    } else {
        for (i = 1; i <= 64; i++) {
            if (v2 & 1)
                i2 = i;
            v2 >>= 1;
        }
    }
    if (!i2)
        return qbrt_str_lit("0", 1);
    i3 = i2 / 3;
    if (i3 * 3 != i2)
        i3++;
    int32_t len = i3;
    i3--;
    x = 0;
    x2 = 0;
    for (i = 1; i <= i2; i++) {
        if (v & 1)
            x2 |= 1 << x;
        v >>= 1;
        x++;
        if (x == 3) {
            buf[i3--] = (char)(x2 + 48);
            x2 = 0;
            x = 0;
        }
    }
    if (x)
        buf[i3] = (char)(x2 + 48);
    return qbrt_str_lit(buf, len);
}

qbrt_str *qbrt_oct_float(long double value) {
    if (value >= 9.223372036854776E18L || value <= -9.223372036854776E18L) {
        qbrt_error(6);
        return qbrt_str_lit("", 0);
    }
    return qbrt_oct(qbrt_qbr(value), 32);
}

qbrt_str *qbrt_hex_float(long double value) {
    int64_t iv;
    if (value >= 9.223372036854776E18L || value <= -9.223372036854776E18L) {
        qbrt_error(6);
        return qbrt_str_lit("", 0);
    }
    iv = qbrt_qbr(value);
    return qbrt_hex(iv, 8);
}

/* func__bin: one character per bit; a negative value takes neg_bits digits,
 * or the next 16, 32 or 64 when it needs more */
qbrt_str *qbrt_bin(int64_t value, int32_t neg_bits) {
    char buf[64];
    int32_t i, i2 = 0, i3;
    uint64_t v = (uint64_t)value, v2 = v;
    if ((v >> 63) & 1) {
        for (i = 1; i <= 64; i++) {
            if (!(v2 & 1))
                i2 = i;
            v2 >>= 1;
        }
        if (i2 >= neg_bits) {
            i3 = 64;
            if (i2 < 32)
                i3 = 32;
            if (i2 < 16)
                i3 = 16;
            i2 = i3;
        } else {
            i2 = neg_bits;
        }
    } else {
        for (i = 1; i <= 64; i++) {
            if (v2 & 1)
                i2 = i;
            v2 >>= 1;
        }
    }
    if (!i2)
        return qbrt_str_lit("0", 1);
    for (i = i2 - 1; i >= 0; i--) {
        buf[i] = (char)('0' + (v & 1));
        v >>= 1;
    }
    return qbrt_str_lit(buf, i2);
}

/* func__bin_float: the bounds are the double 9.223372036854776E18 (2^63); in
 * range, the value rounded as qbr does (qbr_longdouble_to_uint64 is the same
 * FISTP on x86-64) and written with 32 bits for a negative value */
qbrt_str *qbrt_bin_float(long double value) {
    if (value >= (long double)9.223372036854776E18 || value <= -(long double)9.223372036854776E18) {
        qbrt_error(6);
        return qbrt_str_lit("", 0);
    }
    return qbrt_bin(qbrt_qbr(value), 32);
}
