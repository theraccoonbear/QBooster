/*
 * READ from DATA: ports of sub_read_string(), func_read_float(),
 * func_read_int64(), func_read_uint64(), n_inputnumberfromdata(), n_float(),
 * n_int64() and n_uint64() in QB64-PE's internal/c/libqb.cpp (4.5.0).
 *
 * The data is one byte stream in source order: every DATA item with its
 * quotes, trailing whitespace dropped, ended by a comma (the generated
 * code embeds it; compiler/src/lexer.c builds it as qb64pe does). The read
 * position is a byte offset; a failed read puts it back.
 *
 * Differences from libqb: the digits of a number sit in a local structure
 * instead of globals, and a fractional magnitude below 0.1 read into a 64-bit
 * integer (libqb reads n_digit[-1] there) rounds to 0.
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License (see
 * qbrt_numfmt.c for the full notice).
 */
#include "qbrt.h"
#include "qbrt_number.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define OK 0
#define OVERFLOW_ 1
#define OUT_OF_DATA 2
#define SYNTAX 3

static int is_suffix(int c) {
    return c == 33 || c == 35 || c == 36 || c == 37 || c == 38 || c == 96 || c == 126;
}

/* The digits after "&H", "&O" or "&B", up to the next comma. */
static int read_radix(const uint8_t *data, int64_t *off, int64_t size, Number *n, int radix) {
    int step = 0;
    for (;;) {
        (*off)++;
        if (*off >= size)
            return OK;
        int c = data[*off];
        if (c == 44) {
            (*off)++;
            return OK;
        }
        int digit;
        if (radix == 1)
            digit = (c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102);
        else if (radix == 2)
            digit = c >= 48 && c <= 55;
        else
            digit = c == 48 || c == 49;
        if (digit) {
            if (step == 5)
                return SYNTAX;
            if (n->ndigits == 256)
                return OVERFLOW_;
            n->digit[n->ndigits++] = (uint8_t)c;
            n->radix = radix;
            continue;
        }
        if (is_suffix(c) && step <= 5) {
            step = 5;
            continue;
        }
        return SYNTAX;
    }
}

static int input_number(const uint8_t *data, int64_t *off, int64_t size, Number *n) {
    int step = 0, c, exponent_digits = 0, negate_exponent = 0;
    int64_t exponent_value = 0;

    memset(n, 0, sizeof *n);
    if (*off >= size)
        return OUT_OF_DATA;
    c = data[*off];

    if (c == 38) { /* & */
        (*off)++;
        if (*off >= size)
            return SYNTAX;
        c = data[*off];
        if (c == 44) {
            (*off)++;
            return SYNTAX;
        }
        if (c == 'H' || c == 'h')
            return read_radix(data, off, size, n, 1);
        if (c == 'O' || c == 'o')
            return read_radix(data, off, size, n, 2);
        if (c == 'B' || c == 'b')
            return read_radix(data, off, size, n, 3);
        return SYNTAX;
    }

    for (;;) {
        if (c == 44) {
            (*off)++;
            break;
        }
        if (c == 45) { /* - */
            if (step == 0) {
                n->neg = 1;
                step = 1;
            } else if (step == 3) {
                negate_exponent = 1;
                step = 4;
            } else {
                return SYNTAX;
            }
        } else if (c == 43) { /* + */
            if (step == 0 || step == 3)
                step = step == 0 ? 1 : 4;
            else
                return SYNTAX;
        } else if (c >= 48 && c <= 57) {
            if (step == 5)
                return SYNTAX;
            if (step <= 1) {
                step = 1;
                if (n->ndigits || c > 48) {
                    if (n->ndigits)
                        n->exp++;
                    if (n->ndigits == 256)
                        return OVERFLOW_;
                    n->digit[n->ndigits++] = (uint8_t)c;
                }
            }
            if (step == 2) {
                if (n->ndigits == 0 && c == 48)
                    n->exp--;
                if (n->ndigits || c > 48) {
                    if (n->ndigits == 256)
                        return OVERFLOW_;
                    n->digit[n->ndigits++] = (uint8_t)c;
                }
            }
            if (step >= 3) {
                step = 4;
                if (exponent_digits || c > 48) {
                    if (exponent_digits == 18)
                        return OVERFLOW_;
                    exponent_value = exponent_value * 10 + (c - 48);
                    exponent_digits++;
                }
            }
        } else if (c == 46) { /* . */
            if (step > 1)
                return SYNTAX;
            if (n->ndigits == 0)
                n->exp = -1;
            step = 2;
        } else if (c == 'D' || c == 'E' || c == 'F' || c == 'd' || c == 'e' || c == 'f') {
            if (step > 2)
                return SYNTAX;
            step = 3;
        } else if (is_suffix(c) && step <= 5) {
            step = 5;
        } else {
            return SYNTAX;
        }
        (*off)++;
        if (*off >= size)
            break;
        c = data[*off];
    }

    n->exp += negate_exponent ? -exponent_value : exponent_value;
    if (n->ndigits == 0) {
        n->exp = 0;
        n->neg = 0;
    }
    return OK;
}

static int radix_value(const Number *n, int64_t *out) {
    int64_t value = 0;
    if (n->radix == 1) {
        if (n->ndigits > 16)
            return 0;
        for (int i = 0; i < n->ndigits; i++) {
            int d = n->digit[i];
            if (d >= 48 && d <= 57)
                d -= 48;
            else if (d >= 65 && d <= 70)
                d -= 55;
            else if (d >= 97 && d <= 102)
                d -= 87;
            value = (int64_t)((uint64_t)value << 4) | d;
        }
    } else if (n->radix == 2) {
        if (n->ndigits >= 22 && (n->ndigits > 22 || n->digit[0] > 49))
            return 0;
        for (int i = 0; i < n->ndigits; i++)
            value = (int64_t)((uint64_t)value << 3) | (n->digit[i] - 48);
    } else {
        if (n->ndigits > 64)
            return 0;
        for (int i = 0; i < n->ndigits; i++)
            value = (int64_t)((uint64_t)value << 1) | (n->digit[i] - 48);
    }
    *out = value;
    return 1;
}

static int round_increment(const Number *n) {
    if (n->ndigits == 0 || n->exp + 1 < 0)
        return 0;
    if (n->ndigits > n->exp + 1)
        return n->digit[n->exp + 1] - 48 >= 5;
    return 0;
}

int qbrt_num_to_float(const Number *n, long double *out) {
    static const char max[] = "17976931348623157";
    *out = 0;
    if (n->ndigits == 0)
        return 1;
    if (n->radix) {
        int64_t v;
        if (!radix_value(n, &v))
            return 0;
        *out = v;
        return 1;
    }
    if (n->exp > 308)
        return 0;
    if (n->exp == 308) {
        int k = n->ndigits > 17 ? 17 : n->ndigits;
        for (int i = 0; i < k; i++) {
            if (n->digit[i] > max[i])
                return 0;
            if (n->digit[i] < max[i])
                break;
        }
    }
    if (n->exp < -324)
        return 1;
    char built[300];
    int len = 0;
    if (n->neg)
        built[len++] = '-';
    built[len++] = (char)n->digit[0];
    built[len++] = '.';
    if (n->ndigits == 1) {
        built[len++] = '0';
    } else {
        int k = n->ndigits > 17 ? 17 : n->ndigits;
        for (int i = 1; i < k; i++)
            built[len++] = (char)n->digit[i];
    }
    built[len++] = 'E';
    len += snprintf(built + len, sizeof built - (size_t)len, "%lld", (long long)n->exp);
    *out = (double)strtod(built, NULL);
    return 1;
}

int qbrt_num_to_int64(const Number *n, int64_t *out) {
    static const char max[] = "9223372036854775807";
    static const char neg_max[] = "9223372036854775808";
    *out = 0;
    if (n->ndigits == 0)
        return 1;
    if (n->radix)
        return radix_value(n, out);
    if (n->exp > 18)
        return 0;
    if (n->exp == 18) {
        int k = n->ndigits > 19 ? 19 : n->ndigits;
        const char *lim = n->neg ? neg_max : max;
        for (int i = 0; i < k; i++) {
            if (n->digit[i] > lim[i])
                return 0;
            if (n->digit[i] < lim[i])
                break;
        }
    }
    uint64_t u = 0;
    int k = n->ndigits < n->exp + 1 ? n->ndigits : (int)(n->exp + 1);
    for (int i = 0; i < n->exp + 1; i++) {
        u *= 10;
        if (i < k)
            u += (uint64_t)(n->digit[i] - 48);
    }
    int64_t value = n->neg ? (int64_t)(0 - u) : (int64_t)u;
    if (round_increment(n)) {
        if (n->neg) {
            if (value == INT64_MIN)
                return 0;
            value--;
        } else {
            if (value == INT64_MAX)
                return 0;
            value++;
        }
    }
    *out = value;
    return 1;
}

/* n_uint64(): a negative value fails unless it is a fraction that rounds to
 * 0; one that rounds up fails too. */
int qbrt_num_to_uint64(const Number *n, uint64_t *out) {
    static const char max[] = "18446744073709551615";
    *out = 0;
    if (n->ndigits == 0)
        return 1;
    if (n->radix) {
        int64_t v;
        if (!radix_value(n, &v))
            return 0;
        *out = (uint64_t)v;
        return 1;
    }
    if (n->neg && n->exp >= 0)
        return 0;
    if (n->exp > 19)
        return 0;
    if (n->exp == 19) {
        int k = n->ndigits > 20 ? 20 : n->ndigits;
        for (int i = 0; i < k; i++) {
            if (n->digit[i] > max[i])
                return 0;
            if (n->digit[i] < max[i])
                break;
        }
    }
    uint64_t u = 0;
    int k = n->ndigits < n->exp + 1 ? n->ndigits : (int)(n->exp + 1);
    for (int i = 0; i < n->exp + 1; i++) {
        u *= 10;
        if (i < k)
            u += (uint64_t)(n->digit[i] - 48);
    }
    if (round_increment(n)) {
        if (n->neg || u == UINT64_MAX)
            return 0;
        u++;
    }
    *out = u;
    return 1;
}

long double qbrt_read_float(const uint8_t *data, int64_t *off, int64_t size, int32_t bits, int32_t flags) {
    int is_float = flags & 1, is_unsigned = flags & 2;
    Number n;
    long double v;
    int64_t old = *off;

    if (qbrt_new_error)
        return 0;
    switch (input_number(data, off, size, &n)) {
    case OVERFLOW_: goto overflow;
    case OUT_OF_DATA:
        qbrt_error(4);
        return 0;
    case SYNTAX:
        *off = old;
        qbrt_error(2);
        return 0;
    default: break;
    }
    if (!qbrt_num_to_float(&n, &v))
        goto overflow;
    if (is_float) {
        if (bits >= 64)
            return v;
        if (v > 3.402823466E+38)
            goto overflow;
        return v;
    } else {
        int64_t value, maxval, minval;
        if (v < -9.2233720368547758E+18 || v > 9.2233720368547758E+18)
            goto overflow;
        value = qbrt_qbr(v);
        if (is_unsigned || n.radix) {
            maxval = ((int64_t)1 << bits) - 1;
            minval = 0;
        } else {
            maxval = ((int64_t)1 << (bits - 1)) - 1;
            minval = -((int64_t)1 << (bits - 1));
        }
        if (value > maxval || value < minval)
            goto overflow;
        if (!is_unsigned && n.radix && (((int64_t)1 << (bits - 1)) & value))
            value = (maxval ^ (int64_t)-1) + value; /* top bit set: sign-extend */
        return value;
    }
overflow:
    *off = old;
    qbrt_error(6);
    return 0;
}

int64_t qbrt_read_int64(const uint8_t *data, int64_t *off, int64_t size) {
    Number n;
    int64_t v;
    int64_t old = *off;

    if (qbrt_new_error)
        return 0;
    switch (input_number(data, off, size, &n)) {
    case OVERFLOW_: goto overflow;
    case OUT_OF_DATA:
        qbrt_error(4);
        return 0;
    case SYNTAX:
        *off = old;
        qbrt_error(2);
        return 0;
    default: break;
    }
    if (qbrt_num_to_int64(&n, &v))
        return v;
overflow:
    *off = old;
    qbrt_error(6);
    return 0;
}

uint64_t qbrt_read_uint64(const uint8_t *data, int64_t *off, int64_t size) {
    Number n;
    uint64_t v;
    int64_t old = *off;

    if (qbrt_new_error)
        return 0;
    switch (input_number(data, off, size, &n)) {
    case OVERFLOW_: goto overflow;
    case OUT_OF_DATA:
        qbrt_error(4);
        return 0;
    case SYNTAX:
        *off = old;
        qbrt_error(2);
        return 0;
    default: break;
    }
    if (qbrt_num_to_uint64(&n, &v))
        return v;
overflow:
    *off = old;
    qbrt_error(6);
    return 0;
}

/* The next item as a string: an item that starts with a quote ends at the
 * closing quote, any other at the comma. Out of data is error 4 and leaves
 * the destination alone (qbs_set does nothing while an error is pending). */
static qbrt_str *read_item(const uint8_t *data, int64_t *off, int64_t size) {
    qbrt_str *str = qbrt_str_lit("", 0);
    char *buf;
    int32_t len = 0;
    int quoted = 0;

    if (*off >= size) {
        qbrt_error(4);
        return str;
    }
    buf = malloc((size_t)(size - *off) + 1);
    if (!buf)
        qbrt_unimplemented("out of memory in READ");
    for (;;) {
        int c = data[*off];
        if (c == 44 && quoted != 1) {
            (*off)++;
            break;
        }
        if (quoted == 2) {
            qbrt_error(4);
            len = 0;
            break;
        }
        if (c == 34 && (quoted || !len)) {
            quoted = quoted ? 2 : 1;
        } else {
            buf[len++] = (char)c;
        }
        (*off)++;
        if (*off >= size)
            break;
    }
    str = qbrt_str_lit(buf, len);
    free(buf);
    return str;
}

void qbrt_read_string(const uint8_t *data, int64_t *off, int64_t size, qbrt_str *dst) {
    if (qbrt_new_error)
        return;
    qbrt_str_set(dst, read_item(data, off, size));
}

void qbrt_read_fixstr(const uint8_t *data, int64_t *off, int64_t size, char *buf, int32_t n) {
    if (qbrt_new_error)
        return;
    qbrt_str *item = read_item(data, off, size);
    if (!qbrt_new_error)
        qbrt_fixstr_set(buf, n, item);
}
