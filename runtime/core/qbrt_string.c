/* Strings: variables own their buffer; expression results are temporaries
 * kept on a stack and freed back to a mark after each statement
 * (qbrt_tmp_free_to). */
#include "qbrt.h"

#include <stdlib.h>
#include <string.h>

static qbrt_str **tmp_list;
static size_t tmp_cap;
size_t qbrt_tmp_count;

static void *xrealloc(void *p, size_t n) {
    void *q = realloc(p, n ? n : 1);
    if (!q)
        abort(); /* out of memory: qb64pe treats this as a critical error */
    return q;
}

static void list_grow(void) {
    tmp_cap = tmp_cap ? tmp_cap * 2 : 64;
    tmp_list = xrealloc(tmp_list, tmp_cap * sizeof *tmp_list);
}

static inline void list_push(qbrt_str *s) {
    if (qbrt_tmp_count == tmp_cap)
        list_grow();
    tmp_list[qbrt_tmp_count++] = s;
}

static inline void tmp_push(qbrt_str *s) {
    list_push(s);
    s->tmp = 1;
}

/* An array element that a statement passes to a SUB or FUNCTION, or holds
 * while it calls one: a REDIM or ERASE there must not free the string before
 * the statement ends (#797, conformance/arr_elem_ref_redim). It gets a place
 * on the stack of temporaries, and is freed there when its array is gone. */
qbrt_str *qbrt_str_pin(qbrt_str *s) {
    list_push(s);
    s->pins++;
    return s;
}

/* Strings get a buffer of at least POOL_CAP bytes. Released temporaries and
 * freed variables with exactly that buffer are kept for reuse, so a loop
 * that makes short strings (MID$ of one character, MKS$, a SUB's local
 * string) does not call malloc and free twice for each of them (#166), and
 * neither does a call of a procedure with a local string array of some
 * thousand elements (#790). A full pool holds about 0.5 MB. A string in the
 * pool is neither pinned nor dead. */
#define POOL_MAX 4096
#define POOL_CAP 64
static qbrt_str *pool[POOL_MAX];
static int pool_n;

static qbrt_str *str_alloc(int32_t len, int tmp) {
    int32_t cap = len > POOL_CAP ? len : POOL_CAP;
    qbrt_str *s;
    if (pool_n && cap == POOL_CAP) {
        s = pool[--pool_n];
    } else {
        s = xrealloc(NULL, sizeof *s);
        s->cap = cap;
        s->chr = xrealloc(NULL, (size_t)cap);
        s->dead = 0;
        s->pins = 0;
    }
    s->len = len;
    s->tmp = 0;
    s->field = NULL;
    if (tmp)
        tmp_push(s);
    return s;
}

qbrt_str *qbrt_str_new_var(void) {
    return str_alloc(0, 0);
}

void qbrt_str_free(qbrt_str *var) {
    if (!var)
        return;
    if (qbrt_varptr_used)
        qbrt_varptr_drop(var);
    if (var->field)
        qbrt_field_free(var);
    if (var->pins) {
        var->dead = 1;
        return;
    }
    if (pool_n < POOL_MAX && var->cap == POOL_CAP) {
        pool[pool_n++] = var;
        return;
    }
    free(var->chr);
    free(var);
}

qbrt_str *qbrt_str_lit(const char *s, int32_t len) {
    qbrt_str *r = str_alloc(len, 1);
    if (len)
        memcpy(r->chr, s, (size_t)len);
    return r;
}

qbrt_str *qbrt_str_tmp_copy(qbrt_str *s) {
    return qbrt_str_lit(s->chr, s->len);
}

qbrt_str *qbrt_str_ret(qbrt_str *var) {
    tmp_push(var);
    return var;
}

/* The result variable of such a FUNCTION starts as n NUL bytes, as a STRING * n variable does */
void qbrt_str_nul(qbrt_str *var, int32_t n) {
    qbrt_str *z = str_alloc(n, 1);
    memset(z->chr, 0, (size_t)n);
    qbrt_str_set(var, z);
}

/* The result of a FUNCTION whose name _DEFINE ... AS STRING * n typed: n bytes, padded
 * with spaces or cut (conformance/define_fixstr_procs) */
qbrt_str *qbrt_str_ret_fit(qbrt_str *var, int32_t n) {
    qbrt_str *r = str_alloc(n, 1);
    int32_t k = var->len < n ? var->len : n;
    if (k > 0)
        memcpy(r->chr, var->chr, (size_t)k);
    if (k < n)
        memset(r->chr + k, ' ', (size_t)(n - k));
    tmp_push(var);
    return r;
}

/* qbs_add: an empty operand passes the other one on, itself */
qbrt_str *qbrt_str_add(qbrt_str *a, qbrt_str *b) {
    if (!b->len)
        return a;
    if (!a->len)
        return b;
    qbrt_str *r = str_alloc(a->len + b->len, 1);
    if (a->len)
        memcpy(r->chr, a->chr, (size_t)a->len);
    if (b->len)
        memcpy(r->chr + a->len, b->chr, (size_t)b->len);
    return r;
}

/* qbs_set stores whether or not an error is pending: after a failed
 * subscript check the source is element 0, which qb64pe copies
 * (conformance/str_elem_err, conformance/type_oob). The statements that skip
 * the store on an error (a failing destination subscript) test it themselves. */
void qbrt_str_set(qbrt_str *dst, qbrt_str *src) {
    if (dst == src)
        return;
    if (src->len > dst->cap) {
        dst->chr = xrealloc(dst->chr, (size_t)src->len);
        dst->cap = src->len;
    }
    if (src->len)
        memmove(dst->chr, src->chr, (size_t)src->len);
    dst->len = src->len;
}

/* swap_string (qb64pe internal/c/qbx.cpp): a copy of a, a = b, b = the copy */
void qbrt_swap_str(qbrt_str *a, qbrt_str *b) {
    qbrt_str *c = qbrt_str_tmp_copy(a);
    qbrt_str_set(a, b);
    qbrt_str_set(b, c);
}

static int str_cmp(qbrt_str *a, qbrt_str *b) {
    int32_t n = a->len < b->len ? a->len : b->len;
    int c = n ? memcmp(a->chr, b->chr, (size_t)n) : 0;
    if (c)
        return c;
    return (a->len > b->len) - (a->len < b->len);
}

/* qbs_equal: strings of different lengths differ, whatever their text, which is then not read (#790) */
static int str_same(const qbrt_str *a, const qbrt_str *b) {
    return a->len == b->len && (!a->len || !memcmp(a->chr, b->chr, (size_t)a->len));
}

int32_t qbrt_str_eq(qbrt_str *a, qbrt_str *b) { return -str_same(a, b); }
int32_t qbrt_str_ne(qbrt_str *a, qbrt_str *b) { return -!str_same(a, b); }
int32_t qbrt_str_lt(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) < 0); }
int32_t qbrt_str_gt(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) > 0); }
int32_t qbrt_str_le(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) <= 0); }
int32_t qbrt_str_ge(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) >= 0); }

void qbrt_tmp_release(size_t mark) {
    qbrt_fixstr_flush(mark);
    while (qbrt_tmp_count > mark) {
        qbrt_str *s = tmp_list[--qbrt_tmp_count];
        if (s->pins) {
            if (--s->pins || !s->dead)
                continue;
            if (s->dead == 2)
                qbrt_arr_drop(s);
            s->dead = 0;
        }
        if (pool_n < POOL_MAX && s->cap == POOL_CAP) {
            pool[pool_n++] = s;
            continue;
        }
        free(s->chr);
        free(s);
    }
}

void qbrt_tmp_cleanup(void) {
    qbrt_tmp_release(0);
}

/* ---- string functions ---------------------------------------------------- */

static qbrt_str *copy_of(qbrt_str *s, int32_t start0, int32_t n) {
    qbrt_str *r = str_alloc(n, 1);
    if (n)
        memcpy(r->chr, s->chr + start0, (size_t)n);
    return r;
}

/* A part of s. The whole of s is s itself, as libqb's qbs_left, qbs_right,
 * func_mid, qbs_ltrim and qbs_rtrim "pass on" their argument: a SUB that
 * receives LEFT$(v$, LEN(v$)) gets v$ by reference
 * (conformance/sub_byref.bas). */
static qbrt_str *sub_copy(qbrt_str *s, int32_t start0, int32_t n) {
    if (start0 == 0 && n == s->len)
        return s;
    return copy_of(s, start0, n);
}

/* qbs_left */
qbrt_str *qbrt_left(qbrt_str *s, int32_t n) {
    if (n > s->len)
        n = s->len;
    if (n < 0)
        n = 0;
    return sub_copy(s, 0, n);
}

/* qbs_right */
qbrt_str *qbrt_right(qbrt_str *s, int32_t n) {
    if (n > s->len)
        n = s->len;
    if (n < 0)
        n = 0;
    return sub_copy(s, s->len - n, n);
}

/* func_mid */
qbrt_str *qbrt_mid(qbrt_str *s, int32_t start, int32_t l, int32_t passed) {
    if (passed) {
        if (start < 1) {
            l = l - 1 + start;
            start = 1;
        }
        if (l >= 1 && start <= s->len) {
            if (start + l > s->len)
                l = s->len - start + 1;
        } else {
            l = 0;
            start = 1;
        }
    } else {
        if (start < 1)
            start = 1;
        l = s->len - start + 1;
        if (l < 1) {
            l = 0;
            start = 1;
        }
    }
    return sub_copy(s, start - 1, l);
}

/* sub_mid: the MID$ statement */
void qbrt_mid_set(qbrt_str *dest, int32_t start, int32_t l, qbrt_str *src, int32_t passed) {
    int32_t src_offset = 0;
    if (qbrt_new_error)
        return;
    if (!passed)
        l = src->len;
    if (start < 1) {
        l = l + start - 1;
        src_offset = -start + 1;
        start = 1;
    }
    if (l <= 0 || start > dest->len)
        return;
    if (start + l - 1 > dest->len)
        l = dest->len - start + 1;
    if (src_offset >= src->len)
        return;
    if (l > src->len - src_offset)
        l = src->len - src_offset;
    memmove(dest->chr + start - 1, src->chr + src_offset, (size_t)l);
}

/* The ASC statement (qb64pe.bas, 'ASC statement (fully inline)'): the byte at pos
 * (1 when the statement has no position) becomes code & 255; a position outside the
 * string, an empty string included, is error 5. */
void qbrt_asc_set(qbrt_str *dst, int32_t pos, int32_t code) {
    if (pos > 0 && pos <= dst->len)
        dst->chr[pos - 1] = (char)code;
    else
        qbrt_error(5);
}

/* qbs_ltrim / qbs_rtrim: spaces only */
qbrt_str *qbrt_ltrim(qbrt_str *s) {
    int32_t i = 0;
    while (i < s->len && s->chr[i] == ' ')
        i++;
    return sub_copy(s, i, s->len - i);
}

qbrt_str *qbrt_rtrim(qbrt_str *s) {
    int32_t n = s->len;
    while (n > 0 && s->chr[n - 1] == ' ')
        n--;
    return sub_copy(s, 0, n);
}

/* qbs__trim: qbs_rtrim(qbs_ltrim(str)) */
qbrt_str *qbrt_trim(qbrt_str *s) {
    return qbrt_rtrim(qbrt_ltrim(s));
}

/* func__str_compare: -1, 0 or 1 by memcmp over the shorter length, then by length */
int32_t qbrt_strcmp(qbrt_str *a, qbrt_str *b) {
    int32_t l1 = a->len, l2 = b->len;
    if (!l1)
        return l2 ? -1 : 0;
    if (!l2)
        return 1;
    int i = memcmp(a->chr, b->chr, (size_t)(l1 <= l2 ? l1 : l2));
    if (i < 0)
        return -1;
    if (i > 0)
        return 1;
    return l1 < l2 ? -1 : l1 > l2 ? 1 : 0;
}

/* func__str_nc_compare: the same with A-Z compared as a-z */
int32_t qbrt_stricmp(qbrt_str *a, qbrt_str *b) {
    int32_t l1 = a->len, l2 = b->len;
    if (!l1)
        return l2 ? -1 : 0;
    if (!l2)
        return 1;
    int32_t limit = l1 <= l2 ? l1 : l2;
    for (int32_t i = 0; i < limit; i++) {
        int v1 = (unsigned char)a->chr[i], v2 = (unsigned char)b->chr[i];
        if (v1 > 64 && v1 < 91)
            v1 |= 32;
        if (v2 > 64 && v2 < 91)
            v2 |= 32;
        if (v1 < v2)
            return -1;
        if (v1 > v2)
            return 1;
    }
    return l1 < l2 ? -1 : l1 > l2 ? 1 : 0;
}

/* qbs_ucase / qbs_lcase: ASCII letters only */
qbrt_str *qbrt_ucase(qbrt_str *s) {
    if (!s->len)
        return s;
    qbrt_str *r = copy_of(s, 0, s->len);
    for (int32_t i = 0; i < r->len; i++)
        if (r->chr[i] >= 'a' && r->chr[i] <= 'z')
            r->chr[i] = (char)(r->chr[i] & ~32);
    return r;
}

qbrt_str *qbrt_lcase(qbrt_str *s) {
    if (!s->len)
        return s;
    qbrt_str *r = copy_of(s, 0, s->len);
    for (int32_t i = 0; i < r->len; i++)
        if (r->chr[i] >= 'A' && r->chr[i] <= 'Z')
            r->chr[i] = (char)(r->chr[i] | 32);
    return r;
}

/* func_chr */
qbrt_str *qbrt_chr(int32_t code) {
    if (code < 0 || code > 255) {
        qbrt_error(5);
        return str_alloc(0, 1);
    }
    qbrt_str *r = str_alloc(1, 1);
    r->chr[0] = (char)code;
    return r;
}

/* qbs_asc (both overloads) */
int32_t qbrt_asc(qbrt_str *s, int32_t pos, int32_t passed) {
    uint32_t i = passed ? (uint32_t)pos - 1u : 0u;
    if (i < (uint32_t)s->len)
        return (unsigned char)s->chr[i];
    qbrt_error(5);
    return 0;
}

/* func_instr */
int32_t qbrt_instr(int32_t start, qbrt_str *str, qbrt_str *sub, int32_t passed) {
    if (!passed)
        start = 1;
    if (!str->len)
        return 0;
    if (start < 1) {
        start = 1;
        if (!sub->len)
            return 0;
    }
    if (start > str->len)
        return 0;
    if (!sub->len)
        return start;
    if (start + sub->len - 1 > str->len)
        return 0;
    /* A place is compared only where the first and the last byte match: a
     * memcmp at every place made an absent byte 130 times slower than in
     * qb64pe (#720). memchr skips a stretch without the first byte, but only
     * after 16 such bytes: a call for each short gap would cost more than the
     * loop, above all in wasm. */
    const char *last = str->chr + str->len - sub->len;
    char first = sub->chr[0], end = sub->chr[sub->len - 1];
    int misses = 0;
    for (const char *p = str->chr + start - 1; p <= last; p++) {
        if (*p == first) {
            if (p[sub->len - 1] == end && !memcmp(p, sub->chr, (size_t)sub->len))
                return (int32_t)(p - str->chr) + 1;
            misses = 0;
        } else if (++misses == 16) {
            p = memchr(p, (unsigned char)first, (size_t)(last - p) + 1);
            if (!p)
                return 0;
            p--;
            misses = 0;
        }
    }
    return 0;
}

/* func__instrrev */
int32_t qbrt_instrrev(int32_t start, qbrt_str *str, qbrt_str *sub, int32_t passed) {
    if (!str->len)
        return 0;
    if (sub->len > str->len)
        return 0;
    if (!passed) {
        if (sub->len == str->len && !memcmp(str->chr, sub->chr, (size_t)str->len))
            return 1;
        start = str->len - sub->len + 1;
    }
    if (start < 1)
        start = str->len - sub->len + 1;
    if (start > str->len)
        start = str->len - sub->len + 1;
    if (!sub->len)
        return start - 1;
    if (start + sub->len - 1 > str->len)
        start = str->len - sub->len + 1;
    int32_t fwd = 0, found = 0, result = 0;
    do {
        fwd = qbrt_instr(fwd + 1, str, sub, 1);
        if (fwd > 0) {
            found = fwd;
            if (found <= start)
                result = found;
            if (found > start)
                break;
        }
    } while (fwd > 0);
    return result;
}

/* func_space */
qbrt_str *qbrt_space(int32_t n) {
    if (n < 0)
        n = 0;
    qbrt_str *r = str_alloc(n, 1);
    if (n)
        memset(r->chr, ' ', (size_t)n);
    return r;
}

/* func_string */
qbrt_str *qbrt_string_n(int32_t n, int32_t code) {
    if (n < 0)
        n = 0;
    qbrt_str *r = str_alloc(n, 1);
    if (n)
        memset(r->chr, code & 0xFF, (size_t)n);
    return r;
}

/* STRING$(n, s$): qb64pe passes s$'s first byte (s->chr[0]) without a
 * length check; for an empty s$ that byte is the NUL after the literal. */
qbrt_str *qbrt_string_s(int32_t n, qbrt_str *s) {
    return qbrt_string_n(n, s->len ? (unsigned char)s->chr[0] : 0);
}
