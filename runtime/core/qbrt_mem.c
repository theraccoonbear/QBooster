/* _MEM blocks (docs/adr/1015-mem.md).
 *
 * Port of QB64-PE 4.5.0 libqb/src/memblock.cpp: the lock pool, func__mem,
 * func__mem_at_offset, func__memnew, sub__memfree, func__memexists,
 * func__memget, sub__memfill and sub__memcopy, with the error numbers and
 * the order of the checks as libqb has them (conformance/pending/mem_*.bas).
 * The check the generated code of qb64pe runs for the _MEMGET and _MEMPUT
 * statements is the one of func__memget, so both share qbrt_mem_ptr.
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

#include <stdlib.h>
#include <string.h>

#define INVALID_LOCK_ID 1073741821
#define LOCK_CHUNK 256

static int64_t lock_id = 1073741823; /* never 0 or 1 */
static qbrt_mem_lock *lock_chunk;
static int32_t lock_next = LOCK_CHUNK;
static qbrt_mem_lock **lock_freed;
static int32_t lock_freed_n, lock_freed_cap;
static qbrt_mem_lock *main_lock;

qbrt_mem_lock *qbrt_mem_lock_new(int32_t type) {
    qbrt_mem_lock *l;
    if (lock_freed_n) {
        l = lock_freed[--lock_freed_n];
    } else {
        if (lock_next == LOCK_CHUNK) {
            /* chunks are never freed: a block may still point into one */
            lock_chunk = malloc(sizeof(qbrt_mem_lock) * LOCK_CHUNK);
            if (!lock_chunk) {
                lock_next = LOCK_CHUNK;
                qbrt_error(7);
                return NULL;
            }
            lock_next = 0;
        }
        l = &lock_chunk[lock_next++];
    }
    l->id = ++lock_id;
    l->type = type;
    l->data = NULL;
    return l;
}

void qbrt_mem_lock_free(qbrt_mem_lock *l) {
    if (!l)
        return;
    l->id = 0; /* invalidate */
    if (l->type == QBRT_MEM_LOCK_MALLOC)
        free(l->data);
    l->data = NULL;
    if (lock_freed_n == lock_freed_cap) {
        int32_t cap = lock_freed_cap ? lock_freed_cap * 2 : 64;
        qbrt_mem_lock **t = realloc(lock_freed, sizeof *t * (size_t)cap);
        if (!t)
            return; /* the lock is not reused */
        lock_freed = t;
        lock_freed_cap = cap;
    }
    lock_freed[lock_freed_n++] = l;
}

void qbrt_mem_lock_renew(qbrt_mem_lock *l) {
    if (l)
        l->id = ++lock_id;
}

qbrt_mem_lock *qbrt_mem_main_lock(void) {
    if (!main_lock)
        main_lock = qbrt_mem_lock_new(QBRT_MEM_LOCK_SUBFUNC);
    return main_lock;
}

qbrt_mem qbrt_mem_of(void *p, int64_t size, int64_t type, int64_t elementsize, qbrt_mem_lock *l) {
    qbrt_mem b;
    memset(&b, 0, sizeof b);
    b.lock = l;
    b.lock_id = l ? l->id : 0;
    b.offset = (int64_t)(uintptr_t)p;
    b.size = size;
    b.type = type;
    b.elementsize = elementsize;
    b.image = -1;
    return b;
}

qbrt_mem qbrt_mem_from(void *base, int64_t bytes, int64_t skip, int64_t skip2, int64_t type, int64_t elementsize,
                       qbrt_mem_lock *l) {
    qbrt_mem m = qbrt_mem_of(base, bytes - skip2, type, elementsize, l);
    m.offset += skip;
    return m;
}

qbrt_mem qbrt_mem_at(int64_t offset, int64_t bytes) {
    qbrt_mem b;
    memset(&b, 0, sizeof b);
    qbrt_mem_lock *l = qbrt_mem_lock_new(QBRT_MEM_LOCK_NOSECURITY);
    b.lock = l;
    b.lock_id = l ? l->id : 0;
    b.offset = offset;
    b.size = bytes;
    b.type = QBRT_MEMT_NEW;
    b.elementsize = 1;
    b.image = -1;
    if (bytes < 0 || qbrt_new_error) {
        b.type = 0;
        b.size = 0;
        b.offset = 0;
        if (bytes < 0)
            qbrt_error(301);
    }
    return b;
}

qbrt_mem qbrt_memnew(int64_t bytes) {
    qbrt_mem b;
    memset(&b, 0, sizeof b);
    qbrt_mem_lock *l = qbrt_mem_lock_new(QBRT_MEM_LOCK_NOSECURITY);
    b.lock = l;
    b.lock_id = l ? l->id : 0;
    b.type = QBRT_MEMT_NEW;
    b.elementsize = 1;
    b.image = -1;
    if (qbrt_new_error || !l) {
        b.type = 0;
        return b;
    }
    if (bytes < 0) {
        /* still a block, but an invalid one */
        qbrt_error(5);
    } else if (!bytes) {
        b.offset = 1; /* non-zero: success. libqb leaves the lock's type as it
                         was, so freeing a reused one frees a stale pointer;
                         here it stays a block nobody frees. */
    } else {
        void *p = malloc((size_t)bytes);
        if (p) {
            b.offset = (int64_t)(uintptr_t)p;
            b.size = bytes;
            l->type = QBRT_MEM_LOCK_MALLOC;
            l->data = p;
        }
    }
    return b;
}

void qbrt_memfree(qbrt_mem *m) {
    if (!m->lock) {
        qbrt_error(309);
        return;
    }
    if (m->lock->id != m->lock_id) {
        qbrt_error(307);
        return;
    }
    if (m->lock->type == QBRT_MEM_LOCK_NOSECURITY || m->lock->type == QBRT_MEM_LOCK_MALLOC)
        qbrt_mem_lock_free(m->lock);
    /* images, arrays and scope locks end with their owners; the caller's
     * copy is invalidated so that the free is not mistaken for a failure */
    m->lock_id = INVALID_LOCK_ID;
}

int32_t qbrt_memexists(const qbrt_mem *m) {
    if (!m->lock)
        return 0;
    return m->lock->id == m->lock_id ? -1 : 0;
}

void *qbrt_mem_ptr(const qbrt_mem *m, int64_t off, int64_t bytes) {
    if (!m->lock) {
        qbrt_error(309);
        return NULL;
    }
    if (m->lock->id != m->lock_id) {
        qbrt_error(308);
        return NULL;
    }
    if (off < m->offset || off + bytes > m->offset + m->size) {
        qbrt_error(300);
        return NULL;
    }
    return (void *)(uintptr_t)off;
}

static uint8_t fail_buffer[32];

void *qbrt_memget(const qbrt_mem *m, int64_t off, int64_t bytes) {
    void *p = qbrt_mem_ptr(m, off, bytes);
    if (p)
        return p;
    memset(fail_buffer, 0, sizeof fail_buffer);
    return fail_buffer;
}

/* The bytes a program sees through a block (docs/adr/1431-*.md). On qb64pe,
 * always little-endian, they are the memory's. On a big-endian host a block
 * over numbers (a variable, an array, an element of a TYPE's array, a 32-bit
 * image: its element size 2, 4 or 8) shows each number's little-endian
 * bytes, so byte k of the block is byte k of qb64pe's; so does a _MEMNEW
 * block, whose numbers _MEMPUT writes little-endian. A block over a TYPE value
 * or from _MEM(offset, size) shows the memory as it is, since the layout of
 * what it covers is not known, and so does a text image's block (element size
 * 2), whose cells are a character byte and an attribute byte. Values are read
 * and written through those bytes: little-endian where the block shows numbers
 * so, native elsewhere. */
#if QBRT_BIG_ENDIAN
static int le_view(const qbrt_mem *m) {
    return !(m->type & 32768) && !(m->lock && m->lock->type == QBRT_MEM_LOCK_NOSECURITY);
}

/* the number size the block's bytes reverse in, 1 for none */
static int64_t view_width(const qbrt_mem *m) {
    int64_t e = m->elementsize;
    /* a text image's cells are byte pairs (character, attribute) in memory order */
    if ((m->type & QBRT_MEMT_STRING) || ((m->type & QBRT_MEMT_PIXELS) && e == 2))
        return 1;
    return e == 2 || e == 4 || e == 8 ? e : 1;
}

/* the memory of the block's byte at off (in range) */
static uint8_t *view_byte(const qbrt_mem *m, int64_t off, int64_t e) {
    int64_t rel = off - m->offset;
    if (e > 1)
        rel = rel - rel % e + (e - 1 - rel % e);
    return (uint8_t *)(uintptr_t)(m->offset + rel);
}

static void view_read(const qbrt_mem *m, int64_t off, uint8_t *buf, int64_t n) {
    int64_t e = view_width(m);
    if (!le_view(m) || e == 1) {
        memcpy(buf, (const void *)(uintptr_t)off, (size_t)n);
        return;
    }
    for (int64_t i = 0; i < n; i++)
        buf[i] = *view_byte(m, off + i, e);
}

static void view_write(const qbrt_mem *m, int64_t off, const uint8_t *buf, int64_t n) {
    int64_t e = view_width(m);
    if (!le_view(m) || e == 1) {
        memcpy((void *)(uintptr_t)off, buf, (size_t)n);
        return;
    }
    for (int64_t i = 0; i < n; i++)
        *view_byte(m, off + i, e) = buf[i];
}

/* n bytes of numbers w bytes wide (0: not numbers) between the block at off and v */
static void view_get(const qbrt_mem *m, int64_t off, void *v, int64_t n, int32_t w) {
    uint8_t small[32], *t = n <= (int64_t)sizeof small ? small : malloc((size_t)n);
    if (!t)
        abort();
    view_read(m, off, t, n);
    qbrt_le_copy(v, t, n, le_view(m) && w > 1 && n % w == 0 ? w : 1);
    if (t != small)
        free(t);
}

static void view_put(const qbrt_mem *m, int64_t off, const void *v, int64_t n, int32_t w) {
    uint8_t small[32], *t = n <= (int64_t)sizeof small ? small : malloc((size_t)n);
    if (!t)
        abort();
    qbrt_le_copy(t, v, n, le_view(m) && w > 1 && n % w == 0 ? w : 1);
    view_write(m, off, t, n);
    if (t != small)
        free(t);
}
#endif

void qbrt_memget_to(const qbrt_mem *m, int64_t off, void *dst, int64_t n, int32_t w) {
    const void *p = qbrt_mem_ptr(m, off, n);
    if (!p)
        return;
#if QBRT_BIG_ENDIAN
    view_get(m, off, dst, n, w);
#else
    (void)w;
    memcpy(dst, p, (size_t)n);
#endif
}

void qbrt_memput_from(const qbrt_mem *m, int64_t off, const void *src, int64_t n, int32_t w) {
    void *p = qbrt_mem_ptr(m, off, n);
    if (!p)
        return;
#if QBRT_BIG_ENDIAN
    view_put(m, off, src, n, w);
#else
    (void)w;
    memcpy(p, src, (size_t)n);
#endif
}

#if QBRT_BIG_ENDIAN
#define MEMGET(name, T)                                         \
    T qbrt_memget_##name(const qbrt_mem *m, int64_t off) {      \
        T v = 0;                                                \
        if (qbrt_mem_ptr(m, off, (int64_t)sizeof v))            \
            view_get(m, off, &v, (int64_t)sizeof v, (int32_t)sizeof v); \
        return v;                                               \
    }
#else
#define MEMGET(name, T)                                         \
    T qbrt_memget_##name(const qbrt_mem *m, int64_t off) {      \
        T v;                                                    \
        memcpy(&v, qbrt_memget(m, off, (int64_t)sizeof v), sizeof v); \
        return v;                                               \
    }
#endif
MEMGET(i8, int8_t)
MEMGET(u8, uint8_t)
MEMGET(i16, int16_t)
MEMGET(u16, uint16_t)
MEMGET(i32, int32_t)
MEMGET(u32, uint32_t)
MEMGET(i64, int64_t)
MEMGET(u64, uint64_t)
MEMGET(f32, float)
MEMGET(f64, double)

static void fill_nochecks(int64_t doff, int64_t dbytes, const uint8_t *src, int64_t sbytes) {
    uint8_t *d = (uint8_t *)(uintptr_t)doff;
    if (sbytes == 1) {
        memset(d, *src, (size_t)dbytes);
        return;
    }
    int64_t si = 0;
    while (dbytes--) {
        *d++ = src[si++];
        if (si >= sbytes)
            si = 0;
    }
}

void qbrt_memfill(const qbrt_mem *m, int64_t doff, int64_t dbytes, const void *src, int64_t sbytes, int32_t w) {
    if (!m->lock) {
        qbrt_error(309);
        return;
    }
    if (m->lock->id != m->lock_id) {
        qbrt_error(308);
        return;
    }
    if (dbytes < 0 || sbytes == 0) {
        qbrt_error(301);
        return;
    }
    if (doff < m->offset || doff + dbytes > m->offset + m->size) {
        qbrt_error(300);
        return;
    }
#if QBRT_BIG_ENDIAN
    if (le_view(m)) {
        uint8_t *pat = malloc((size_t)sbytes);
        if (!pat)
            abort();
        qbrt_le_copy(pat, src, sbytes, w > 1 && sbytes % w == 0 ? w : 1);
        int64_t e = view_width(m);
        for (int64_t i = 0; i < dbytes; i++)
            *view_byte(m, doff + i, e) = pat[i % sbytes];
        free(pat);
        return;
    }
#else
    (void)w;
#endif
    fill_nochecks(doff, dbytes, src, sbytes);
}

void qbrt_memcopy(const qbrt_mem *s, int64_t soff, int64_t bytes, const qbrt_mem *d, int64_t doff) {
    if (!s->lock || !d->lock) {
        qbrt_error(!s->lock && !d->lock ? 312 : !s->lock ? 310 : 311);
        return;
    }
    int s_freed = s->lock->id != s->lock_id, d_freed = d->lock->id != d->lock_id;
    int s_range = soff < s->offset || soff + bytes > s->offset + s->size;
    int d_range = doff < d->offset || doff + bytes > d->offset + d->size;
    if (bytes < 0 || s_range || d_range || s_freed || d_freed) {
        if (s_freed && d_freed)
            qbrt_error(313);
        else if (s_freed)
            qbrt_error(305);
        else if (d_freed)
            qbrt_error(306);
        else if (bytes < 0)
            qbrt_error(301);
        else if (s_range)
            qbrt_error(d_range ? 304 : 302);
        else
            qbrt_error(303);
        return;
    }
#if QBRT_BIG_ENDIAN
    if ((le_view(s) && view_width(s) > 1) || (le_view(d) && view_width(d) > 1)) {
        uint8_t *t = malloc(bytes ? (size_t)bytes : 1);
        if (!t)
            abort();
        view_read(s, soff, t, bytes);
        view_write(d, doff, t, bytes);
        free(t);
        return;
    }
#endif
    memmove((void *)(uintptr_t)doff, (const void *)(uintptr_t)soff, (size_t)bytes);
}

/* A _MEM variable of generated code: zero, which is not a block (error 309). */
void qbrt_mem_init(void *p) {
    memset(p, 0, sizeof(qbrt_mem));
}

void qbrt_mem_free(void *p) {
    (void)p;
}

qbrt_udt_ops qbrt_mem_ops = {qbrt_mem_init, qbrt_mem_free, NULL, NULL, NULL};
