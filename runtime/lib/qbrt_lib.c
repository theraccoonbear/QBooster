/* The DECLARE LIBRARY shims (qbrt_lib.h); curl_qb64 is in qbrt_lib_curl.c. */
#include "../core/qbrt.h"
#include "../platform.h"

/* ---- declare_library_shim ---------------------------------------------------------- */

static int32_t dls_tick_count;

int32_t qbrt_lib_dls_add(int32_t a, int32_t b) { return (int32_t)((uint32_t)a + (uint32_t)b); }

void qbrt_lib_dls_bump(int32_t *n) { *n += 1; }

void qbrt_lib_dls_fill(qbrt_str *buf, int32_t n) {
    for (int32_t i = 0; i < n && i < buf->len; i++)
        buf->chr[i] = (char)('a' + i % 26);
}

int64_t qbrt_lib_dls_scale(int64_t v, double f) { return (int64_t)((double)v * f); }

int64_t qbrt_lib_dls_handle(void) { return 4096; }

float qbrt_lib_dls_half(float x) { return x / 2; }

void qbrt_lib_dls_negate(int16_t *v) { *v = (int16_t)-*v; }

void qbrt_lib_dls_tick(void) { dls_tick_count++; }

int32_t qbrt_lib_dls_ticks(void) { return dls_tick_count; }

/* ---- unnamed DECLARE LIBRARY blocks (ADR-1592) ------------------------------------- */

int32_t qbrt_lib_getpid(void) { return (int32_t)qbrt_plat_getpid(); }

/* libqb.cpp's set_foreground_window and qbx.cpp's logical_drives do their work
 * on Windows only; elsewhere they do nothing and return 0 */
void qbrt_lib_set_foreground_window(int64_t hwnd) { (void)hwnd; }

int32_t qbrt_lib_logical_drives(void) { return 0; }
