/* Strings: variables own their buffer; expression results are temporaries
 * collected in a list and freed after each statement (qbrt_tmp_cleanup). */
#include "qbrt.h"

#include <stdlib.h>
#include <string.h>

static qbrt_str **tmp_list;
static size_t tmp_count, tmp_cap;

static void *xrealloc(void *p, size_t n) {
    void *q = realloc(p, n ? n : 1);
    if (!q)
        qbrt_error(7); /* out of memory */
    return q;
}

static qbrt_str *str_alloc(int32_t len, int tmp) {
    qbrt_str *s = xrealloc(NULL, sizeof *s);
    s->cap = len > 0 ? len : 1;
    s->chr = xrealloc(NULL, (size_t)s->cap);
    s->len = len;
    s->tmp = (uint8_t)tmp;
    if (tmp) {
        if (tmp_count == tmp_cap) {
            tmp_cap = tmp_cap ? tmp_cap * 2 : 64;
            tmp_list = xrealloc(tmp_list, tmp_cap * sizeof *tmp_list);
        }
        tmp_list[tmp_count++] = s;
    }
    return s;
}

qbrt_str *qbrt_str_new_var(void) {
    return str_alloc(0, 0);
}

qbrt_str *qbrt_str_lit(const char *s, int32_t len) {
    qbrt_str *r = str_alloc(len, 1);
    if (len)
        memcpy(r->chr, s, (size_t)len);
    return r;
}

qbrt_str *qbrt_str_add(qbrt_str *a, qbrt_str *b) {
    qbrt_str *r = str_alloc(a->len + b->len, 1);
    if (a->len)
        memcpy(r->chr, a->chr, (size_t)a->len);
    if (b->len)
        memcpy(r->chr + a->len, b->chr, (size_t)b->len);
    return r;
}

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

static int str_cmp(qbrt_str *a, qbrt_str *b) {
    int32_t n = a->len < b->len ? a->len : b->len;
    int c = n ? memcmp(a->chr, b->chr, (size_t)n) : 0;
    if (c)
        return c;
    return (a->len > b->len) - (a->len < b->len);
}

int32_t qbrt_str_eq(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) == 0); }
int32_t qbrt_str_ne(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) != 0); }
int32_t qbrt_str_lt(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) < 0); }
int32_t qbrt_str_gt(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) > 0); }
int32_t qbrt_str_le(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) <= 0); }
int32_t qbrt_str_ge(qbrt_str *a, qbrt_str *b) { return -(str_cmp(a, b) >= 0); }

int qbrt_tmp_cleanup_cond(long double v) {
    qbrt_tmp_cleanup();
    return v != 0;
}

void qbrt_tmp_cleanup(void) {
    for (size_t i = 0; i < tmp_count; i++) {
        free(tmp_list[i]->chr);
        free(tmp_list[i]);
    }
    tmp_count = 0;
}
