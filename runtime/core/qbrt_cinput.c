/* INPUT and LINE INPUT: a port of libqb's qbs_input as qb64pe 4.5.0 runs it, on the
 * console (a $CONSOLE:ONLY program; docs/adr/1290-*.md) and on a page or an image
 * (docs/adr/1599-*.md), whose drawing is in gfx/qbrt_lineedit.c.
 *
 * On the console the statement reads its keys one at a time from the console stream,
 * a newline counting as Enter, and after every key checks the text typed so far against the
 * type of the field it is in. A key that makes the text invalid is dropped, and so
 * is any key past the last field; the text typed so far is then written to the
 * console again (the "backspace" redraw, which on the console writes the text and
 * no erase). Nothing else is echoed and Enter writes no newline. Enter ends the
 * statement, whatever has been typed: a field not reached is 0 or "".
 *
 * The reads go through qbrt_wait_input and qbrt_plat_console_read_line, so a
 * host-driven program yields until a line is there (ADR-1223). At the end of the
 * input qb64pe polls forever; here the program ends with a message instead.
 *
 * On a page the keys are INKEY$'s. Each is printed first and checked after, and a key
 * that is dropped is taken off the page again. */
#include "qbrt.h"
#include "../platform.h"
#include "../gfx/qbrt_gfx.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    char *p;
    int32_t len, cap;
} Buf;

static void buf_put(Buf *b, int c) {
    if (b->len == b->cap) {
        b->cap = b->cap ? b->cap * 2 : 64;
        b->p = realloc(b->p, (size_t)b->cap);
        if (!b->p)
            abort();
    }
    b->p[b->len++] = (char)c;
}

/* the console stream: one chunk of a line at a time */
static char in_line[1024];
static long in_n, in_pos;

static int next_key(void) {
    if (in_pos >= in_n) {
        qbrt_wait_input();
        in_n = qbrt_plat_console_read_line(in_line, sizeof in_line);
        in_pos = 0;
        if (in_n <= 0) {
            in_n = 0;
            qbrt_plat_shutdown();
            static const char msg[] = "qbrt: console input: end of input\n";
            qbrt_plat_error_write(msg, sizeof msg - 1);
            qbrt_exit(1);
        }
    }
    int c = (unsigned char)in_line[in_pos++];
    return c == '\n' ? 13 : c;
}

/* libqb's hexoct2uint64: 0 not a number in & notation, 1 hex, 2 octal, 3 binary;
 * the value of what is typed so far in *value */
static int hexoct(const uint8_t *s, int32_t len, uint64_t *value) {
    uint64_t result = 0;
    int type = 0, i, c;
    *value = 0;
    if (!len)
        return 1;
    if (s[0] != 38)
        return 0;
    if (len == 1)
        return 1;
    c = s[1];
    if (c == 72 || c == 104)
        type = 1;
    if (c == 79 || c == 111)
        type = 2;
    if (c == 66 || c == 98)
        type = 3;
    if (!type)
        return 0;
    if (len == 2)
        return type;
    if (type == 1) {
        if (len > 18)
            return 0;
        for (i = 2; i < len; i++) {
            result <<= 4;
            c = s[i];
            if ((c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102)) {
                if (c >= 97)
                    c -= 32;
                if (c >= 65)
                    c -= 7;
                c -= 48;
                result += (uint64_t)c;
            } else {
                return 0;
            }
        }
        *value = result;
        return 1;
    }
    if (type == 2) {
        if (len > 24)
            return 0;
        if (len == 24 && s[2] != 48 && s[2] != 49)
            return 0;
        for (i = 2; i < len; i++) {
            result <<= 3;
            c = s[i];
            if (c >= 48 && c <= 55)
                result += (uint64_t)(c - 48);
            else
                return 0;
        }
        *value = result;
        return 2;
    }
    if (len > 66)
        return 0;
    for (i = 2; i < len; i++) {
        result <<= 1;
        c = s[i];
        if (c >= 48 && c <= 49)
            result += (uint64_t)(c - 48);
        else
            return 0;
    }
    *value = result;
    return 3;
}

static const char uint64_max[] = "18446744073709551615";
static const char int64_max[] = "9223372036854775807";
static const char int64_max_neg[] = "9223372036854775808";
static const char single_max[] = "3402823";
static const char single_max_neg[] = "1401298";
static const char double_max[] = "17976931";
static const char double_max_neg[] = "4940656";

/* Checks the text of a field against the target's type, as qbs_input does after
 * every key, and stores what it means in the target. 0: the text is not valid. */
static int field_check(qbrt_input_target *t, Buf *arg) {
    int32_t l = arg->len;
    uint8_t *cp = (uint8_t *)arg->p;
    uint8_t *cp2;
    int is_unsigned = t->flags & QBRT_IN_UNSIGNED;
    int bits = t->bits;
    int32_t i, i2, i3, i4;
    int neg = 0, h;
    uint64_t max = ~(uint64_t)0, max_neg, multiple, value, hexvalue;
    int64_t finalvalue;

    if (t->flags & QBRT_IN_STRING) {
        if (t->fixlen && l > t->fixlen)
            return 0;
        qbrt_str_set(t->str, qbrt_str_lit(arg->p, l));
        return 1;
    }

    if (!(t->flags & QBRT_IN_FLOAT) && bits <= 32) {
        finalvalue = 0;
        if (l == 0)
            goto store_integer;
        max = 1;
        max <<= bits;
        max--;
        if ((h = hexoct(cp, l, &hexvalue))) {
            if (hexvalue > max)
                return 0;
            if (h == 1) {
                value = max;
                i = 0;
                for (i2 = 1; i2 <= 16; i2++) {
                    if (value & 0xF)
                        i = i2;
                    value >>= 4;
                }
                if (l > 2 + i)
                    return 0;
            }
            if (h == 2) {
                value = max;
                i = 0;
                for (i2 = 1; i2 <= 22; i2++) {
                    if (value & 0x7)
                        i = i2;
                    value >>= 3;
                }
                if (l > 2 + i)
                    return 0;
            }
            if (h == 3) {
                value = max;
                i = 0;
                for (i2 = 1; i2 <= 64; i2++) {
                    if (value & 0x1)
                        i = i2;
                    value >>= 1;
                }
                if (l > 2 + i)
                    return 0;
            }
            finalvalue = (int64_t)hexvalue;
            goto store_integer;
        }
        if (is_unsigned) {
            max_neg = 0;
        } else {
            max >>= 1;
            max_neg = max + 1;
        }
        i2 = 0;
        if (!is_unsigned && cp[i2] == 45) {
            if (l == 1)
                goto store_integer;
            i2++;
            neg = 1;
        }
        if (cp[i2] == 48 && l > i2 + 1)
            return 0;
        multiple = 1;
        value = 0;
        for (i = l - 1; i >= i2; i--) {
            i3 = cp[i] - 48;
            if (i3 < 0 || i3 > 9)
                return 0;
            value += multiple * (uint64_t)i3;
            if (is_unsigned) {
                if (value > max)
                    return 0;
            } else if (neg) {
                if (value > max_neg)
                    return 0;
            } else if (value > max) {
                return 0;
            }
            multiple *= 10;
        }
        finalvalue = neg ? (int64_t)(0 - value) : (int64_t)value;
    store_integer:
        t->i = finalvalue;
        return 1;
    }

    if (!(t->flags & QBRT_IN_FLOAT)) {
        /* INTEGER64 and _OFFSET: through sscanf, as qb64pe does */
        /* libqb never sets max on this path: the bound of its hex test is whatever the stack
         * held, which in qb64pe 4.5.0 is the largest INTEGER64 (conformance/input_console_types) */
        max = 0x7FFFFFFFFFFFFFFFULL;
        if (l == 0) {
            t->i = 0;
            return 1;
        }
        if ((h = hexoct(cp, l, &hexvalue))) {
            if (hexvalue > max)
                return 0;
            t->i = (int64_t)hexvalue;
            return 1;
        }
        i2 = 0;
        if (!is_unsigned && cp[i2] == 45) {
            if (l == 1) {
                t->i = 0;
                return 1;
            }
            i2++;
            neg = 1;
        }
        if (cp[i2] == 48 && l > i2 + 1)
            return 0;
        i4 = 0;
        for (i = l - 1; i >= i2; i--) {
            i3 = cp[i] - 48;
            if (i3 < 0 || i3 > 9)
                return 0;
            i4++;
        }
        cp2 = NULL;
        if (is_unsigned) {
            if (i4 > 20)
                return 0;
            if (i4 == 20)
                cp2 = (uint8_t *)uint64_max;
        } else {
            if (i4 > 19)
                return 0;
            if (i4 == 19)
                cp2 = (uint8_t *)(neg ? int64_max_neg : int64_max);
        }
        if (cp2) {
            for (i = 0; i < i4; i++) {
                if (cp[i + i2] < cp2[i])
                    break;
                if (cp[i + i2] > cp2[i])
                    return 0;
            }
        }
        {
            char *text = malloc((size_t)l + 1);
            if (!text)
                abort();
            memcpy(text, cp, (size_t)l);
            text[l] = 0;
            if (is_unsigned) {
                unsigned long long u = 0;
                sscanf(text, "%llu", &u);
                t->i = (int64_t)u;
            } else {
                long long v = 0;
                sscanf(text, "%lld", &v);
                t->i = (int64_t)v;
            }
            free(text);
        }
        return 1;
    }

    /* [-]9999[.]9999[E/D][+/-]99999 */
    {
        int32_t digits_before_point = 0, digits_after_point = 0, zeros_after_point = 0, neg_power = 0;
        int32_t num_significant_digits = 0;
        uint8_t significant_digits[1024]; /* the checks below read the first 8 at most */
        float fv = 0;
        double dv = 0;
        long double lv = 0;
        char *text;

        value = 0;
        if (bits == 32)
            fv = 0;
        if (bits == 64)
            dv = 0;
        if (bits == 256)
            lv = 0;

        if (l == 0)
            goto float_store;

        if ((h = hexoct(cp, l, &hexvalue))) {
            int64_t transfer = 0x7FFFFFFF;
            transfer <<= 32;
            transfer |= 0xFFFFFFFF;
            while (hexvalue > (uint64_t)transfer) {
                hexvalue -= (uint64_t)transfer;
                if (bits == 32)
                    fv += (float)transfer;
                if (bits == 64)
                    dv += (double)transfer;
                if (bits == 256)
                    lv += (long double)transfer;
            }
            transfer = (int64_t)hexvalue;
            if (bits == 32)
                fv += (float)transfer;
            if (bits == 64)
                dv += (double)transfer;
            if (bits == 256)
                lv += (long double)transfer;
            goto float_store;
        }

        i2 = 0;
        if (cp[i2] == 45) {
            if (l == 1)
                goto float_store;
            i2++;
            neg = 1;
        }
        if (cp[i2] == 48) {
            if (l > i2 + 1) {
                i2++;
                if (cp[i2] == 46)
                    goto decimal_point;
                return 0;
            }
            goto float_store;
        }
        for (i = i2; i < l; i++) {
            i3 = cp[i];
            if (i3 == 68 || i3 == 100 || i3 == 69 || i3 == 101) {
                if (i == i2)
                    return 0;
                i2 = i;
                goto exponent;
            }
            if (i3 == 46) {
                i2 = i;
                goto decimal_point;
            }
            i3 -= 48;
            if (i3 < 0 || i3 > 9)
                return 0;
            digits_before_point++;
            if (num_significant_digits < (int32_t)sizeof significant_digits)
                significant_digits[num_significant_digits++] = (uint8_t)(i3 + 48);
        }
        goto assess_float;

    decimal_point:
        i4 = 1;
        if (i2 == l - 1)
            goto assess_float;
        i2++;
        for (i = i2; i < l; i++) {
            i3 = cp[i];
            if (i3 == 68 || i3 == 100 || i3 == 69 || i3 == 101) {
                if (num_significant_digits) {
                    if (i == i2)
                        return 0;
                    i2 = i;
                    goto exponent;
                }
            }
            i3 -= 48;
            if (i3 < 0 || i3 > 9)
                return 0;
            if (i3)
                i4 = 0;
            if (i4)
                zeros_after_point++;
            digits_after_point++;
            if (num_significant_digits || i3) {
                if (num_significant_digits < (int32_t)sizeof significant_digits)
                    significant_digits[num_significant_digits++] = (uint8_t)(i3 + 48);
            }
        }
        goto assess_float;

    exponent:
        if (bits == 32) {
            i3 = cp[i2];
            if (i3 == 68 || i3 == 100)
                return 0;
        }
        i3 = cp[i2];
        if (i3 == 68 || i3 == 100)
            cp[i2] = 69;
        if (i2 == l - 1)
            goto assess_float;
        i2++;
        i3 = cp[i2];
        if (i3 == 45) {
            if (i2 == l - 1)
                goto assess_float;
            neg_power = 1;
            i2++;
        }
        if (i3 == 43) {
            if (i2 == l - 1)
                goto assess_float;
            i2++;
        }
        if (cp[i2] == 48 && l > i2 + 1)
            return 0;
        multiple = 1;
        value = 0;
        for (i = l - 1; i >= i2; i--) {
            i3 = cp[i] - 48;
            if (i3 >= 0 && i3 <= 9)
                value += multiple * (uint64_t)i3;
            else
                return 0;
            multiple *= 10;
        }

    assess_float:
        if (bits == 256)
            goto float_scan;
        {
            /* the limits of SINGLE and DOUBLE input (digits and exponent), as libqb has them */
            int single = bits == 32;
            int32_t zlimit = single ? 43 : 322, top = single ? 39 : 309, bottom = single ? -44 : -323;
            int32_t ntop = single ? 7 : 8, nprec = single ? 8 : 16;
            const char *smax = single ? single_max : double_max;
            const char *smin = single ? single_max_neg : double_max_neg;
            uint64_t expv = neg_power ? (0 - value) : value;
            if (zeros_after_point == 1 && digits_after_point == 1) {
                digits_after_point = 0;
                zeros_after_point = 0;
            }
            if (zeros_after_point > zlimit)
                return 0;
            if (digits_before_point == 0 && digits_after_point == zeros_after_point)
                goto float_scan;
            i = digits_before_point;
            if (!i)
                i = -zeros_after_point;
            {
                int32_t pos = (int32_t)((uint64_t)(int64_t)i + expv);
                if (pos > top)
                    return 0;
                if (pos == top) {
                    cp2 = (uint8_t *)smax;
                    i2 = num_significant_digits;
                    if (i2 > ntop)
                        i2 = ntop;
                    for (i3 = 0; i3 < i2; i3++) {
                        if (significant_digits[i3] > *cp2)
                            return 0;
                        if (significant_digits[i3] < *cp2)
                            break;
                        cp2++;
                    }
                }
                if (digits_after_point) {
                    if (digits_before_point) {
                        if (digits_after_point + digits_before_point > nprec)
                            return 0;
                    } else if (digits_after_point - zeros_after_point > nprec) {
                        return 0;
                    }
                }
                if (pos < bottom)
                    return 0;
                if (pos == bottom) {
                    cp2 = (uint8_t *)smin;
                    i2 = num_significant_digits;
                    if (i2 > 7)
                        i2 = 7;
                    for (i3 = 0; i3 < i2; i3++) {
                        if (significant_digits[i3] < *cp2)
                            return 0;
                        if (significant_digits[i3] > *cp2)
                            break;
                        cp2++;
                    }
                }
            }
        }
    float_scan:
        text = malloc((size_t)l + 1);
        if (!text)
            abort();
        memcpy(text, cp, (size_t)l);
        text[l] = 0;
        /* qb64pe's sscanf("%f"/"%lf"); strtod reads the same longest prefix on every libc (glibc's
         * sscanf of "1E" differs between versions) */
        if (bits == 32) {
            fv = strtof(text, NULL);
        } else {
            double d = strtod(text, NULL);
            if (bits == 64)
                dv = d;
            else
                lv = d;
        }
        free(text);
    float_store:
        t->f = bits == 32 ? (long double)fv : bits == 64 ? (long double)dv : lv;
        return 1;
    }
}

/* A field's text, from what is typed so far: "x,y" splits at commas outside a
 * quoted first part, a text that begins with a quote ends at the next one and takes
 * nothing after it. Returns the number of the field the text ends in, or 0 for a
 * text that cannot be (too many fields, or characters after a closing quote). */
static int split(const Buf *typed, Buf *args, int nfields, int lineinput) {
    int argn = 1, quote = 0, firstchr = 1;
    int32_t i;
    args[1].len = 0;
    for (i = 0; i < typed->len; i++) {
        int c = (uint8_t)typed->p[i];
        if (c == 44 && quote != 1 && !lineinput) {
            quote = 0;
            argn++;
            if (argn > nfields)
                return 0;
            args[argn].len = 0;
            firstchr = 1;
            continue;
        }
        if (c == 34) {
            if (firstchr && !lineinput) {
                quote = 1;
                firstchr = 0;
                continue;
            }
            if (quote == 1) {
                quote = 2;
                continue;
            }
        }
        if (quote == 2)
            return 0;
        buf_put(&args[argn], c);
        firstchr = 0;
    }
    return argn;
}

/* A page's key: what INKEY$ gives, polled as the other waits poll, so a host-driven
 * program yields and automatic display goes on. A key of two characters (the cursor
 * keys, the F keys) is dropped, so nothing can be edited but the end of the text
 * (conformance/win_input_keys). Closing the window ends the program in the backend. */
static int page_key(void) {
    size_t mark = qbrt_tmp_mark();
    for (;;) {
        qbrt_str *k;
        int len, c;
        qbrt_gfx_input_cursor(1);
        k = qbrt_inkey();
        len = k->len;
        c = len ? (unsigned char)k->chr[0] : 0;
        qbrt_tmp_free_to(mark);
        if (len == 1) {
            qbrt_gfx_input_cursor(0);
            return c;
        }
        if (len)
            continue;
        if (!qbrt_plat_key_can_arrive())
            qbrt_no_key("qbrt: INPUT on the screen: no key can arrive\n");
        qbrt_wait_ns(9000000u);
    }
}

/* The text without its last key: the console is given what is left once more, a page
 * is drawn again as it was before the statement, with what is left typed on it. */
static void take_back(Buf *typed, int page) {
    typed->len--;
    if (page)
        qbrt_gfx_input_redraw(typed->p, typed->len);
    else if (typed->len)
        qbrt_print(qbrt_str_lit(typed->p, typed->len));
}

void qbrt_console_input(qbrt_input_target *t, int32_t n, int32_t newline, int32_t lineinput) {
    Buf typed = {0}, typed2 = {0}, *args;
    int32_t i, addspaces = 0;
    int reparse = 1, argn = 1, page;
    if (qbrt_new_error)
        return;
    page = !qbrt_gfx_print_to_console();
    if (page)
        qbrt_gfx_input_begin();
    args = calloc((size_t)n + 2, sizeof *args);
    if (!args)
        abort();
    for (i = 0; i < n; i++) {
        t[i].i = 0;
        t[i].f = 0;
        t[i].set = 0;
        if (t[i].flags & QBRT_IN_STRING)
            qbrt_str_set(t[i].str, qbrt_str_lit("", 0));
    }
    for (;;) {
        int key;
        if (reparse) {
            int ok = 1;
            argn = split(&typed, args, n, lineinput);
            if (!argn)
                ok = 0;
            else
                ok = field_check(&t[argn - 1], &args[argn]);
            if (ok && argn)
                t[argn - 1].set = 1;
            if (!ok) {
                if (typed.len) {
                    take_back(&typed, page);
                    continue;
                }
            } else {
                typed2.len = 0;
                for (i = 0; i < typed.len; i++)
                    buf_put(&typed2, (uint8_t)typed.p[i]);
            }
        }
        reparse = 0;
        if (addspaces) {
            addspaces--;
            key = 32;
        } else {
            key = page ? page_key() : next_key();
        }
        if (key == 7) {
            qbrt_print(qbrt_str_lit("\a", 1));
            reparse = 1;
            continue;
        }
        if (key == 10 || key == 11 || key == 12 || (key >= 28 && key <= 31)) {
            reparse = 1;
            continue;
        }
        if (key == 9) {
            addspaces = 8 - (typed2.len & 7);
            reparse = 1;
            continue;
        }
        if (key == 13)
            break;
        if (key == 8) {
            if (!typed.len)
                continue;
            take_back(&typed, page);
            reparse = 1;
            continue;
        }
        buf_put(&typed2, key);
        if (page) {
            char c = (char)key;
            qbrt_gfx_page_print(&c, 1, 0);
        }
        typed.len = 0;
        for (i = 0; i < typed2.len; i++)
            buf_put(&typed, (uint8_t)typed2.p[i]);
        reparse = 1;
    }
    if (page) /* the console never writes the newline (qbs_input: !write_page->console) */
        qbrt_gfx_input_end(newline);
    for (i = 0; i <= n + 1; i++)
        free(args[i].p);
    free(args);
    free(typed.p);
    free(typed2.p);
}
