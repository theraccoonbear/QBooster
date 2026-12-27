/*
 * The curl_qb64 library of SSS (src/sys/curl_qb64.h at sss.ref): the libcurl
 * calls it declares and its qb64_* helpers, over the HTTP calls of
 * platform.h (docs/adr/1059-*.md).
 *
 * Handles, return values, the request each helper configures (headers,
 * timeouts, FAILONERROR; no redirects are followed, see qb64_http_get) and the shared response buffers with
 * their size limits are those of curl_qb64.h and libcurl. Easy options persist
 * on a handle between setups, as in libcurl. Each easy handle keeps its own
 * copy of the URL, body and header lines, where curl_qb64.h keeps one shared
 * copy, so qb64_http_cleanup_slist has nothing to free.
 *
 * Without HTTP in the build (the default; qbrt_plat_http_available() is 0),
 * curl_easy_init and curl_multi_init return 0, which SSS takes as no network,
 * and every other function fails fast (ADR-1048).
 */
#include "../core/qbrt.h"
#include "../platform.h"
#include "qbrt_lib.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* libcurl's CURLcode and CURLMcode values used here */
enum { CURLE_FAILED_INIT = 2, CURLM_OK = 0, CURLM_BAD_HANDLE = 1, CURLM_BAD_EASY_HANDLE = 2, CURLM_ADDED_ALREADY = 7 };

/* curl_qb64.h's limits */
enum {
    QBC_BODY_MAX = 32768,
    QBC_HDR_MAX = 8192,
    QBC_POST_MAX = 131072,
    QBC_URL_MAX = 2048,
    QBC_KEY_MAX = 1024
};

static char qbc_body[QBC_BODY_MAX];
static int qbc_body_len;
static char qbc_hdrs[QBC_HDR_MAX];
static int qbc_hdrs_len;

/* qbc_write_body and qbc_write_hdrs: a piece that does not fit is dropped whole */
static void capture_body(void *ctx, const char *data, size_t n) {
    (void)ctx;
    if (qbc_body_len + (int)n < QBC_BODY_MAX - 1) {
        memcpy(qbc_body + qbc_body_len, data, n);
        qbc_body_len += (int)n;
        qbc_body[qbc_body_len] = '\0';
    }
}

static void capture_hdrs(void *ctx, const char *data, size_t n) {
    (void)ctx;
    if (qbc_hdrs_len + (int)n < QBC_HDR_MAX - 1) {
        memcpy(qbc_hdrs + qbc_hdrs_len, data, n);
        qbc_hdrs_len += (int)n;
        qbc_hdrs[qbc_hdrs_len] = '\0';
    }
}

static void reset_capture(void) {
    qbc_body_len = 0;
    qbc_body[0] = '\0';
    qbc_hdrs_len = 0;
    qbc_hdrs[0] = '\0';
}

/* ---- handles ----------------------------------------------------------------------- */

/* Handles are table indexes in two ranges, so neither is 0 and one kind is
 * never taken for the other. */
#define EASY_BASE 0x100000
#define MULTI_BASE 0x200000
#define TABLE_MAX 0x100000

typedef struct multi multi;

typedef struct easy {
    multi *in;       /* the multi handle it was added to, or NULL */
    struct easy *next; /* in that multi's list */
    int plat;        /* platform request, -1 = not started */
    int done;
    int result;
    long status;     /* CURLINFO_RESPONSE_CODE */
    long msg_seq;    /* > 0: a CURLMSG_DONE waits in the multi handle */
    /* options, kept between setups as libcurl keeps them */
    char *url;
    char *post;
    size_t post_len;
    char *header_text[4];
    int n_headers;
    long timeout_s;
    int follow;
    int fail_on_error;
    const char *header_ptr[4];
    qbrt_http_request req;
} easy;

struct multi {
    easy *first;
    long next_seq;
};

static void **easies;
static int n_easies;
static void **multis;
static int n_multis;

static int64_t table_add(void ***table, int *n, void *item, int64_t base) {
    int i;
    for (i = 0; i < *n && (*table)[i]; i++)
        ;
    if (i == *n) {
        if (*n >= TABLE_MAX)
            return 0;
        void **grown = realloc(*table, (size_t)(*n + 1) * sizeof *grown);
        if (!grown)
            return 0;
        *table = grown;
        grown[(*n)++] = NULL;
    }
    (*table)[i] = item;
    return base + i;
}

static easy *get_easy(int64_t h) {
    if (h < EASY_BASE || h >= EASY_BASE + n_easies)
        return NULL;
    return easies[h - EASY_BASE];
}

static multi *get_multi(int64_t h) {
    if (h < MULTI_BASE || h >= MULTI_BASE + n_multis)
        return NULL;
    return multis[h - MULTI_BASE];
}

static void no_network(const char *fn) {
    char msg[128];
    snprintf(msg, sizeof msg, "curl_qb64 %s (no network on this backend)", fn);
    qbrt_unimplemented(msg);
}

/* An allocation failure, which libcurl would report as CURLE_OUT_OF_MEMORY. */
static void out_of_memory(void) { qbrt_unimplemented("curl_qb64: out of memory"); }

static char *copy_bytes(const char *s, size_t n) {
    char *c = malloc(n + 1);
    if (!c) {
        out_of_memory();
        return NULL;
    }
    memcpy(c, s, n);
    c[n] = '\0';
    return c;
}

/* The first n (> 0) bytes of a STRING argument, NUL-terminated. curl_qb64.h
 * reads n bytes whatever the string's length; here bytes past its end are 0. */
static char *copy_arg(const qbrt_str *s, int32_t n) {
    char *c = calloc((size_t)n + 1, 1);
    if (!c) {
        out_of_memory();
        return NULL;
    }
    if (s->len > 0)
        memcpy(c, s->chr, (size_t)(s->len < n ? s->len : n));
    return c;
}

/* ---- libcurl ----------------------------------------------------------------------- */

int64_t qbrt_lib_curl_easy_init(void) {
    if (!qbrt_plat_http_available())
        return 0;
    easy *e = calloc(1, sizeof *e);
    if (!e)
        return 0;
    e->plat = -1;
    int64_t h = table_add(&easies, &n_easies, e, EASY_BASE);
    if (!h)
        free(e);
    return h;
}

int64_t qbrt_lib_curl_multi_init(void) {
    if (!qbrt_plat_http_available())
        return 0;
    multi *m = calloc(1, sizeof *m);
    if (!m)
        return 0;
    int64_t h = table_add(&multis, &n_multis, m, MULTI_BASE);
    if (!h)
        free(m);
    return h;
}

static void stop(easy *e) {
    if (e->plat >= 0)
        qbrt_plat_http_end(e->plat);
    e->plat = -1;
}

static int remove_handle(multi *m, easy *e) {
    if (e->in != m)
        return CURLM_BAD_EASY_HANDLE;
    easy **p = &m->first;
    while (*p != e)
        p = &(*p)->next;
    *p = e->next;
    e->next = NULL;
    e->in = NULL;
    e->msg_seq = 0;
    stop(e);
    return CURLM_OK;
}

void qbrt_lib_curl_easy_cleanup(int64_t h) {
    if (!qbrt_plat_http_available())
        no_network("curl_easy_cleanup");
    easy *e = get_easy(h);
    if (!e)
        return;
    if (e->in)
        remove_handle(e->in, e);
    stop(e);
    free(e->url);
    free(e->post);
    for (int i = 0; i < e->n_headers; i++)
        free(e->header_text[i]);
    free(e);
    easies[h - EASY_BASE] = NULL;
}

static int add_handle(multi *m, easy *e) {
    if (!m)
        return CURLM_BAD_HANDLE;
    if (!e)
        return CURLM_BAD_EASY_HANDLE;
    if (e->in)
        return CURLM_ADDED_ALREADY;
    e->in = m;
    e->next = NULL;
    easy **p = &m->first;
    while (*p)
        p = &(*p)->next;
    *p = e;
    e->done = 0;
    e->result = 0;
    e->msg_seq = 0;
    return CURLM_OK;
}

static void start(easy *e) {
    qbrt_http_request *r = &e->req;
    memset(r, 0, sizeof *r);
    r->url = e->url ? e->url : "";
    for (int i = 0; i < e->n_headers; i++)
        e->header_ptr[i] = e->header_text[i];
    r->headers = e->header_ptr;
    r->n_headers = e->n_headers;
    r->post_body = e->post;
    r->post_len = e->post_len;
    r->timeout_s = e->timeout_s;
    r->follow_redirects = e->follow;
    r->fail_on_error = e->fail_on_error;
    r->on_body = capture_body;
    r->on_header = capture_hdrs;
    e->status = 0;
    e->plat = qbrt_plat_http_start(r);
    if (e->plat < 0) {
        e->done = 1;
        e->result = CURLE_FAILED_INIT;
    }
}

void qbrt_lib_curl_multi_perform(int64_t mh, int32_t *running) {
    qbrt_yield(QBRT_YIELD_POLL);
    if (!qbrt_plat_http_available())
        no_network("curl_multi_perform");
    multi *m = get_multi(mh);
    if (!m)
        return;
    int32_t n = 0;
    for (easy *e = m->first; e; e = e->next) {
        if (e->done)
            continue;
        if (e->plat < 0)
            start(e);
        if (!e->done) {
            int result;
            long status;
            if (qbrt_plat_http_poll(e->plat, &result, &status)) {
                e->done = 1;
                e->result = result;
                e->status = status;
            }
        }
        if (e->done)
            e->msg_seq = ++m->next_seq;
        else
            n++;
    }
    *running = n;
}

void qbrt_lib_curl_multi_remove_handle(int64_t mh, int64_t eh) {
    if (!qbrt_plat_http_available())
        no_network("curl_multi_remove_handle");
    multi *m = get_multi(mh);
    easy *e = get_easy(eh);
    if (m && e)
        remove_handle(m, e);
}

/* ---- curl_qb64.h's helpers --------------------------------------------------------- */

/* curl_multi_info_read's CURLMSG_DONE: the oldest message, or -1 when none waits. */
int32_t qbrt_lib_qb64_curl_last_curlcode(int64_t mh) {
    if (!qbrt_plat_http_available())
        no_network("qb64_curl_last_curlcode");
    multi *m = get_multi(mh);
    if (!m)
        return -1;
    easy *oldest = NULL;
    for (easy *e = m->first; e; e = e->next)
        if (e->msg_seq > 0 && (!oldest || e->msg_seq < oldest->msg_seq))
            oldest = e;
    if (!oldest)
        return -1;
    oldest->msg_seq = 0;
    return oldest->result;
}

void qbrt_lib_qb64_curl_error_str(int32_t code, qbrt_str *buf, int32_t maxlen) {
    if (!qbrt_plat_http_available())
        no_network("qb64_curl_error_str");
    const char *s = qbrt_plat_http_strerror(code);
    if (!s)
        s = "(null)";
    int32_t n = 0;
    while (s[n] && n < maxlen - 1 && n < buf->len) {
        buf->chr[n] = s[n];
        n++;
    }
    if (n < buf->len)
        buf->chr[n] = '\0';
}

int32_t qbrt_lib_qb64_curl_response_code(int64_t h) {
    if (!qbrt_plat_http_available())
        no_network("qb64_curl_response_code");
    easy *e = get_easy(h);
    return e ? (int32_t)e->status : 0;
}

int32_t qbrt_lib_qb64_resp_body_length(void) {
    if (!qbrt_plat_http_available())
        no_network("qb64_resp_body_length");
    return qbc_body_len;
}

int32_t qbrt_lib_qb64_resp_hdrs_length(void) {
    if (!qbrt_plat_http_available())
        no_network("qb64_resp_hdrs_length");
    return qbc_hdrs_len;
}

static void get_captured(qbrt_str *buf, const char *src, int len, int32_t maxlen) {
    int32_t n = len < maxlen ? len : maxlen;
    if (n > buf->len)
        n = buf->len;
    if (n > 0)
        memcpy(buf->chr, src, (size_t)n);
}

void qbrt_lib_qb64_get_body(qbrt_str *buf, int32_t maxlen) {
    if (!qbrt_plat_http_available())
        no_network("qb64_get_body");
    get_captured(buf, qbc_body, qbc_body_len, maxlen);
}

void qbrt_lib_qb64_get_hdrs(qbrt_str *buf, int32_t maxlen) {
    if (!qbrt_plat_http_available())
        no_network("qb64_get_hdrs");
    get_captured(buf, qbc_hdrs, qbc_hdrs_len, maxlen);
}

void qbrt_lib_qb64_http_cleanup_slist(void) {
    if (!qbrt_plat_http_available())
        no_network("qb64_http_cleanup_slist");
}

/* The header lines of a setup; key is a C string, so it ends at its first
 * NUL, as in curl_qb64.h. */
static void set_headers(easy *e, const char *first, const char *last, const char *key) {
    for (int i = 0; i < e->n_headers; i++)
        free(e->header_text[i]);
    e->n_headers = 0;
    size_t klen = strlen(key);
    static const char apikey[] = "apikey: ", bearer[] = "Authorization: Bearer ";
    char *k = malloc(sizeof apikey + klen);
    char *b = malloc(sizeof bearer + klen);
    if (!k || !b) {
        out_of_memory();
        return;
    }
    memcpy(k, apikey, sizeof apikey - 1);
    memcpy(k + sizeof apikey - 1, key, klen);
    k[sizeof apikey - 1 + klen] = '\0';
    memcpy(b, bearer, sizeof bearer - 1);
    memcpy(b + sizeof bearer - 1, key, klen);
    b[sizeof bearer - 1 + klen] = '\0';
    e->header_text[e->n_headers++] = copy_bytes(first, strlen(first));
    e->header_text[e->n_headers++] = k;
    e->header_text[e->n_headers++] = b;
    if (last)
        e->header_text[e->n_headers++] = copy_bytes(last, strlen(last));
}

static void set_url(easy *e, qbrt_str *url, int32_t url_len) {
    free(e->url);
    e->url = copy_arg(url, url_len);
}

int32_t qbrt_lib_qb64_http_post(int64_t eh, int64_t mh, qbrt_str *url, int32_t url_len, qbrt_str *key,
                                int32_t key_len, qbrt_str *body, int32_t body_len) {
    if (!qbrt_plat_http_available())
        no_network("qb64_http_post");
    if (url_len <= 0 || url_len >= QBC_URL_MAX)
        return -1;
    if (key_len <= 0 || key_len >= QBC_KEY_MAX)
        return -2;
    if (body_len <= 0 || body_len >= QBC_POST_MAX)
        return -3;
    reset_capture();
    easy *e = get_easy(eh);
    /* a handle whose transfer has started keeps the options it started with */
    if (!e || e->in)
        return add_handle(get_multi(mh), e);
    char *k = copy_arg(key, key_len);
    char *p = copy_arg(body, body_len);
    set_headers(e, "Content-Type: application/json", "Prefer: return=minimal", k);
    free(k);
    set_url(e, url, url_len);
    free(e->post);
    e->post = p;
    e->post_len = (size_t)body_len;
    e->timeout_s = 5;
    e->fail_on_error = 1;
    return add_handle(get_multi(mh), e);
}

int32_t qbrt_lib_qb64_http_get(int64_t eh, int64_t mh, qbrt_str *url, int32_t url_len, qbrt_str *key,
                               int32_t key_len) {
    if (!qbrt_plat_http_available())
        no_network("qb64_http_get");
    if (url_len <= 0 || url_len >= QBC_URL_MAX)
        return -1;
    if (key_len <= 0 || key_len >= QBC_KEY_MAX)
        return -2;
    reset_capture();
    easy *e = get_easy(eh);
    if (!e || e->in)
        return add_handle(get_multi(mh), e);
    char *k = copy_arg(key, key_len);
    set_headers(e, "Accept: application/json", NULL, k);
    free(k);
    set_url(e, url, url_len);
    /* curl_qb64.h's comment says FOLLOWLOCATION but its option number, 80, is
     * CURLOPT_HTTPGET: qb64pe's build never follows a redirect (the https probe's
     * redirect cases, docs/adr/1465-*.md). */
    e->follow = 0;
    e->timeout_s = 10;
    return add_handle(get_multi(mh), e);
}
