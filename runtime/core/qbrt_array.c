#ifdef OLD_PRESERVE
/* Arrays: DIM, REDIM, ERASE, LBOUND/UBOUND (docs/adr/0011-arrays.md).
 *
 * Mirrors the descriptor code qb64pe 4.5.0 generates (the REDIM and ERASE
 * blocks of its C++ output, func_lbound/func_ubound in libqb.cpp): a count
 * of zero or less raises error 5, an allocated array given to DIM or a
 * static array given to REDIM raises error 10 and is left as it is, and
 * ERASE zeroes a static array but deallocates a dynamic one
 * (conformance/arr_erase, arr_dup, arr_bound_err). */
#include "qbrt.h"

#include <stdlib.h>
#include <string.h>

static void *dummy;
static size_t dummy_size;
static qbrt_str *str_dummy[1];

/* A zeroed element for an unallocated array to point at. Buffers are never
 * freed: arrays may still point at a smaller one. */
static void *dummy_for(int32_t elsize, int is_str) {
    if (is_str) {
        if (!str_dummy[0])
            str_dummy[0] = qbrt_str_new_var();
        return str_dummy;
    }
    if ((size_t)elsize > dummy_size) {
        size_t n = dummy_size ? dummy_size : 64;
        while (n < (size_t)elsize)
            n *= 2;
        void *p = calloc(1, n);
        if (!p)
            abort();
        dummy = p;
        dummy_size = n;
    }
    return dummy;
}

/* The zero value of a TYPE, shared by its unallocated arrays and never freed. */
static void *udt_dummy(qbrt_array *a) {
    if (!a->ops->dummy) {
        void *p = calloc(1, (size_t)a->elsize);
        if (!p)
            abort();
        a->ops->init(p);
        a->ops->dummy = p;
    }
    return a->ops->dummy;
}

static void set_unallocated(qbrt_array *a) {
    for (int d = 0; d < a->ndims; d++) {
        a->lb[d] = 2147483647;
        a->n[d] = 0;
        a->st[d] = 0;
    }
    a->flags &= QBRT_ARR_STR;
    a->data = a->ops ? udt_dummy(a) : dummy_for(a->elsize, a->flags & QBRT_ARR_STR);
}

void qbrt_arr_init(qbrt_array *a, int32_t ndims, int32_t elsize, int32_t is_str) {
    memset(a, 0, sizeof *a);
    a->ndims = ndims;
    a->elsize = elsize;
    a->flags = is_str ? QBRT_ARR_STR : 0;
    set_unallocated(a);
}

void qbrt_arr_init_udt(qbrt_array *a, int32_t ndims, int32_t elsize, qbrt_udt_ops *ops) {
    memset(a, 0, sizeof *a);
    a->ndims = ndims;
    a->elsize = elsize;
    a->ops = ops;
    set_unallocated(a);
}

/* Each value of an array of a TYPE, for its init or free. */
static void each_udt(qbrt_array *a, int64_t count, void (*fn)(void *)) {
    char *p = a->data;
    for (int64_t i = 0; i < count; i++)
        fn(p + i * (int64_t)a->elsize);
}

/* Elements allocated: a zero count does not multiply (see allocate()). */
static int64_t total(const qbrt_array *a) {
    int64_t t = 1;
    for (int d = 0; d < a->ndims; d++)
        if (a->n[d])
            t *= a->n[d];
    return t;
}

static void release(qbrt_array *a) {
    if (!(a->flags & QBRT_ARR_ALLOC))
        return;
    if (a->flags & QBRT_ARR_STR) {
        qbrt_str **s = a->data;
        for (int64_t i = 0, t = total(a); i < t; i++)
            qbrt_str_free(s[i]);
    }
    if (a->ops)
        each_udt(a, total(a), a->ops->free);
    free(a->data);
    set_unallocated(a);
}

/* Sets the bounds and allocates zeroed elements. A count of zero raises
 * error 5 and still allocates (one element, which no subscript reaches),
 * as the generated code does; a negative count is an error 5 that leaves
 * the array unallocated (qb64pe goes on to fail with "Out of memory").
 * With keep, an array of strings takes over its first strings (the lesser of
 * keep_n and the new count, none for a count of zero), and keep has NULL in
 * their place. A string that a FIELD statement bound to a file loses that,
 * as the copy that qb64pe makes has never had it (conformance/arr_preserve_field).
 * One that a caller's statement still uses stays behind, as qb64pe's does, and
 * the new array gets a copy (conformance/arr_elem_ref_redim). */
static void allocate_keeping(qbrt_array *a, const int64_t *bounds, qbrt_str **keep, uint64_t keep_n) {
    uint64_t elems = 1;
    for (int d = 0; d < a->ndims; d++) {
        int64_t lo = bounds[2 * d], n = bounds[2 * d + 1] - lo + 1;
        if (n <= 0) {
            qbrt_error(5);
            if (n < 0)
                return;
            keep_n = 0;
        }
        a->lb[d] = lo;
        a->n[d] = n;
        a->st[d] = (int64_t)elems;
        if (n && elems > UINT64_MAX / (uint64_t)n) {
            qbrt_error(7);
            set_unallocated(a);
            return;
        }
        if (n)
            elems *= (uint64_t)n;
    }
    if (elems > SIZE_MAX / (size_t)a->elsize) {
        qbrt_error(7);
        set_unallocated(a);
        return;
    }
    void *p = calloc((size_t)elems, (size_t)a->elsize);
    if (!p) {
        qbrt_error(7);
        set_unallocated(a);
        return;
    }
    if (a->flags & QBRT_ARR_STR) {
        qbrt_str **s = p;
        for (uint64_t i = 0; i < elems; i++) {
            if (i >= keep_n) {
                s[i] = qbrt_str_new_var();
                continue;
            }
            if (keep[i]->pins) {
                s[i] = qbrt_str_new_var();
                qbrt_str_set(s[i], keep[i]);
                continue;
            }
            s[i] = keep[i];
            keep[i] = NULL;
            if (s[i]->field)
                qbrt_field_free(s[i]);
        }
    }
    a->data = p;
    a->flags |= QBRT_ARR_ALLOC;
    if (a->ops)
        each_udt(a, (int64_t)elems, a->ops->init);
}

static void allocate(qbrt_array *a, const int64_t *bounds) {
    allocate_keeping(a, bounds, NULL, 0);
}

void qbrt_arr_dim(qbrt_array *a, int32_t is_static, const int64_t *bounds) {
    if (a->flags & QBRT_ARR_ALLOC) {
        qbrt_error(10);
        return;
    }
    allocate(a, bounds);
    qbrt_mem_lock_renew(a->lock);
    if (is_static && (a->flags & QBRT_ARR_ALLOC))
        a->flags |= QBRT_ARR_STATIC;
}

void qbrt_arr_redim(qbrt_array *a, const int64_t *bounds) {
    if (a->flags & QBRT_ARR_STATIC) {
        qbrt_error(10);
        return;
    }
    release(a);
    allocate(a, bounds);
    qbrt_mem_lock_renew(a->lock);
}

/* REDIM _PRESERVE: the new array takes the first min(old, new) elements of
 * the old one in memory order (the first subscript varies fastest), not by
 * subscript, so they move when a lower dimension changes. An array that is
 * not allocated is simply allocated (conformance/arr_preserve*). Strings are
 * taken over, not copied, so a growing array does not pay for all its text at
 * each step (#795). */
void qbrt_arr_redim_preserve(qbrt_array *a, const int64_t *bounds) {
    if (a->flags & QBRT_ARR_STATIC) {
        qbrt_error(10);
        return;
    }
    if (!(a->flags & QBRT_ARR_ALLOC)) {
        allocate(a, bounds);
        return;
    }
    qbrt_array old = *a;
    uint64_t old_total = 1;
    for (int d = 0; d < old.ndims; d++)
        old_total *= (uint64_t)old.n[d];
    int is_str = (a->flags & QBRT_ARR_STR) != 0;
    set_unallocated(a);
    allocate_keeping(a, bounds, is_str ? old.data : NULL, is_str ? old_total : 0);
    if ((a->flags & QBRT_ARR_ALLOC) && !is_str) {
        uint64_t new_total = 1;
        for (int d = 0; d < a->ndims; d++)
            new_total *= (uint64_t)a->n[d];
        uint64_t copy = old_total < new_total ? old_total : new_total;
        if (copy && a->ops && a->ops->copy) {
            /* a TYPE with strings: the old values are freed below, so each
             * surviving one is copied by the TYPE's own copy (#575) */
            char *dst = a->data, *src = old.data;
            for (uint64_t i = 0; i < copy; i++)
                a->ops->copy(dst + i * (uint64_t)a->elsize, src + i * (uint64_t)a->elsize);
        } else if (copy) {
            memcpy(a->data, old.data, (size_t)copy * (size_t)a->elsize);
        }
    }
    release(&old);
}

void qbrt_arr_erase(qbrt_array *a) {
    if (!(a->flags & QBRT_ARR_ALLOC))
        return;
    if (!(a->flags & QBRT_ARR_STATIC)) {
        release(a);
        return;
    }
    int64_t t = total(a);
    if (a->ops) {
        each_udt(a, t, a->ops->free);
        each_udt(a, t, a->ops->init);
    } else if (a->flags & QBRT_ARR_STR) {
        qbrt_str **s = a->data;
        for (int64_t i = 0; i < t; i++)
            s[i]->len = 0;
    } else {
        memset(a->data, 0, (size_t)t * (size_t)a->elsize);
    }
}

void qbrt_arr_free(qbrt_array *a) {
    a->flags &= ~QBRT_ARR_STATIC;
    release(a);
    qbrt_mem_lock_free(a->lock);
    a->lock = NULL;
}

int64_t qbrt_arr_bytes(const qbrt_array *a) {
    return (a->flags & QBRT_ARR_ALLOC) ? total(a) * a->elsize : 0;
}

qbrt_mem qbrt_arr_mem(qbrt_array *a, int64_t first, int64_t first2, int64_t type) {
    if (!a->lock)
        a->lock = qbrt_mem_lock_new(QBRT_MEM_LOCK_ARRAY);
    int64_t size = (a->flags & QBRT_ARR_ALLOC) ? (total(a) - first2) * a->elsize : 0;
    return qbrt_mem_of((char *)a->data + first * a->elsize, size, type | QBRT_MEMT_ARRAY, a->elsize, a->lock);
}

static int bound_dim(qbrt_array *a, int32_t dim) {
    if (dim < 1 || dim > a->ndims || !(a->flags & QBRT_ARR_ALLOC)) {
        qbrt_error(9);
        return -1;
    }
    return dim - 1;
}

int64_t qbrt_lbound(qbrt_array *a, int32_t dim) {
    int d = bound_dim(a, dim);
    return d < 0 ? 0 : a->lb[d];
}

int64_t qbrt_ubound(qbrt_array *a, int32_t dim) {
    int d = bound_dim(a, dim);
    return d < 0 ? 0 : a->lb[d] + a->n[d] - 1;
}
#else
/* Arrays: DIM, REDIM, ERASE, LBOUND/UBOUND (docs/adr/0011-arrays.md).
 *
 * Mirrors the descriptor code qb64pe 4.5.0 generates (the REDIM and ERASE
 * blocks of its C++ output, func_lbound/func_ubound in libqb.cpp): a count
 * of zero or less raises error 5, an allocated array given to DIM or a
 * static array given to REDIM raises error 10 and is left as it is, and
 * ERASE zeroes a static array but deallocates a dynamic one
 * (conformance/arr_erase, arr_dup, arr_bound_err). */
#include "qbrt.h"

#include <stdlib.h>
#include <string.h>

static void *dummy;
static size_t dummy_size;
static qbrt_str *str_dummy[1];

/* A zeroed element for an unallocated array to point at. Buffers are never
 * freed: arrays may still point at a smaller one. */
static void *dummy_for(int32_t elsize, int is_str) {
    if (is_str) {
        if (!str_dummy[0])
            str_dummy[0] = qbrt_str_new_var();
        return str_dummy;
    }
    if ((size_t)elsize > dummy_size) {
        size_t n = dummy_size ? dummy_size : 64;
        while (n < (size_t)elsize)
            n *= 2;
        void *p = calloc(1, n);
        if (!p)
            abort();
        dummy = p;
        dummy_size = n;
    }
    return dummy;
}

/* The zero value of a TYPE, shared by its unallocated arrays and never freed. */
static void *udt_dummy(qbrt_array *a) {
    if (!a->ops->dummy) {
        void *p = calloc(1, (size_t)a->elsize);
        if (!p)
            abort();
        a->ops->init(p);
        a->ops->dummy = p;
    }
    return a->ops->dummy;
}

static void set_unallocated(qbrt_array *a) {
    for (int d = 0; d < a->ndims; d++) {
        a->lb[d] = 2147483647;
        a->n[d] = 0;
        a->st[d] = 0;
    }
    a->flags &= QBRT_ARR_STR;
    a->data = a->ops ? udt_dummy(a) : dummy_for(a->elsize, a->flags & QBRT_ARR_STR);
}

void qbrt_arr_init(qbrt_array *a, int32_t ndims, int32_t elsize, int32_t is_str) {
    memset(a, 0, sizeof *a);
    a->ndims = ndims;
    a->elsize = elsize;
    a->flags = is_str ? QBRT_ARR_STR : 0;
    set_unallocated(a);
}

void qbrt_arr_init_udt(qbrt_array *a, int32_t ndims, int32_t elsize, qbrt_udt_ops *ops) {
    memset(a, 0, sizeof *a);
    a->ndims = ndims;
    a->elsize = elsize;
    a->ops = ops;
    set_unallocated(a);
}

/* Each value of an array of a TYPE, for its init or free. */
static void each_udt(qbrt_array *a, int64_t count, void (*fn)(void *)) {
    char *p = a->data;
    for (int64_t i = 0; i < count; i++)
        fn(p + i * (int64_t)a->elsize);
}

/* Elements allocated: a zero count does not multiply (see allocate()). */
static int64_t total(const qbrt_array *a) {
    int64_t t = 1;
    for (int d = 0; d < a->ndims; d++)
        if (a->n[d])
            t *= a->n[d];
    return t;
}

static void release(qbrt_array *a) {
    if (!(a->flags & QBRT_ARR_ALLOC))
        return;
    if (a->flags & QBRT_ARR_STR) {
        qbrt_str **s = a->data;
        for (int64_t i = 0, t = total(a); i < t; i++)
            qbrt_str_free(s[i]);
    }
    if (a->ops)
        each_udt(a, total(a), a->ops->free);
    free(a->data);
    set_unallocated(a);
}

/* Sets the bounds and allocates zeroed elements. A count of zero raises
 * error 5 and still allocates (one element, which no subscript reaches),
 * as the generated code does; a negative count is an error 5 that leaves
 * the array unallocated (qb64pe goes on to fail with "Out of memory").
 * With keep, an array of strings takes over its first strings (the lesser of
 * keep_n and the new count, none for a count of zero), and keep has NULL in
 * their place. A string that a FIELD statement bound to a file loses that,
 * as the copy that qb64pe makes has never had it (conformance/arr_preserve_field). */
static void allocate_keeping(qbrt_array *a, const int64_t *bounds, qbrt_str **keep, uint64_t keep_n) {
    uint64_t elems = 1;
    for (int d = 0; d < a->ndims; d++) {
        int64_t lo = bounds[2 * d], n = bounds[2 * d + 1] - lo + 1;
        if (n <= 0) {
            qbrt_error(5);
            if (n < 0)
                return;
            keep_n = 0;
        }
        a->lb[d] = lo;
        a->n[d] = n;
        a->st[d] = (int64_t)elems;
        if (n && elems > UINT64_MAX / (uint64_t)n) {
            qbrt_error(7);
            set_unallocated(a);
            return;
        }
        if (n)
            elems *= (uint64_t)n;
    }
    if (elems > SIZE_MAX / (size_t)a->elsize) {
        qbrt_error(7);
        set_unallocated(a);
        return;
    }
    void *p = calloc((size_t)elems, (size_t)a->elsize);
    if (!p) {
        qbrt_error(7);
        set_unallocated(a);
        return;
    }
    if (a->flags & QBRT_ARR_STR) {
        qbrt_str **s = p;
        for (uint64_t i = 0; i < elems; i++) {
            if (i >= keep_n) {
                s[i] = qbrt_str_new_var();
                continue;
            }
            s[i] = keep[i];
            keep[i] = NULL;
            if (s[i]->field)
                qbrt_field_free(s[i]);
        }
    }
    a->data = p;
    a->flags |= QBRT_ARR_ALLOC;
    if (a->ops)
        each_udt(a, (int64_t)elems, a->ops->init);
}

static void allocate(qbrt_array *a, const int64_t *bounds) {
    allocate_keeping(a, bounds, NULL, 0);
}

void qbrt_arr_dim(qbrt_array *a, int32_t is_static, const int64_t *bounds) {
    if (a->flags & QBRT_ARR_ALLOC) {
        qbrt_error(10);
        return;
    }
    allocate(a, bounds);
    qbrt_mem_lock_renew(a->lock);
    if (is_static && (a->flags & QBRT_ARR_ALLOC))
        a->flags |= QBRT_ARR_STATIC;
}

void qbrt_arr_redim(qbrt_array *a, const int64_t *bounds) {
    if (a->flags & QBRT_ARR_STATIC) {
        qbrt_error(10);
        return;
    }
    release(a);
    allocate(a, bounds);
    qbrt_mem_lock_renew(a->lock);
}

/* REDIM _PRESERVE: the new array takes the first min(old, new) elements of
 * the old one in memory order (the first subscript varies fastest), not by
 * subscript, so they move when a lower dimension changes. An array that is
 * not allocated is simply allocated (conformance/arr_preserve*). Strings are
 * taken over, not copied, so a growing array does not pay for all its text at
 * each step (#795). */
void qbrt_arr_redim_preserve(qbrt_array *a, const int64_t *bounds) {
    if (a->flags & QBRT_ARR_STATIC) {
        qbrt_error(10);
        return;
    }
    if (!(a->flags & QBRT_ARR_ALLOC)) {
        allocate(a, bounds);
        return;
    }
    qbrt_array old = *a;
    uint64_t old_total = 1;
    for (int d = 0; d < old.ndims; d++)
        old_total *= (uint64_t)old.n[d];
    int is_str = (a->flags & QBRT_ARR_STR) != 0;
    set_unallocated(a);
    allocate_keeping(a, bounds, is_str ? old.data : NULL, is_str ? old_total : 0);
    if ((a->flags & QBRT_ARR_ALLOC) && !is_str) {
        uint64_t new_total = 1;
        for (int d = 0; d < a->ndims; d++)
            new_total *= (uint64_t)a->n[d];
        uint64_t copy = old_total < new_total ? old_total : new_total;
        if (copy && a->ops && a->ops->copy) {
            /* a TYPE with strings: the old values are freed below, so each
             * surviving one is copied by the TYPE's own copy (#575) */
            char *dst = a->data, *src = old.data;
            for (uint64_t i = 0; i < copy; i++)
                a->ops->copy(dst + i * (uint64_t)a->elsize, src + i * (uint64_t)a->elsize);
        } else if (copy) {
            memcpy(a->data, old.data, (size_t)copy * (size_t)a->elsize);
        }
    }
    release(&old);
}

void qbrt_arr_erase(qbrt_array *a) {
    if (!(a->flags & QBRT_ARR_ALLOC))
        return;
    if (!(a->flags & QBRT_ARR_STATIC)) {
        release(a);
        return;
    }
    int64_t t = total(a);
    if (a->ops) {
        each_udt(a, t, a->ops->free);
        each_udt(a, t, a->ops->init);
    } else if (a->flags & QBRT_ARR_STR) {
        qbrt_str **s = a->data;
        for (int64_t i = 0; i < t; i++)
            s[i]->len = 0;
    } else {
        memset(a->data, 0, (size_t)t * (size_t)a->elsize);
    }
}

void qbrt_arr_free(qbrt_array *a) {
    a->flags &= ~QBRT_ARR_STATIC;
    release(a);
    qbrt_mem_lock_free(a->lock);
    a->lock = NULL;
}

int64_t qbrt_arr_bytes(const qbrt_array *a) {
    return (a->flags & QBRT_ARR_ALLOC) ? total(a) * a->elsize : 0;
}

qbrt_mem qbrt_arr_mem(qbrt_array *a, int64_t first, int64_t first2, int64_t type) {
    if (!a->lock)
        a->lock = qbrt_mem_lock_new(QBRT_MEM_LOCK_ARRAY);
    int64_t size = (a->flags & QBRT_ARR_ALLOC) ? (total(a) - first2) * a->elsize : 0;
    return qbrt_mem_of((char *)a->data + first * a->elsize, size, type | QBRT_MEMT_ARRAY, a->elsize, a->lock);
}

static int bound_dim(qbrt_array *a, int32_t dim) {
    if (dim < 1 || dim > a->ndims || !(a->flags & QBRT_ARR_ALLOC)) {
        qbrt_error(9);
        return -1;
    }
    return dim - 1;
}

int64_t qbrt_lbound(qbrt_array *a, int32_t dim) {
    int d = bound_dim(a, dim);
    return d < 0 ? 0 : a->lb[d];
}

int64_t qbrt_ubound(qbrt_array *a, int32_t dim) {
    int d = bound_dim(a, dim);
    return d < 0 ? 0 : a->lb[d] + a->n[d] - 1;
}
#endif
