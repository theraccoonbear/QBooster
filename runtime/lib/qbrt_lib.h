/*
 * qbrt_lib.h - the C libraries a program may name in DECLARE LIBRARY.
 *
 * qbooster accepts a DECLARE LIBRARY block only for a library listed in
 * compiler/src/libshim.c and calls qbrt_lib_<C name> for each SUB and
 * FUNCTION in it. A BYVAL parameter is passed as a value, any other number
 * as a pointer to the variable (or to a converted copy), a STRING as the
 * string itself, whose bytes the function may overwrite without changing
 * its length.
 */
#ifndef QBRT_LIB_H
#define QBRT_LIB_H

#include <stdint.h>

struct qbrt_str;

/* curl_qb64 (SSS's src/sys/curl_qb64.h; qbrt_lib_curl.c, ADR-1059): libcurl's
 * results over platform.h's HTTP calls. In a build without HTTP (the
 * default) curl_easy_init and curl_multi_init return 0, which SSS takes as
 * no network, and the other functions fail fast. */
int64_t qbrt_lib_curl_easy_init(void);
void qbrt_lib_curl_easy_cleanup(int64_t easy);
int64_t qbrt_lib_curl_multi_init(void);
void qbrt_lib_curl_multi_perform(int64_t multi, int32_t *running);
void qbrt_lib_curl_multi_remove_handle(int64_t multi, int64_t easy);
int32_t qbrt_lib_qb64_curl_response_code(int64_t easy);
int32_t qbrt_lib_qb64_resp_body_length(void);
int32_t qbrt_lib_qb64_resp_hdrs_length(void);
void qbrt_lib_qb64_get_body(struct qbrt_str *buf, int32_t maxlen);
void qbrt_lib_qb64_get_hdrs(struct qbrt_str *buf, int32_t maxlen);
int32_t qbrt_lib_qb64_curl_last_curlcode(int64_t multi);
void qbrt_lib_qb64_curl_error_str(int32_t code, struct qbrt_str *buf, int32_t maxlen);
int32_t qbrt_lib_qb64_http_post(int64_t easy, int64_t multi, struct qbrt_str *url, int32_t url_len,
                                struct qbrt_str *key, int32_t key_len, struct qbrt_str *body, int32_t body_len);
int32_t qbrt_lib_qb64_http_get(int64_t easy, int64_t multi, struct qbrt_str *url, int32_t url_len,
                               struct qbrt_str *key, int32_t key_len);
void qbrt_lib_qb64_http_cleanup_slist(void);

/* declare_library_shim (conformance/declare_library_shim.h, the C library of
 * conformance/declare_library.bas) */
int32_t qbrt_lib_dls_add(int32_t a, int32_t b);
void qbrt_lib_dls_bump(int32_t *n);
void qbrt_lib_dls_fill(struct qbrt_str *buf, int32_t n);
int64_t qbrt_lib_dls_scale(int64_t v, double f);
int64_t qbrt_lib_dls_handle(void);
float qbrt_lib_dls_half(float x);
void qbrt_lib_dls_negate(int16_t *v);
void qbrt_lib_dls_tick(void);
int32_t qbrt_lib_dls_ticks(void);

/* The functions an unnamed DECLARE LIBRARY block may declare (ADR-1592):
 * libqb's getpid (through qbrt_plat_getpid) and two no-ops that qb64pe's IDE
 * calls on Windows. */
int32_t qbrt_lib_getpid(void);
void qbrt_lib_set_foreground_window(int64_t hwnd);
int32_t qbrt_lib_logical_drives(void);

#endif
