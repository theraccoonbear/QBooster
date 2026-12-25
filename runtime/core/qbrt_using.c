/*
 * PRINT USING.
 *
 * A port of print_using() and its callers print_using_integer64,
 * print_using_uinteger64, print_using_single, print_using_double and
 * print_using_float in QB64-PE's internal/c/libqb.cpp (QB64-PE 4.5.0), and of
 * the statement code qb64pe.bas (xprint, xfileprint) generates around them.
 * The callers turn the value into decimal digits (all of them: a float's
 * exact binary value through "% .255E", a _FLOAT's through "% .255Lf"), a
 * sign and a decimal point position; print_using() lays them out in the next
 * field of the format and rounds half up on those digits, once. The
 * original's static state lives in a struct here; the logic and its gotos
 * are kept as they are.
 *
 * Deviations: an empty format raises error 5 without the byte qb64pe reads
 * past the end of the string; NaN and infinities raise error 5 without
 * handing them to the C library (qb64pe's sprintf text fails its digit
 * parse: conformance/print_using_errors); a _FLOAT's digits have no 1024-byte
 * limit (qb64pe overflows its buffer above about 1E+766).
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

typedef struct {
    unsigned char *dig; /* digits, left justified */
    int32_t ndig;       /* number of digits */
    int32_t dp;         /* decimal point: 0 integer, 1 the digits * 10, -1 the digits / 10 */
    int32_t neg;
    char exp_char;      /* E, D (DOUBLE) or F (_FLOAT) */
} PuNum;

static void *xrealloc(void *p, size_t n) {
    void *q = realloc(p, n ? n : 1);
    if (!q)
        abort(); /* out of memory: qb64pe treats this as a critical error */
    return q;
}

static void out_add(qbrt_using *u, const void *s, int32_t n) {
    if (u->olen + n > u->ocap) {
        u->ocap = (u->olen + n) * 2;
        u->out = xrealloc(u->out, (size_t)u->ocap);
    }
    memcpy(u->out + u->olen, s, (size_t)n);
    u->olen += n;
}

static void out_chr(qbrt_using *u, int c) {
    unsigned char b = (unsigned char)c;
    out_add(u, &b, 1);
}

void qbrt_using_begin(qbrt_using *u, qbrt_str *fmt) {
    u->flen = fmt->len;
    u->fmt = xrealloc(NULL, (size_t)fmt->len);
    if (fmt->len)
        memcpy(u->fmt, fmt->chr, (size_t)fmt->len);
    u->ocap = 64;
    u->out = xrealloc(NULL, (size_t)u->ocap);
    u->olen = 0;
    u->pos = 0;
}

/* print_using(): the item n (a number) or str (a string) at format position
 * s2; returns where the next item starts. */
static int32_t print_using(qbrt_using *u, int32_t s2, PuNum *n, qbrt_str *pu_str) {
    const unsigned char *f = (const unsigned char *)u->fmt;
    int32_t x, z = 0, z2, z3, z4, ii;
    unsigned char c;
    int32_t stage, len, chrsleft, type, s;
    int32_t leading_plus, dollar_sign, asterisk_spaces, digits_before_point, commas;
    int32_t decimal_point, digits_after_point, trailing_plus, exponent_digits, trailing_minus;
    int32_t cant_fit, extra_sign_space, rounded, digits_and_commas_before_point, leading_zero;
    int32_t field_start, string_size;
    char ebuf[16];

    type = pu_str ? 2 : 1;
    s = s2;
    len = u->flen;
    if (!len) {
        qbrt_error(5);
        return 0;
    }

scan:
    rounded = 0;
rounded_repass:
    x = s - 1;
    leading_plus = 0;
    dollar_sign = 0;
    asterisk_spaces = 0;
    digits_before_point = 0;
    commas = 0;
    decimal_point = 0;
    digits_after_point = 0;
    trailing_plus = 0;
    exponent_digits = 0;
    trailing_minus = 0;
    digits_and_commas_before_point = 0;
    leading_zero = 0;
    stage = 0;

nextchar:
    x++;
    if (x < len) {
        c = f[x];
        chrsleft = len - x;
        if (stage >= 2 && stage <= 4) {
            if (c == '+') {
                trailing_plus = 1;
                x++;
                goto numeric_spacer;
            }
            if (c == '-') {
                trailing_minus = 1;
                x++;
                goto numeric_spacer;
            }
        }
        if (stage >= 2 && stage <= 3) {
            if (chrsleft >= 5 && c == '^' && f[x + 1] == '^' && f[x + 2] == '^' && f[x + 3] == '^' && f[x + 4] == '^') {
                exponent_digits = 3;
                stage = 4;
                x += 4;
                goto nextchar;
            }
            if (chrsleft >= 4 && c == '^' && f[x + 1] == '^' && f[x + 2] == '^' && f[x + 3] == '^') {
                exponent_digits = 2;
                stage = 4;
                x += 3;
                goto nextchar;
            }
        }
        if (stage == 3 && c == '#') {
            digits_after_point++;
            goto nextchar;
        }
        if (stage == 2 && c == ',') {
            commas = 1;
            digits_before_point++;
            goto nextchar;
        }
        if (stage <= 2) {
            if (c == '#') {
                digits_before_point++;
                stage = 2;
                goto nextchar;
            }
            if (c == '.') {
                decimal_point = 1;
                stage = 3;
                goto nextchar;
            }
        }
        if (stage <= 1) {
            if (chrsleft >= 3 && c == '*' && f[x + 1] == '*' && f[x + 2] == '$') {
                asterisk_spaces = 1;
                digits_before_point = 2;
                dollar_sign = 1;
                stage = 2;
                x += 2;
                goto nextchar;
            }
            if (chrsleft >= 2) {
                if (c == '*' && f[x + 1] == '*') {
                    asterisk_spaces = 1;
                    digits_before_point = 2;
                    stage = 2;
                    x++;
                    goto nextchar;
                }
                if (c == '$' && f[x + 1] == '$') {
                    dollar_sign = 1;
                    digits_before_point = 1;
                    stage = 2;
                    x++;
                    goto nextchar;
                }
            }
        }
        if (stage == 0 && c == '+') {
            leading_plus = 1;
            stage = 1;
            goto nextchar;
        }
    }
numeric_spacer:
    if (stage <= 1)
        goto invalid_numeric_format;
    if (digits_before_point == 0 && digits_after_point == 0)
        goto invalid_numeric_format;
    if (type == 0)
        return s; /* the start of the next field; the item has been added */
    if (type == 2) {
        qbrt_error(13);
        return 0;
    }

    /* reduce digits before the point */
    extra_sign_space = 0;
    if (exponent_digits) {
        if (!leading_plus && !trailing_plus && !trailing_minus) {
            digits_before_point--;
            if (digits_before_point == -1) {
                digits_after_point--;
                digits_before_point = 0;
                if (digits_after_point == 0) {
                    decimal_point = 0;
                    digits_before_point++;
                }
            }
            extra_sign_space = 1;
        }
    } else {
        if (n->neg && !leading_plus && !trailing_plus && !trailing_minus) {
            digits_before_point--;
            extra_sign_space = 1;
        }
        if (commas) {
            digits_and_commas_before_point = digits_before_point;
            ii = digits_before_point / 4; /* one in four positions is a comma */
            digits_before_point -= ii;
        }
    }

    /* '0' -> '.0' when the format has no digits before the point */
    if (digits_before_point == 0 && n->ndig + n->dp == 1 && n->dig[0] == '0')
        n->dp--;

    /* will the number fit? */
    cant_fit = 0;
    if (exponent_digits) {
        if (extra_sign_space && !n->neg && digits_before_point <= 0) {
            extra_sign_space = 0;
            digits_before_point++;
            if (digits_before_point == 1 && digits_after_point > 0) {
                digits_before_point--;
                extra_sign_space = 2; /* a 0 instead of a space */
            }
        }
        if (digits_before_point == 0 && digits_after_point == 0) {
            cant_fit = 1;
            digits_before_point = 1;
        }
        z2 = n->ndig + n->dp - 1; /* exponent of the most significant digit */
        z3 = digits_before_point ? digits_before_point - 1 : -1;
        z = z2 - z3; /* the exponent printed */
        z3 = abs(z);
        z2 = snprintf(ebuf, sizeof ebuf, "%u", (unsigned)z3);
        if (z2 > exponent_digits) {
            cant_fit = 1;
            exponent_digits = z2;
        }
    } else {
        z2 = 0;
        z = n->ndig + n->dp; /* digits before the point */
        if (digits_before_point < z) {
            digits_before_point = z;
            cant_fit = 1;
            if (commas)
                digits_and_commas_before_point = digits_before_point + (digits_before_point - 1) / 3;
        }
    }

    field_start = u->olen;
    ii = 0;
    asterisk_spaces = asterisk_spaces ? '*' : ' ';
    if (cant_fit)
        out_chr(u, '%');
    if (leading_plus)
        out_chr(u, n->neg ? '-' : '+');

    if (exponent_digits) {
        z4 = 0;
        if (dollar_sign)
            out_chr(u, '$');
        if (extra_sign_space)
            out_chr(u, n->neg ? '-' : extra_sign_space == 2 ? '0' : ' ');
        for (z3 = 0; z3 < digits_before_point; z3++)
            out_chr(u, ii < n->ndig ? n->dig[ii++] : '0');
        if (decimal_point)
            out_chr(u, '.');
        for (z3 = 0; z3 < digits_after_point; z3++)
            out_chr(u, ii < n->ndig ? n->dig[ii++] : '0');
        if (!rounded && ii < n->ndig && n->dig[ii] >= '5') {
            z = ii - 1;
            rounded = 1;
            memmove(&n->dig[1], &n->dig[0], (size_t)n->ndig);
            n->dig[0] = '0';
            z++;
            for (;;) {
                n->dig[z]++;
                if (n->dig[z] <= '9')
                    break;
                n->dig[z] = '0';
                z--;
            }
            if (n->dig[0] != '0')
                n->ndig++;
            else
                memmove(&n->dig[0], &n->dig[1], (size_t)n->ndig);
            u->olen = field_start;
            goto rounded_repass;
        }
        out_chr(u, n->exp_char);
        out_chr(u, z >= 0 ? '+' : '-');
        for (z3 = 0; z3 < exponent_digits - z2; z3++)
            out_chr(u, '0');
        out_add(u, ebuf, z2);
    } else {
        if (!commas)
            digits_and_commas_before_point = digits_before_point;
        z = n->ndig + n->dp; /* characters the whole part needs */
        z4 = 0;
        if (z < 0)
            z4 = -z; /* 0s between the point and the digits */
        if (commas)
            z = z + (z - 1) / 3;
        if (z < 0)
            z = 0;
        z2 = digits_and_commas_before_point - z;
        if (z == 0 && z2 > 0) {
            leading_zero = 1; /* .1 -> 0.1 where there is room */
            z2--;
        }
        for (z3 = 0; z3 < z2; z3++)
            out_chr(u, asterisk_spaces);
        if (extra_sign_space)
            out_chr(u, '-');
        if (dollar_sign)
            out_chr(u, '$');
        if (leading_zero)
            out_chr(u, '0');
        for (z3 = 0; z3 < z; z3++) {
            if (commas && ((z - z3) & 3) == 0)
                out_chr(u, ',');
            else
                out_chr(u, ii < n->ndig ? n->dig[ii++] : '0');
        }
        if (decimal_point)
            out_chr(u, '.');
        for (z3 = 0; z3 < digits_after_point; z3++) {
            if (z4) {
                z4--;
                out_chr(u, '0');
            } else {
                out_chr(u, ii < n->ndig ? n->dig[ii++] : '0');
            }
        }
        if (!rounded && ii < n->ndig && n->dig[ii] >= '5') {
            z = ii - 1;
            rounded = 1;
            memmove(&n->dig[1], &n->dig[0], (size_t)n->ndig);
            n->dig[0] = '0';
            z++;
            for (;;) {
                n->dig[z]++;
                if (n->dig[z] <= '9')
                    break;
                n->dig[z] = '0';
                z--;
            }
            if (n->dig[0] != '0')
                n->ndig++;
            else
                memmove(&n->dig[0], &n->dig[1], (size_t)n->ndig);
            u->olen = field_start;
            goto rounded_repass;
        }
    }

    if (trailing_plus)
        out_chr(u, n->neg ? '-' : '+');
    if (trailing_minus)
        out_chr(u, n->neg ? '-' : ' ');

    s = x;
    type = 0; /* the item has been added */
    if (s >= len)
        return 0;
    goto scan;

invalid_numeric_format:
    x = s;
    if (x < len) {
        c = f[x];
        string_size = 0;
        if (c == '&')
            string_size = -1;
        if (c == '!')
            string_size = 1;
        if (c == '\\') {
            z = 1;
            x++;
        get_str_fmt:
            if (x >= len)
                goto invalid_string_format;
            c = f[x];
            z++;
            if (c == ' ') {
                x++;
                goto get_str_fmt;
            }
            if (c != '\\')
                goto invalid_string_format;
            string_size = z;
        }
        if (string_size) {
            if (type == 0)
                return s;
            if (type == 1) {
                qbrt_error(13);
                return 0;
            }
            if (string_size != -1) {
                s += string_size;
                for (z = 0; z < string_size; z++)
                    out_chr(u, z < pu_str->len ? (unsigned char)pu_str->chr[z] : ' ');
            } else {
                out_add(u, pu_str->chr, pu_str->len);
                s++;
            }
            type = 0;
            if (s >= len)
                return 0;
            goto scan;
        }
    }
invalid_string_format:
    if (f[s] == '_' && s < len - 1) /* _ makes the next character literal; a final _ is itself */
        s++;
    out_chr(u, f[s]);
    s++;
    if (s >= len) {
        s = 0;
        if (type == 0)
            return s;
        if (s2 == 0) { /* the whole format has no field */
            qbrt_error(5);
            return 0;
        }
    }
    goto scan;
}

static void using_num(qbrt_using *u, PuNum *n) {
    u->pos = print_using(u, u->pos, n, NULL);
}

void qbrt_using_str(qbrt_using *u, qbrt_str *s) {
    if (qbrt_new_error)
        return;
    u->pos = print_using(u, u->pos, NULL, s);
}

/* print_using_integer64 */
void qbrt_using_i64(qbrt_using *u, int64_t v) {
    char b[32];
    unsigned char dig[32];
    if (qbrt_new_error)
        return;
    int len = snprintf(b, sizeof b, "% " PRId64, v);
    PuNum n = {dig, len - 1, 0, b[0] == '-', 'E'};
    memcpy(dig, b + 1, (size_t)(len - 1));
    using_num(u, &n);
}

/* print_using_uinteger64 */
void qbrt_using_u64(qbrt_using *u, uint64_t v) {
    char b[32];
    unsigned char dig[32];
    if (qbrt_new_error)
        return;
    int len = snprintf(b, sizeof b, "%" PRIu64, v);
    PuNum n = {dig, len, 0, 0, 'E'};
    memcpy(dig, b, (size_t)len);
    using_num(u, &n);
}

/* The digit parse of print_using_single/_double/_float: sign, digits, point,
 * digits, then an exponent unless the text ends after the fraction (only
 * the "%Lf" text of _FLOAT does). */
static void using_text(qbrt_using *u, const char *buf, int len, char exp_char) {
    unsigned char *dig = xrealloc(NULL, (size_t)len + 2);
    PuNum n = {dig, 0, 0, buf[0] == '-', exp_char};
    int i = 1, neg_exp = 0;
    int64_t exp = 0;
    while (i < len && buf[i] >= '0' && buf[i] <= '9')
        dig[n.ndig++] = (unsigned char)buf[i++];
    if (i >= len || buf[i] != '.')
        goto bad;
    i++;
    while (i < len && buf[i] >= '0' && buf[i] <= '9') {
        dig[n.ndig++] = (unsigned char)buf[i++];
        n.dp--;
    }
    if (i < len) {
        i++; /* the exponent letter */
        if (i >= len)
            goto bad;
        if (buf[i] == '-') {
            neg_exp = 1;
            i++;
        } else if (buf[i] == '+') {
            i++;
        }
        for (; i < len; i++) {
            if (buf[i] < '0' || buf[i] > '9')
                goto bad;
            exp = exp * 10 + buf[i] - '0';
        }
        n.dp += (int32_t)(neg_exp ? -exp : exp);
    } else if (exp_char != 'F') {
        goto bad;
    }
    using_num(u, &n);
    free(dig);
    return;
bad:
    free(dig);
    qbrt_error(5);
}

static void using_fp(qbrt_using *u, double v, char exp_char) {
    char b[320];
    if (qbrt_new_error)
        return;
    if (!isfinite(v)) {
        qbrt_error(5);
        return;
    }
    int len = snprintf(b, sizeof b, "% .255E", v);
    using_text(u, b, len, exp_char);
}

void qbrt_using_single(qbrt_using *u, float v) {
    using_fp(u, v, 'E');
}

void qbrt_using_double(qbrt_using *u, double v) {
    using_fp(u, v, 'D');
}

void qbrt_using_float(qbrt_using *u, long double v) {
    if (qbrt_new_error)
        return;
    if (!isfinite(v)) {
        qbrt_error(5);
        return;
    }
    int len = snprintf(NULL, 0, "% .255Lf", v);
    char *b = xrealloc(NULL, (size_t)len + 1);
    snprintf(b, (size_t)len + 1, "% .255Lf", v);
    using_text(u, b, len, 'F');
    free(b);
}

static void using_free(qbrt_using *u) {
    free(u->fmt);
    free(u->out);
    u->fmt = u->out = NULL;
}

/* With an error pending, the text so far is still written, without a line
 * end, and the error stays pending (skip_pu in xprint). */
void qbrt_using_print(qbrt_using *u, int32_t newline) {
    qbrt_str s = {u->out, u->olen, u->ocap, 0, NULL};
    int32_t e = qbrt_new_error;
    qbrt_new_error = 0;
    qbrt_print(&s);
    if (e)
        qbrt_new_error = e;
    else if (newline)
        qbrt_print_newline();
    using_free(u);
}

void qbrt_using_file_print(qbrt_using *u, int32_t fileno, int32_t newline) {
    qbrt_str s = {u->out, u->olen, u->ocap, 0, NULL};
    int32_t e = qbrt_new_error;
    qbrt_new_error = 0;
    qbrt_file_print(fileno, &s, 0, 0, e ? 0 : newline);
    if (e)
        qbrt_new_error = e;
    using_free(u);
}
