/*
 * HTTP through libcurl (make HTTP=curl; platform.h section 5,
 * docs/adr/1059-*.md). Every request is an easy handle in one multi
 * handle; qbrt_plat_http_poll drives them all with curl_multi_perform,
 * which does not block.
 */
#include "../../platform.h"

#include <curl/curl.h>
#include <stdlib.h>

typedef struct xfer {
    CURL *easy;
    struct curl_slist *headers;
    qbrt_http_request req;
    int done;
    int result;
    long status;
} xfer;

static CURLM *multi;
static xfer **xfers;
static int n_xfers;
static int global_state; /* 0 = not tried, 1 = ready, -1 = failed */

static int ready(void) {
    if (global_state == 0) {
        global_state = -1;
        if (curl_global_init(CURL_GLOBAL_DEFAULT) == CURLE_OK) {
            multi = curl_multi_init();
            if (multi)
                global_state = 1;
        }
    }
    return global_state == 1;
}

static xfer *get(int handle) {
    if (handle < 0 || handle >= n_xfers)
        return NULL;
    return xfers[handle];
}

static size_t on_body(char *ptr, size_t size, size_t nmemb, void *userdata) {
    xfer *x = userdata;
    size_t n = size * nmemb;
    if (x->req.on_body)
        x->req.on_body(x->req.ctx, ptr, n);
    return n;
}

static size_t on_header(char *ptr, size_t size, size_t nmemb, void *userdata) {
    xfer *x = userdata;
    size_t n = size * nmemb;
    if (x->req.on_header)
        x->req.on_header(x->req.ctx, ptr, n);
    return n;
}

int qbrt_plat_http_available(void) { return ready(); }

int qbrt_plat_http_start(const qbrt_http_request *req) {
    if (!ready())
        return -1;
    int h;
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
    x->easy = curl_easy_init();
    if (!x->easy) {
        free(x);
        return -1;
    }
    for (int i = 0; i < req->n_headers; i++) {
        struct curl_slist *sl = curl_slist_append(x->headers, req->headers[i]);
        if (!sl) {
            curl_slist_free_all(x->headers);
            curl_easy_cleanup(x->easy);
            free(x);
            return -1;
        }
        x->headers = sl;
    }
    CURL *e = x->easy;
    curl_easy_setopt(e, CURLOPT_PRIVATE, (void *)x);
    curl_easy_setopt(e, CURLOPT_WRITEFUNCTION, on_body);
    curl_easy_setopt(e, CURLOPT_WRITEDATA, (void *)x);
    curl_easy_setopt(e, CURLOPT_HEADERFUNCTION, on_header);
    curl_easy_setopt(e, CURLOPT_HEADERDATA, (void *)x);
    curl_easy_setopt(e, CURLOPT_URL, req->url);
    if (req->post_body) {
        curl_easy_setopt(e, CURLOPT_POSTFIELDS, req->post_body);
        curl_easy_setopt(e, CURLOPT_POSTFIELDSIZE, (long)req->post_len);
    }
    if (x->headers)
        curl_easy_setopt(e, CURLOPT_HTTPHEADER, x->headers);
    if (req->follow_redirects)
        curl_easy_setopt(e, CURLOPT_FOLLOWLOCATION, 1L);
    if (req->timeout_s > 0)
        curl_easy_setopt(e, CURLOPT_TIMEOUT, req->timeout_s);
    if (req->fail_on_error)
        curl_easy_setopt(e, CURLOPT_FAILONERROR, 1L);
    if (curl_multi_add_handle(multi, e) != CURLM_OK) {
        curl_slist_free_all(x->headers);
        curl_easy_cleanup(e);
        free(x);
        return -1;
    }
    xfers[h] = x;
    return h;
}

int qbrt_plat_http_poll(int handle, int *result, long *status) {
    xfer *x = get(handle);
    if (!x) {
        *result = CURLE_FAILED_INIT;
        *status = 0;
        return 1;
    }
    if (!x->done) {
        int running = 0;
        curl_multi_perform(multi, &running);
        CURLMsg *msg;
        int left;
        while ((msg = curl_multi_info_read(multi, &left)) != NULL) {
            if (msg->msg != CURLMSG_DONE)
                continue;
            char *p = NULL;
            curl_easy_getinfo(msg->easy_handle, CURLINFO_PRIVATE, &p);
            xfer *d = (xfer *)(void *)p;
            if (!d)
                continue;
            d->done = 1;
            d->result = (int)msg->data.result;
            curl_easy_getinfo(d->easy, CURLINFO_RESPONSE_CODE, &d->status);
        }
    }
    *result = x->result;
    *status = x->done ? x->status : 0;
    return x->done;
}

void qbrt_plat_http_end(int handle) {
    xfer *x = get(handle);
    if (!x)
        return;
    curl_multi_remove_handle(multi, x->easy);
    curl_easy_cleanup(x->easy);
    curl_slist_free_all(x->headers);
    free(x);
    xfers[handle] = NULL;
}

/* The table of libcurl 8.5.0 (qbrt_http_strerror.c), not curl_easy_strerror: the
 * libcurl a macOS system provides is another version with other texts, and the
 * program must see the same on every target (docs/adr/1465-*.md). */
const char *qbrt_http_curl_strerror(int result);

const char *qbrt_plat_http_strerror(int result) { return qbrt_http_curl_strerror(result); }
