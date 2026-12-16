/* The C library of conformance/declare_library.bas, for qb64pe. qbooster maps
 * DECLARE LIBRARY "declare_library_shim" to runtime/lib/qbrt_lib.c, which
 * must do what these functions do. */
#include <stdint.h>

static int32_t dls_tick_count = 0;

static inline int32_t dls_add(int32_t a, int32_t b) { return a + b; }
static inline void dls_bump(int32_t *n) { *n += 1; }
static inline void dls_fill(char *buf, int32_t n) {
    for (int32_t i = 0; i < n; i++)
        buf[i] = (char)('a' + i % 26);
}
static inline int64_t dls_scale(int64_t v, double f) { return (int64_t)((double)v * f); }
static inline intptr_t dls_handle(void) { return 4096; }
static inline float dls_half(float x) { return x / 2; }
static inline void dls_negate(int16_t *v) { *v = (int16_t)-*v; }
static inline void dls_tick(void) { dls_tick_count++; }
static inline int32_t dls_ticks(void) { return dls_tick_count; }
