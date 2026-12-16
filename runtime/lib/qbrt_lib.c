/* The DECLARE LIBRARY shims (qbrt_lib.h). */
#include "../core/qbrt.h"

#include <stdio.h>

/* ---- curl_qb64 --------------------------------------------------------------------- */

static void no_network(const char *fn) {
    char msg[128];
    snprintf(msg, sizeof msg, "curl_qb64 %s (no network on this backend)", fn);
    qbrt_unimplemented(msg);
}

int64_t qbrt_lib_curl_easy_init(void) { return 0; }
int64_t qbrt_lib_curl_multi_init(void) { return 0; }

void qbrt_lib_curl_easy_cleanup(int64_t easy) {
    (void)easy;
    no_network("curl_easy_cleanup");
}

void qbrt_lib_curl_multi_perform(int64_t multi, int32_t *running) {
    (void)multi;
    (void)running;
    no_network("curl_multi_perform");
}

void qbrt_lib_curl_multi_remove_handle(int64_t multi, int64_t easy) {
    (void)multi;
    (void)easy;
    no_network("curl_multi_remove_handle");
}

int32_t qbrt_lib_qb64_curl_response_code(int64_t easy) {
    (void)easy;
    no_network("qb64_curl_response_code");
    return 0;
}

int32_t qbrt_lib_qb64_resp_body_length(void) {
    no_network("qb64_resp_body_length");
    return 0;
}

int32_t qbrt_lib_qb64_resp_hdrs_length(void) {
    no_network("qb64_resp_hdrs_length");
    return 0;
}

void qbrt_lib_qb64_get_body(qbrt_str *buf, int32_t maxlen) {
    (void)buf;
    (void)maxlen;
    no_network("qb64_get_body");
}

void qbrt_lib_qb64_get_hdrs(qbrt_str *buf, int32_t maxlen) {
    (void)buf;
    (void)maxlen;
    no_network("qb64_get_hdrs");
}

int32_t qbrt_lib_qb64_curl_last_curlcode(int64_t multi) {
    (void)multi;
    no_network("qb64_curl_last_curlcode");
    return 0;
}

void qbrt_lib_qb64_curl_error_str(int32_t code, qbrt_str *buf, int32_t maxlen) {
    (void)code;
    (void)buf;
    (void)maxlen;
    no_network("qb64_curl_error_str");
}

int32_t qbrt_lib_qb64_http_post(int64_t easy, int64_t multi, qbrt_str *url, int32_t url_len, qbrt_str *key,
                                int32_t key_len, qbrt_str *body, int32_t body_len) {
    (void)easy;
    (void)multi;
    (void)url;
    (void)url_len;
    (void)key;
    (void)key_len;
    (void)body;
    (void)body_len;
    no_network("qb64_http_post");
    return 0;
}

int32_t qbrt_lib_qb64_http_get(int64_t easy, int64_t multi, qbrt_str *url, int32_t url_len, qbrt_str *key,
                               int32_t key_len) {
    (void)easy;
    (void)multi;
    (void)url;
    (void)url_len;
    (void)key;
    (void)key_len;
    no_network("qb64_http_get");
    return 0;
}

void qbrt_lib_qb64_http_cleanup_slist(void) { no_network("qb64_http_cleanup_slist"); }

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
