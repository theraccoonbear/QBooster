/*
 * HTTP through the browser's fetch (platform.h section 5, docs/adr/1067-*.md),
 * in the browser backend (make TARGET=wasm BACKEND=browser). The requests
 * live in qbrt_http_fetch.js, which runs them while the program is between
 * the host's steps; qbrt_plat_http_poll hands what has arrived to the sinks
 * and reports the end with libcurl's CURLcode numbering, as
 * qbrt_http_curl.c does:
 *   0  complete (any status unless fail_on_error)
 *   1  not an http: or https: URL
 *   3  a URL fetch cannot parse
 *   7  no response: refused, unreachable, or refused by the browser
 *      (CORS, mixed content); a page cannot tell these apart
 *   22 a status of 400 or more with fail_on_error
 *   28 timed out
 *   56 the body failed while being received
 * The header sink gets a status line and the response's headers as the
 * browser shows them; the body arrives in pieces of at most 16384 bytes
 * (libcurl's CURL_MAX_WRITE_SIZE).
 */
#include "../../platform.h"

#include <stdlib.h>

/* qbrt_http_fetch.js */
int qbrt_http_js_available(void);
int qbrt_http_js_start(const char *url, const char *const *headers, int n_headers, const char *body,
                       int body_len, int is_post, double timeout_s, int follow, int fail_on_error);
int qbrt_http_js_next(int id, char *buf, int cap, int *kind);
int qbrt_http_js_done(int id, int *result, int *status);
void qbrt_http_js_end(int id);

/* qbrt_http_strerror.c */
const char *qbrt_http_curl_strerror(int result);

#define PIECE 16384

typedef struct xfer {
    int id;
    qbrt_http_request req;
} xfer;

static xfer **xfers;
static int n_xfers;

int qbrt_plat_http_available(void) { return qbrt_http_js_available(); }

int qbrt_plat_http_start(const qbrt_http_request *req) {
    int h;
    if (!qbrt_http_js_available())
        return -1;
    for (h = 0; h < n_xfers && xfers[h]; h++)
        ;
    if (h == n_xfers) {
        xfer **grown = realloc(xfers, (size_t)(n_xfers + 1) * sizeof *grown);
        if (!grown)
            return -1;
        xfers = grown;
        xfers[n_xfers++] = NULL;
    }
    xfer *x = calloc(1, sizeof *x);
    if (!x)
        return -1;
    x->req = *req;
    x->id = qbrt_http_js_start(req->url, req->headers, req->n_headers, req->post_body, (int)req->post_len,
                               req->post_body != NULL, (double)req->timeout_s, req->follow_redirects,
                               req->fail_on_error);
    if (x->id < 0) {
        free(x);
        return -1;
    }
    xfers[h] = x;
    return h;
}

int qbrt_plat_http_poll(int handle, int *result, long *status) {
    static char piece[PIECE];
    xfer *x = handle >= 0 && handle < n_xfers ? xfers[handle] : NULL;
    int n, kind, st = 0;
    if (!x) {
        *result = 2; /* CURLE_FAILED_INIT, as qbrt_http_curl.c */
        *status = 0;
        return 1;
    }
    /* headers first, then the body, as they arrived */
    while ((n = qbrt_http_js_next(x->id, piece, PIECE, &kind)) > 0) {
        qbrt_http_sink sink = kind ? x->req.on_body : x->req.on_header;
        if (sink)
            sink(x->req.ctx, piece, (size_t)n);
    }
    *result = 0;
    if (!qbrt_http_js_done(x->id, result, &st)) {
        *status = 0;
        return 0;
    }
    *status = st;
    return 1;
}

void qbrt_plat_http_end(int handle) {
    xfer *x = handle >= 0 && handle < n_xfers ? xfers[handle] : NULL;
    if (!x)
        return;
    qbrt_http_js_end(x->id);
    free(x);
    xfers[handle] = NULL;
}

const char *qbrt_plat_http_strerror(int result) { return qbrt_http_curl_strerror(result); }
