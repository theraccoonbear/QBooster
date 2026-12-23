/*
 * HTTP through WinHTTP (make HTTP=winhttp; platform.h section 5,
 * docs/adr/1465-*.md). winhttp.dll is part of Windows and TLS is Schannel's,
 * so a program needs nothing beside the OS.
 *
 * Each request runs on a thread of its own with WinHTTP's synchronous calls;
 * the pieces it receives are queued, and qbrt_plat_http_poll hands them to
 * the sinks on the caller's thread, so no call blocks and the sinks run only
 * there. The total time limit is enforced by poll, which closes the request's
 * handles when it has passed; the thread then ends with result 28.
 *
 * Differences from libcurl (ADR-1465): no proxy (a request goes direct, as
 * with libcurl and no proxy variable), HTTP/1.1 only, WinHTTP's own request
 * header spelling and order, the response's headers in WinHTTP's own order
 * (Connection, the framing headers, then the rest: the received order is not
 * available), and with redirects followed the header sink gets the last
 * response's headers only.
 */
#include "../../platform.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>
#include <winhttp.h>

typedef struct piece {
    struct piece *next;
    int is_header;
    size_t len;
    char data[1];
} piece;

typedef struct xfer {
    const qbrt_http_request *req;
    HANDLE thread;
    CRITICAL_SECTION lock;
    HINTERNET h[3]; /* session, connection, request; guarded by lock */
    piece *head, *tail; /* guarded by lock */
    int finished;       /* guarded by lock; set last */
    int result;
    long status;
    int aborted; /* 1: time limit passed, 2: ended by the program */
    ULONGLONG start_ms;
    DWORD secure_flags;
} xfer;

static xfer **xfers;
static int n_xfers;

/* CURLcode numbers (platform.h section 5). */
enum {
    E_UNSUPPORTED_PROTOCOL = 1,
    E_URL_MALFORMAT = 3,
    E_COULDNT_RESOLVE_HOST = 6,
    E_COULDNT_CONNECT = 7,
    E_PARTIAL_FILE = 18,
    E_HTTP_RETURNED_ERROR = 22,
    E_OPERATION_TIMEDOUT = 28,
    E_SSL_CONNECT_ERROR = 35,
    E_TOO_MANY_REDIRECTS = 47,
    E_GOT_NOTHING = 52,
    E_RECV_ERROR = 56,
    E_PEER_FAILED_VERIFICATION = 60
};

static void close_all(xfer *x) {
    HINTERNET h[3];
    EnterCriticalSection(&x->lock);
    for (int i = 0; i < 3; i++) {
        h[i] = x->h[i];
        x->h[i] = NULL;
    }
    LeaveCriticalSection(&x->lock);
    for (int i = 2; i >= 0; i--)
        if (h[i])
            WinHttpCloseHandle(h[i]);
}

static void push(xfer *x, int is_header, const char *data, size_t len) {
    piece *p = malloc(sizeof *p + len);
    if (!p)
        return;
    p->next = NULL;
    p->is_header = is_header;
    p->len = len;
    memcpy(p->data, data, len);
    EnterCriticalSection(&x->lock);
    if (x->tail)
        x->tail->next = p;
    else
        x->head = p;
    x->tail = p;
    LeaveCriticalSection(&x->lock);
}

static void CALLBACK on_status(HINTERNET h, DWORD_PTR ctx, DWORD status, LPVOID info, DWORD len) {
    (void)h;
    if (status == WINHTTP_CALLBACK_STATUS_SECURE_FAILURE && len >= sizeof(DWORD))
        ((xfer *)ctx)->secure_flags = *(DWORD *)info;
}

/* WinHTTP's error to the CURLcode libcurl gives for the same failure. */
static int map_error(xfer *x, DWORD err, int got_response) {
    if (x->aborted == 1)
        return E_OPERATION_TIMEDOUT;
    switch (err) {
    case ERROR_WINHTTP_TIMEOUT:
        return E_OPERATION_TIMEDOUT;
    case ERROR_WINHTTP_NAME_NOT_RESOLVED:
        return E_COULDNT_RESOLVE_HOST;
    case ERROR_WINHTTP_CANNOT_CONNECT:
        return E_COULDNT_CONNECT;
    case ERROR_WINHTTP_INVALID_URL:
        return E_URL_MALFORMAT;
    case ERROR_WINHTTP_UNRECOGNIZED_SCHEME:
        return E_UNSUPPORTED_PROTOCOL;
    case ERROR_WINHTTP_REDIRECT_FAILED:
        return E_TOO_MANY_REDIRECTS;
    case ERROR_WINHTTP_SECURE_FAILURE:
        return (x->secure_flags & WINHTTP_CALLBACK_STATUS_FLAG_SECURITY_CHANNEL_ERROR) ? E_SSL_CONNECT_ERROR
                                                                                      : E_PEER_FAILED_VERIFICATION;
    case ERROR_WINHTTP_CLIENT_AUTH_CERT_NEEDED:
        return E_PEER_FAILED_VERIFICATION;
    case ERROR_WINHTTP_CONNECTION_ERROR:
    case ERROR_WINHTTP_INVALID_SERVER_RESPONSE:
        return got_response ? E_RECV_ERROR : E_GOT_NOTHING;
    default:
        return E_RECV_ERROR;
    }
}

static wchar_t *widen(const char *s, size_t n) {
    int w = MultiByteToWideChar(CP_UTF8, 0, s, (int)n, NULL, 0);
    wchar_t *o = malloc(((size_t)w + 1) * sizeof *o);
    if (!o)
        return NULL;
    MultiByteToWideChar(CP_UTF8, 0, s, (int)n, o, w);
    o[w] = 0;
    return o;
}

static int has_header(const qbrt_http_request *r, const char *name) {
    size_t n = strlen(name);
    for (int i = 0; i < r->n_headers; i++)
        if (_strnicmp(r->headers[i], name, n) == 0 && r->headers[i][n] == ':')
            return 1;
    return 0;
}

/* The header block as libcurl's header callback gets it: one call a line,
 * status line first, CR LF kept, then the empty line. */
static void push_headers(xfer *x, HINTERNET req) {
    DWORD size = 0;
    WinHttpQueryHeaders(req, WINHTTP_QUERY_RAW_HEADERS_CRLF, WINHTTP_HEADER_NAME_BY_INDEX, NULL, &size,
                        WINHTTP_NO_HEADER_INDEX);
    if (size == 0)
        return;
    wchar_t *w = malloc(size + sizeof(wchar_t));
    if (!w)
        return;
    if (WinHttpQueryHeaders(req, WINHTTP_QUERY_RAW_HEADERS_CRLF, WINHTTP_HEADER_NAME_BY_INDEX, w, &size,
                            WINHTTP_NO_HEADER_INDEX)) {
        size_t n = size / sizeof(wchar_t);
        char *a = malloc(n + 1);
        if (a) {
            size_t k = 0;
            for (size_t i = 0; i < n && w[i]; i++)
                a[k++] = (char)w[i];
            size_t start = 0;
            for (size_t i = 0; i + 1 < k; i++) {
                if (a[i] == '\r' && a[i + 1] == '\n') {
                    if (i > start)
                        push(x, 1, a + start, i + 2 - start);
                    start = i + 2;
                }
            }
            push(x, 1, "\r\n", 2);
            free(a);
        }
    }
    free(w);
}

static int run(xfer *x) {
    const qbrt_http_request *r = x->req;
    int result = 0;
    int got_response = 0;
    wchar_t *wurl = widen(r->url, strlen(r->url));
    wchar_t *host = NULL, *object = NULL, *wheaders = NULL;
    HINTERNET ses = NULL, con = NULL, req = NULL;
    if (!wurl)
        return E_RECV_ERROR;

    URL_COMPONENTS uc;
    memset(&uc, 0, sizeof uc);
    uc.dwStructSize = sizeof uc;
    uc.dwSchemeLength = (DWORD)-1;
    uc.dwHostNameLength = (DWORD)-1;
    uc.dwUrlPathLength = (DWORD)-1;
    uc.dwExtraInfoLength = (DWORD)-1;
    if (!WinHttpCrackUrl(wurl, 0, 0, &uc)) {
        result = map_error(x, GetLastError(), 0);
        goto out;
    }
    if (uc.nScheme != INTERNET_SCHEME_HTTP && uc.nScheme != INTERNET_SCHEME_HTTPS) {
        result = E_UNSUPPORTED_PROTOCOL;
        goto out;
    }
    host = malloc(((size_t)uc.dwHostNameLength + 1) * sizeof *host);
    object = malloc(((size_t)uc.dwUrlPathLength + uc.dwExtraInfoLength + 2) * sizeof *object);
    if (!host || !object) {
        result = E_RECV_ERROR;
        goto out;
    }
    memcpy(host, uc.lpszHostName, uc.dwHostNameLength * sizeof *host);
    host[uc.dwHostNameLength] = 0;
    {
        size_t k = 0;
        if (uc.dwUrlPathLength == 0)
            object[k++] = L'/';
        memcpy(object + k, uc.lpszUrlPath, uc.dwUrlPathLength * sizeof *object);
        k += uc.dwUrlPathLength;
        memcpy(object + k, uc.lpszExtraInfo, uc.dwExtraInfoLength * sizeof *object);
        k += uc.dwExtraInfoLength;
        object[k] = 0;
    }

    ses = WinHttpOpen(L"", WINHTTP_ACCESS_TYPE_NO_PROXY, WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0);
    if (!ses) {
        result = map_error(x, GetLastError(), 0);
        goto out;
    }
    EnterCriticalSection(&x->lock);
    x->h[0] = ses;
    LeaveCriticalSection(&x->lock);
    con = WinHttpConnect(ses, host, uc.nPort, 0);
    if (!con) {
        result = map_error(x, GetLastError(), 0);
        goto out;
    }
    EnterCriticalSection(&x->lock);
    x->h[1] = con;
    LeaveCriticalSection(&x->lock);
    req = WinHttpOpenRequest(con, r->post_body ? L"POST" : L"GET", object, NULL, WINHTTP_NO_REFERER,
                             WINHTTP_DEFAULT_ACCEPT_TYPES, uc.nScheme == INTERNET_SCHEME_HTTPS ? WINHTTP_FLAG_SECURE : 0);
    if (!req) {
        result = map_error(x, GetLastError(), 0);
        goto out;
    }
    EnterCriticalSection(&x->lock);
    x->h[2] = req;
    LeaveCriticalSection(&x->lock);

    {
        DWORD policy = r->follow_redirects ? WINHTTP_OPTION_REDIRECT_POLICY_ALWAYS : WINHTTP_OPTION_REDIRECT_POLICY_NEVER;
        DWORD max_redirs = 30;
        DWORD no_cookies = WINHTTP_DISABLE_COOKIES;
        WinHttpSetOption(req, WINHTTP_OPTION_REDIRECT_POLICY, &policy, sizeof policy);
        WinHttpSetOption(req, WINHTTP_OPTION_MAX_HTTP_AUTOMATIC_REDIRECTS, &max_redirs, sizeof max_redirs);
        WinHttpSetOption(req, WINHTTP_OPTION_DISABLE_FEATURE, &no_cookies, sizeof no_cookies);
        if (r->timeout_s > 0) {
            int ms = (int)(r->timeout_s > 2000000 ? 2000000000 : r->timeout_s * 1000);
            WinHttpSetTimeouts(req, ms, ms, ms, ms);
        }
        WinHttpSetStatusCallback(req, on_status, WINHTTP_CALLBACK_FLAG_SECURE_FAILURE, 0);
    }

    /* libcurl's default request headers: Accept, and a form type for a POST */
    {
        size_t cap = 128;
        for (int i = 0; i < r->n_headers; i++)
            cap += strlen(r->headers[i]) + 2;
        char *hs = malloc(cap);
        if (!hs) {
            result = E_RECV_ERROR;
            goto out;
        }
        size_t k = 0;
        for (int i = 0; i < r->n_headers; i++)
            k += (size_t)sprintf(hs + k, "%s\r\n", r->headers[i]);
        if (!has_header(r, "Accept"))
            k += (size_t)sprintf(hs + k, "Accept: */*\r\n");
        if (r->post_body && !has_header(r, "Content-Type"))
            k += (size_t)sprintf(hs + k, "Content-Type: application/x-www-form-urlencoded\r\n");
        wheaders = widen(hs, k);
        free(hs);
        if (wheaders && k > 0)
            WinHttpAddRequestHeaders(req, wheaders, (DWORD)-1, WINHTTP_ADDREQ_FLAG_ADD | WINHTTP_ADDREQ_FLAG_REPLACE);
    }

    if (!WinHttpSendRequest(req, WINHTTP_NO_ADDITIONAL_HEADERS, 0, r->post_body ? (LPVOID)r->post_body : WINHTTP_NO_REQUEST_DATA,
                            (DWORD)r->post_len, (DWORD)r->post_len, (DWORD_PTR)x) ||
        !WinHttpReceiveResponse(req, NULL)) {
        result = map_error(x, GetLastError(), 0);
        goto out;
    }
    got_response = 1;
    {
        DWORD code = 0, sz = sizeof code;
        if (WinHttpQueryHeaders(req, WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER, WINHTTP_HEADER_NAME_BY_INDEX, &code,
                                &sz, WINHTTP_NO_HEADER_INDEX))
            x->status = (long)code;
    }
    push_headers(x, req);
    if (r->fail_on_error && x->status >= 400) {
        result = E_HTTP_RETURNED_ERROR;
        goto out;
    }

    {
        DWORD clen = 0, sz = sizeof clen;
        int have_clen = WinHttpQueryHeaders(req, WINHTTP_QUERY_CONTENT_LENGTH | WINHTTP_QUERY_FLAG_NUMBER,
                                            WINHTTP_HEADER_NAME_BY_INDEX, &clen, &sz, WINHTTP_NO_HEADER_INDEX);
        unsigned long long total = 0;
        char buf[16384];
        for (;;) {
            DWORD avail = 0, got = 0;
            if (!WinHttpQueryDataAvailable(req, &avail)) {
                result = x->aborted == 1 ? E_OPERATION_TIMEDOUT : (have_clen ? E_PARTIAL_FILE : E_RECV_ERROR);
                goto out;
            }
            if (avail == 0)
                break;
            if (avail > sizeof buf)
                avail = sizeof buf;
            if (!WinHttpReadData(req, buf, avail, &got)) {
                result = x->aborted == 1 ? E_OPERATION_TIMEDOUT : (have_clen ? E_PARTIAL_FILE : E_RECV_ERROR);
                goto out;
            }
            if (got == 0)
                break;
            push(x, 0, buf, got);
            total += got;
        }
        if (have_clen && total < clen)
            result = E_PARTIAL_FILE;
    }

out:
    (void)got_response;
    free(wheaders);
    free(object);
    free(host);
    free(wurl);
    close_all(x);
    return result;
}

static DWORD WINAPI worker(LPVOID arg) {
    xfer *x = arg;
    int result = run(x);
    EnterCriticalSection(&x->lock);
    x->result = result;
    x->finished = 1;
    LeaveCriticalSection(&x->lock);
    return 0;
}

int qbrt_plat_http_available(void) { return 1; }

int qbrt_plat_http_start(const qbrt_http_request *req) {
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
    x->req = req;
    x->start_ms = GetTickCount64();
    InitializeCriticalSection(&x->lock);
    x->thread = CreateThread(NULL, 0, worker, x, 0, NULL);
    if (!x->thread) {
        DeleteCriticalSection(&x->lock);
        free(x);
        return -1;
    }
    xfers[h] = x;
    return h;
}

static xfer *get(int handle) {
    if (handle < 0 || handle >= n_xfers)
        return NULL;
    return xfers[handle];
}

int qbrt_plat_http_poll(int handle, int *result, long *status) {
    xfer *x = get(handle);
    if (!x) {
        *result = 2; /* CURLE_FAILED_INIT */
        *status = 0;
        return 1;
    }
    if (x->req->timeout_s > 0 && !x->aborted && GetTickCount64() - x->start_ms > (ULONGLONG)x->req->timeout_s * 1000) {
        EnterCriticalSection(&x->lock);
        int running = !x->finished;
        LeaveCriticalSection(&x->lock);
        if (running) {
            x->aborted = 1;
            close_all(x);
        }
    }
    EnterCriticalSection(&x->lock);
    int fin = x->finished;
    piece *list = x->head;
    x->head = x->tail = NULL;
    LeaveCriticalSection(&x->lock);
    while (list) {
        piece *p = list;
        list = p->next;
        qbrt_http_sink sink = p->is_header ? x->req->on_header : x->req->on_body;
        if (sink)
            sink(x->req->ctx, p->data, p->len);
        free(p);
    }
    *result = fin ? x->result : 0;
    *status = fin ? x->status : 0;
    return fin;
}

void qbrt_plat_http_end(int handle) {
    xfer *x = get(handle);
    if (!x)
        return;
    xfers[handle] = NULL;
    x->aborted = x->aborted ? x->aborted : 2;
    close_all(x);
    if (WaitForSingleObject(x->thread, 5000) != WAIT_OBJECT_0)
        return; /* the thread still uses x: leaked rather than freed under it */
    CloseHandle(x->thread);
    while (x->head) {
        piece *p = x->head;
        x->head = p->next;
        free(p);
    }
    DeleteCriticalSection(&x->lock);
    free(x);
}

/* qbrt_http_strerror.c */
const char *qbrt_http_curl_strerror(int result);

const char *qbrt_plat_http_strerror(int result) { return qbrt_http_curl_strerror(result); }
