/*
 * qbrt_mem.h - _MEM blocks: the _MEM type, its locks and the _MEMNEW,
 * _MEMFREE, _MEMEXISTS, _MEMGET, _MEMPUT, _MEMFILL and _MEMCOPY calls
 * (docs/adr/1015-mem.md). Ported from QB64-PE 4.5.0 libqb/src/memblock.cpp
 * and libqb/include/memblock.h.
 *
 * A block is a region of memory (offset, size) tied to a lock. The lock is
 * what makes a stale block detectable: it carries an id, and a block whose
 * lock_id differs from its lock's id has been freed (error 308). Frees,
 * the end of a SUB or FUNCTION, REDIM and _FREEIMAGE change the id.
 *
 * The struct is what a `_MEM` variable is in generated code; its field order
 * is libqb's mem_block, and OFFSET, SIZE, TYPE, ELEMENTSIZE, IMAGE and SOUND
 * are the members of the same names.
 */
#ifndef QBRT_MEM_H
#define QBRT_MEM_H

#include <stdint.h>

/* mem_lock.type */
#define QBRT_MEM_LOCK_NOSECURITY 0
#define QBRT_MEM_LOCK_MALLOC 1
#define QBRT_MEM_LOCK_IMAGE 2
#define QBRT_MEM_LOCK_SUBFUNC 3
#define QBRT_MEM_LOCK_ARRAY 4
#define QBRT_MEM_LOCK_SOUND 5

typedef struct qbrt_mem_lock {
    int64_t id;
    int32_t type;
    void *data; /* malloc'ed blocks: freed with the lock */
} qbrt_mem_lock;

typedef struct qbrt_mem {
    int64_t offset;
    int64_t size;
    int64_t lock_id;
    qbrt_mem_lock *lock; /* NULL: the block was never assigned (error 309) */
    int64_t type;        /* the TYPE field: element type bits (see below) */
    int64_t elementsize;
    int32_t image;
    int32_t sound;
} qbrt_mem;

/* TYPE field bits of func__mem's callers: the element size in bytes, plus
 * 128 integer, 256 float, 512 string, 1024 unsigned, 2048 pixels,
 * 8192 _OFFSET, 16384 _MEMNEW, 32768 TYPE, 65536 array. */
#define QBRT_MEMT_INT 128
#define QBRT_MEMT_FLOAT 256
#define QBRT_MEMT_STRING 512
#define QBRT_MEMT_UNSIGNED 1024
#define QBRT_MEMT_PIXELS 2048
#define QBRT_MEMT_OFFSET 8192
#define QBRT_MEMT_NEW 16384
#define QBRT_MEMT_ARRAY 65536

/* new_mem_lock + type, free_mem_lock. A freed lock is reused with a new id. */
qbrt_mem_lock *qbrt_mem_lock_new(int32_t type);
void qbrt_mem_lock_free(qbrt_mem_lock *lock);
/* Gives the lock a new id: blocks made before it are freed (REDIM). */
void qbrt_mem_lock_renew(qbrt_mem_lock *lock);
/* The lock of the module-level code (sf_mem_lock there); never freed. */
qbrt_mem_lock *qbrt_mem_main_lock(void);

/* func__mem: _MEM(variable) and _MEM(array) over memory of the program. */
qbrt_mem qbrt_mem_of(void *p, int64_t size, int64_t type, int64_t elementsize, qbrt_mem_lock *lock);
/* _MEM of an element of a TYPE value, as func__mem((ptrszint)(base + skip),
 * bytes - skip2, ...) in the code qb64pe generates: the variable or array
 * holding it, from the element on. qb64pe writes the element's byte offset
 * twice, so the caller passes it as skip and skip2 and its subscripts run twice
 * (conformance/mem_type_element, mem_type_element_subscripts). */
qbrt_mem qbrt_mem_from(void *base, int64_t bytes, int64_t skip, int64_t skip2, int64_t type, int64_t elementsize,
                       qbrt_mem_lock *lock);
/* func__mem_at_offset: _MEM(offset, bytes). Error 301 for a negative size. */
qbrt_mem qbrt_mem_at(int64_t offset, int64_t bytes);
/* func__memnew. A negative size raises error 5 and gives an invalid block. */
qbrt_mem qbrt_memnew(int64_t bytes);
/* sub__memfree: error 309 (never assigned) or 307 (already freed). */
void qbrt_memfree(qbrt_mem *m);
/* func__memexists: -1 or 0. */
int32_t qbrt_memexists(const qbrt_mem *m);

/* The checks of _MEMGET and _MEMPUT: a pointer to bytes bytes at off, or NULL
 * after error 309 (never assigned), 308 (freed) or 300 (out of range). */
void *qbrt_mem_ptr(const qbrt_mem *m, int64_t off, int64_t bytes);
/* func__memget: as qbrt_mem_ptr, but a zeroed buffer of 32 bytes on failure. */
void *qbrt_memget(const qbrt_mem *m, int64_t off, int64_t bytes);
/* _MEMGET m, off, var and _MEMPUT m, off, value: n bytes of numbers w bytes
 * wide (1 for STRING * n, 0 for a TYPE value). The bytes are the memory's on
 * a little-endian host; on a big-endian one see qbrt_mem.c (view_get). */
void qbrt_memget_to(const qbrt_mem *m, int64_t off, void *dst, int64_t n, int32_t w);
void qbrt_memput_from(const qbrt_mem *m, int64_t off, const void *src, int64_t n, int32_t w);
/* _MEMGET(m, off, type) */
int8_t qbrt_memget_i8(const qbrt_mem *m, int64_t off);
uint8_t qbrt_memget_u8(const qbrt_mem *m, int64_t off);
int16_t qbrt_memget_i16(const qbrt_mem *m, int64_t off);
uint16_t qbrt_memget_u16(const qbrt_mem *m, int64_t off);
int32_t qbrt_memget_i32(const qbrt_mem *m, int64_t off);
uint32_t qbrt_memget_u32(const qbrt_mem *m, int64_t off);
int64_t qbrt_memget_i64(const qbrt_mem *m, int64_t off);
uint64_t qbrt_memget_u64(const qbrt_mem *m, int64_t off);
float qbrt_memget_f32(const qbrt_mem *m, int64_t off);
double qbrt_memget_f64(const qbrt_mem *m, int64_t off);

/* sub__memfill: the source pattern (sbytes bytes, numbers w bytes wide as for
 * qbrt_memput_from) repeated over dbytes bytes at doff. Errors 309, 308, 301
 * (negative size or empty pattern), 300. */
void qbrt_memfill(const qbrt_mem *m, int64_t doff, int64_t dbytes, const void *src, int64_t sbytes, int32_t w);
/* sub__memcopy (memmove): errors 310 to 313, 301 to 306. */
void qbrt_memcopy(const qbrt_mem *s, int64_t soff, int64_t bytes, const qbrt_mem *d, int64_t doff);

/* The TYPE _MEM in generated code: its _init, _free and _ops, as for a TYPE. */
void qbrt_mem_init(void *value);
void qbrt_mem_free(void *value);
extern struct qbrt_udt_ops qbrt_mem_ops;

#endif
