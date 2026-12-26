/*
 * HTTP and HTTPS over sockets and Mbed TLS (make HTTP=mbedtls; platform.h
 * section 5, docs/adr/1505-*.md): an HTTP/1.1 client with no run-time library
 * beyond the C library. Each transfer runs on a worker thread of its own, which
 * resolves, connects, speaks TLS and parses the response with poll() waits;
 * qbrt_plat_http_poll only hands what the worker has queued to the sinks, so
 * it never blocks. Results use libcurl's CURLcode numbering, chosen to match
 * what qb64pe's libcurl build gives (tools/sss-http/curl_qb64_https_probe.bas):
 *   0  complete                       1  not an http: or https: URL, or a reply
 *   3  malformed URL                     that does not start with HTTP/
 *   6  host not resolved              7  connection failed
 *   18 body shorter than announced    22 status >= 400 with fail_on_error
 *   28 timed out (the whole transfer) 35 TLS handshake failed
 *   47 too many redirects (30)        52 empty reply
 *   55 send failed                    56 receive failed
 *   60 certificate verification failed
 *   77 no root certificates found     (see load_roots)
 * Root certificates are the system's, read at run time (SSL_CERT_FILE and
 * SSL_CERT_DIR first, then the Linux paths Go's crypto/x509 reads, or on
 * Android the directories of its system store, docs/adr/1520-*.md).
 * Known differences from libcurl: HTTP/1.1 only, no proxy variables, no
 * connection reuse, no user:password in the URL, no Expect: 100-continue.
 */
#define _XOPEN_SOURCE 700
#ifdef __APPLE__
#ifndef _DARWIN_C_SOURCE
#define _DARWIN_C_SOURCE /* SO_NOSIGPIPE */
#endif
#include <TargetConditionals.h>
#endif
#include "../../platform.h"

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <time.h>
#include <unistd.h>

#include "mbedtls/ctr_drbg.h"
#include "mbedtls/entropy.h"
#include "mbedtls/ssl.h"
#include "mbedtls/x509_crt.h"
#include "psa/crypto.h"

/* iOS has no file of root certificates to read: the server's chain is judged by the OS
 * (qbrt_http_trust_apple.c, docs/adr/1521-*.md) once the handshake has proved the server holds the
 * key of its certificate, and before a byte of the request is sent. */
#if defined(__APPLE__) && TARGET_OS_IPHONE
#define SYSTEM_TRUST 1
int qbrt_http_apple_trust(const unsigned char *const *der, const size_t *len, size_t n, const char *host);
#else
#define SYSTEM_TRUST 0
#endif

/* Darwin has no MSG_NOSIGNAL: each socket has SO_NOSIGPIPE instead */
#ifndef MSG_NOSIGNAL
#define MSG_NOSIGNAL 0
#endif

#define PIECE 16384           /* libcurl's CURL_MAX_WRITE_SIZE */
#define MAX_QUEUED (1 << 20)  /* bytes the worker may queue ahead of the program */
#define MAX_REDIRS 30         /* CURLOPT_MAXREDIRS's default since libcurl 8.3.0 */
#define CONNECT_CAP_MS 300000 /* libcurl's connect timeout when there is no overall one */
#define ATTEMPT_CAP_MS 5000   /* one address of several */

enum {
    E_OK = 0,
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
    E_SEND_ERROR = 55,
    E_RECV_ERROR = 56,
    E_PEER_FAILED_VERIFICATION = 60,
    E_SSL_CACERT_BADFILE = 77
};

/* qbrt_http_strerror.c */
const char *qbrt_http_curl_strerror(int result);

/* ---- the queue between a worker and the program --------------------------- */

typedef struct piece {
    struct piece *next;
    int header;
    size_t len;
    char data[1];
} piece;

typedef struct job {
    pthread_mutex_t mu;
    int refs; /* the program's handle and the worker */
    int fin;  /* result and status are final */
    int abort;
    int result;
    long status;
    size_t queued;
    piece *head, *tail;
    /* the request, copied: the program may end it while the worker still runs */
    char *url;
    char **headers;
    int n_headers;
    char *body;
    size_t body_len;
    int is_post, follow, fail_on_error;
    uint64_t deadline_ms; /* 0 = none */
} job;

typedef struct xfer {
    job *j;
    qbrt_http_request req;
} xfer;

static xfer **xfers;
static int n_xfers;

static uint64_t now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000u + (uint64_t)ts.tv_nsec / 1000000u;
}

/* QBRT_HTTP_TRACE=1: one line per phase of a transfer on stderr (#642 diagnosis) */
static void trace(const void *job_id, const char *phase, const char *what) {
    static int on = -1;
    if (on < 0)
        on = getenv("QBRT_HTTP_TRACE") != NULL;
    if (on)
        fprintf(stderr, "qbrt-http-trace %llu job %p %s %s\n", (unsigned long long)now_ms(), job_id, phase,
                what ? what : "");
}

static void sleep_ms(long ms) {
    struct timespec ts;
    ts.tv_sec = ms / 1000;
    ts.tv_nsec = (ms % 1000) * 1000000L;
    nanosleep(&ts, NULL);
}

static void job_free(job *j) {
    piece *p = j->head;
    while (p) {
        piece *n = p->next;
        free(p);
        p = n;
    }
    for (int i = 0; i < j->n_headers; i++)
        free(j->headers[i]);
    free(j->headers);
    free(j->url);
    free(j->body);
    pthread_mutex_destroy(&j->mu);
    free(j);
}

static void job_unref(job *j) {
    pthread_mutex_lock(&j->mu);
    int last = --j->refs == 0;
    pthread_mutex_unlock(&j->mu);
    if (last)
        job_free(j);
}

static int job_aborted(job *j) {
    pthread_mutex_lock(&j->mu);
    int a = j->abort;
    pthread_mutex_unlock(&j->mu);
    return a;
}

/* Queue data for the program; waits while too much is queued. 0, or -1 if the
 * transfer was abandoned. */
static int emit(job *j, int header, const char *data, size_t len) {
    while (len > 0) {
        size_t n = len > PIECE ? PIECE : len;
        for (;;) {
            pthread_mutex_lock(&j->mu);
            int stop = j->abort;
            int full = j->queued >= MAX_QUEUED;
            pthread_mutex_unlock(&j->mu);
            if (stop)
                return -1;
            if (!full)
                break;
            sleep_ms(2);
        }
        piece *p = malloc(sizeof *p + n);
        if (!p)
            return -1;
        p->next = NULL;
        p->header = header;
        p->len = n;
        memcpy(p->data, data, n);
        pthread_mutex_lock(&j->mu);
        if (j->tail)
            j->tail->next = p;
        else
            j->head = p;
        j->tail = p;
        j->queued += n;
        pthread_mutex_unlock(&j->mu);
        data += n;
        len -= n;
    }
    return 0;
}

/* ---- URLs ---------------------------------------------------------------- */

typedef struct url {
    int tls;
    char host[256];
    int port;
    char *path; /* the request target, percent-encoded, never empty */
} url;

static void url_free(url *u) {
    free(u->path);
    u->path = NULL;
}

static int lower(int c) { return c >= 'A' && c <= 'Z' ? c + 32 : c; }

static int starts_with_nocase(const char *s, const char *prefix) {
    for (; *prefix; s++, prefix++)
        if (lower((unsigned char)*s) != lower((unsigned char)*prefix))
            return 0;
    return 1;
}

/* Parses an absolute http: or https: URL. 0, E_UNSUPPORTED_PROTOCOL or E_URL_MALFORMAT. */
static int url_parse(const char *s, url *u) {
    memset(u, 0, sizeof *u);
    const char *p = s;
    while (*p && *p != ':' && *p != '/' && *p != '?' && *p != '#')
        p++;
    if (p[0] != ':' || p[1] != '/' || p[2] != '/')
        return E_URL_MALFORMAT;
    size_t sl = (size_t)(p - s);
    if (sl == 5 && starts_with_nocase(s, "https"))
        u->tls = 1;
    else if (!(sl == 4 && starts_with_nocase(s, "http")))
        return sl == 0 ? E_URL_MALFORMAT : E_UNSUPPORTED_PROTOCOL;
    p += 3;
    const char *auth = p;
    while (*p && *p != '/' && *p != '?' && *p != '#')
        p++;
    const char *auth_end = p;
    for (const char *q = auth; q < auth_end; q++)
        if (*q == '@')
            return E_URL_MALFORMAT; /* user:password is not supported */
    const char *host = auth, *host_end = auth_end;
    const char *port = NULL;
    if (host < host_end && *host == '[') {
        const char *close = memchr(host, ']', (size_t)(host_end - host));
        if (!close)
            return E_URL_MALFORMAT;
        host++;
        host_end = close;
        if (close + 1 < auth_end) {
            if (close[1] != ':')
                return E_URL_MALFORMAT;
            port = close + 2;
        }
    } else {
        for (const char *q = host; q < auth_end; q++)
            if (*q == ':') {
                host_end = q;
                port = q + 1;
                break;
            }
    }
    size_t hl = (size_t)(host_end - host);
    if (hl == 0)
        return E_COULDNT_RESOLVE_HOST; /* libcurl 8.5.0 tries to resolve the empty name */
    if (hl >= sizeof u->host)
        return E_URL_MALFORMAT;
    memcpy(u->host, host, hl);
    u->host[hl] = 0;
    for (size_t i = 0; i < hl; i++)
        if ((unsigned char)u->host[i] <= ' ' || (unsigned char)u->host[i] >= 0x7f)
            return E_URL_MALFORMAT;
    u->port = u->tls ? 443 : 80;
    if (port && port < auth_end) {
        long v = 0;
        for (const char *q = port; q < auth_end; q++) {
            if (*q < '0' || *q > '9')
                return E_URL_MALFORMAT;
            v = v * 10 + (*q - '0');
            if (v > 65535)
                return E_URL_MALFORMAT;
        }
        if (v == 0)
            return E_URL_MALFORMAT;
        u->port = (int)v;
    }
    const char *tgt = p;
    const char *tgt_end = tgt;
    while (*tgt_end && *tgt_end != '#')
        tgt_end++;
    size_t n = (size_t)(tgt_end - tgt);
    u->path = malloc(n * 3 + 2);
    if (!u->path)
        return E_URL_MALFORMAT;
    char *o = u->path;
    if (n == 0 || *tgt == '?')
        *o++ = '/';
    for (const char *q = tgt; q < tgt_end; q++) {
        unsigned char c = (unsigned char)*q;
        if (c <= ' ' || c >= 0x7f) {
            static const char hex[] = "0123456789ABCDEF";
            *o++ = '%';
            *o++ = hex[c >> 4];
            *o++ = hex[c & 15];
        } else {
            *o++ = (char)c;
        }
    }
    *o = 0;
    return 0;
}

/* The Location of a redirect, resolved against the URL it came from. The result
 * is a malloc'd absolute URL, or NULL. */
static char *url_resolve(const url *base, const char *loc) {
    size_t base_len = strlen(base->host) + strlen(base->path) + 32;
    size_t ll = strlen(loc);
    char *out = malloc(base_len + ll + 8);
    if (!out)
        return NULL;
    const char *colon = strstr(loc, "://");
    if (colon && colon > loc) {
        int ok = 1;
        for (const char *q = loc; q < colon; q++)
            if (!((*q >= 'a' && *q <= 'z') || (*q >= 'A' && *q <= 'Z') || (*q >= '0' && *q <= '9') ||
                  *q == '+' || *q == '-' || *q == '.'))
                ok = 0;
        if (ok) {
            memcpy(out, loc, ll + 1);
            return out;
        }
    }
    int v6 = strchr(base->host, ':') != NULL;
    int deflt = base->tls ? 443 : 80;
    char origin[320];
    if (base->port == deflt)
        snprintf(origin, sizeof origin, "%s://%s%s%s", base->tls ? "https" : "http", v6 ? "[" : "", base->host,
                 v6 ? "]" : "");
    else
        snprintf(origin, sizeof origin, "%s://%s%s%s:%d", base->tls ? "https" : "http", v6 ? "[" : "", base->host,
                 v6 ? "]" : "", base->port);
    if (loc[0] == '/' && loc[1] == '/') {
        snprintf(out, base_len + ll + 8, "%s:%s", base->tls ? "https" : "http", loc);
    } else if (loc[0] == '/') {
        snprintf(out, base_len + ll + 8, "%s%s", origin, loc);
    } else if (loc[0] == '?') {
        size_t pl = strcspn(base->path, "?");
        snprintf(out, base_len + ll + 8, "%s%.*s%s", origin, (int)pl, base->path, loc);
    } else {
        size_t pl = strcspn(base->path, "?");
        const char *slash = NULL;
        for (size_t i = 0; i < pl; i++)
            if (base->path[i] == '/')
                slash = base->path + i;
        size_t dl = slash ? (size_t)(slash - base->path) + 1 : 1;
        snprintf(out, base_len + ll + 8, "%s%.*s%s", origin, (int)dl, base->path, loc);
    }
    return out;
}

/* ---- root certificates --------------------------------------------------- */

static pthread_mutex_t roots_mu = PTHREAD_MUTEX_INITIALIZER;
static int psa_ready;

#if !SYSTEM_TRUST
static mbedtls_x509_crt roots;
static int roots_loaded;

#ifdef __ANDROID__
/* Android keeps its roots as one PEM file per certificate, named by hash
 * ("HASH.0", a copy and not a link), in the conscrypt APEX (Android 14 and later,
 * updated by the Play system) and in /system (before that, and still present) */
static const char *const root_files[] = {NULL};
static const char *const root_dirs[] = {"/apex/com.android.conscrypt/cacerts", "/system/etc/security/cacerts",
                                        NULL};
#define ROOT_DIR_HAS_HASH_LINKS 0
#else
static const char *const root_files[] = {"/etc/ssl/certs/ca-certificates.crt",
                                         "/etc/pki/tls/certs/ca-bundle.crt",
                                         "/etc/ssl/ca-bundle.pem",
                                         "/etc/pki/tls/cacert.pem",
                                         "/etc/pki/ca-trust/extracted/pem/tls-ca-bundle.pem",
                                         "/etc/ssl/cert.pem",
                                         NULL};
static const char *const root_dirs[] = {"/etc/ssl/certs", "/etc/pki/tls/certs", NULL};
#define ROOT_DIR_HAS_HASH_LINKS 1
#endif

/* Reads a whole file into a malloc'd buffer with a NUL after it; NULL if it
 * cannot be read or is over 4 MiB. */
static char *slurp(const char *path, size_t *len) {
    int fd = open(path, O_RDONLY);
    if (fd < 0)
        return NULL;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > (4 << 20)) {
        close(fd);
        return NULL;
    }
    size_t n = (size_t)st.st_size;
    char *buf = malloc(n + 1);
    size_t got = 0;
    while (buf && got < n) {
        ssize_t r = read(fd, buf + got, n - got);
        if (r < 0 && errno == EINTR)
            continue;
        if (r <= 0)
            break;
        got += (size_t)r;
    }
    close(fd);
    if (!buf || got != n) {
        free(buf);
        return NULL;
    }
    buf[n] = 0;
    *len = n;
    return buf;
}

static int count_roots(void) {
    int n = 0;
    for (const mbedtls_x509_crt *c = &roots; c; c = c->next)
        if (c->version != 0)
            n++;
    return n;
}

/* Adds the PEM certificates of one file to roots; 1 if it added any. */
static int add_roots_file(const char *path) {
    size_t n;
    char *buf = slurp(path, &n);
    if (!buf)
        return 0;
    int before = count_roots();
    /* certificates it cannot parse are skipped, the rest are kept */
    mbedtls_x509_crt_parse(&roots, (const unsigned char *)buf, n + 1);
    free(buf);
    return count_roots() > before;
}

static int is_hash_link(const char *name) {
    int i;
    for (i = 0; i < 8; i++)
        if (!((name[i] >= '0' && name[i] <= '9') || (name[i] >= 'a' && name[i] <= 'f')))
            return 0;
    if (name[8] != '.' || !name[9])
        return 0;
    for (i = 9; name[i]; i++)
        if (name[i] < '0' || name[i] > '9')
            return 0;
    return 1;
}

static int add_roots_dir(const char *dir) {
    DIR *d = opendir(dir);
    if (!d)
        return 0;
    int any = 0;
    struct dirent *e;
    while ((e = readdir(d)) != NULL) {
        if (e->d_name[0] == '.' || (ROOT_DIR_HAS_HASH_LINKS && is_hash_link(e->d_name)))
            continue;
        char path[1024];
        if (snprintf(path, sizeof path, "%s/%s", dir, e->d_name) >= (int)sizeof path)
            continue;
        any |= add_roots_file(path);
    }
    closedir(d);
    return any;
}

/* The system's root certificates, loaded once (the first that exists of the
 * files, else the directories; SSL_CERT_FILE and SSL_CERT_DIR replace the
 * defaults). 0 if loaded, else E_SSL_CACERT_BADFILE. */
static int load_roots(void) {
    pthread_mutex_lock(&roots_mu);
    if (!roots_loaded) {
        mbedtls_x509_crt_init(&roots);
        const char *envf = getenv("SSL_CERT_FILE");
        const char *envd = getenv("SSL_CERT_DIR");
        int ok = 0;
        if (envf && *envf)
            ok = add_roots_file(envf);
        else
            for (size_t i = 0; !ok && root_files[i]; i++)
                ok = add_roots_file(root_files[i]);
        if (!ok && envd && *envd) {
            char *copy = strdup(envd);
            for (char *tok = copy, *next; copy && tok; tok = next) {
                next = strchr(tok, ':');
                if (next)
                    *next++ = 0;
                if (*tok)
                    ok |= add_roots_dir(tok);
            }
            free(copy);
        }
        for (size_t i = 0; !ok && !(envd && *envd) && root_dirs[i]; i++)
            ok = add_roots_dir(root_dirs[i]);
        roots_loaded = ok;
    }
    int ok = roots_loaded;
    pthread_mutex_unlock(&roots_mu);
    return ok ? 0 : E_SSL_CACERT_BADFILE;
}
#endif /* !SYSTEM_TRUST */

static int init_psa(void) {
    pthread_mutex_lock(&roots_mu);
    if (!psa_ready && psa_crypto_init() == PSA_SUCCESS)
        psa_ready = 1;
    int ok = psa_ready;
    pthread_mutex_unlock(&roots_mu);
    return ok;
}

/* ---- a connection ------------------------------------------------------- */

typedef struct conn {
    job *j;
    int fd;
    int tls;
    int timed_out;
    int err; /* the CURLcode of the last failure */
    mbedtls_ssl_context ssl;
    mbedtls_ssl_config conf;
    mbedtls_entropy_context entropy;
    mbedtls_ctr_drbg_context drbg;
    int tls_ready;
    unsigned char buf[PIECE];
    size_t pos, len;
} conn;

/* Waits until fd is ready for events: 1 ready, 0 deadline passed, -1 abandoned
 * or failed. */
static int wait_fd(conn *c, short events, uint64_t deadline) {
    for (;;) {
        if (job_aborted(c->j))
            return -1;
        uint64_t now = now_ms();
        long slice = 100;
        if (deadline) {
            if (now >= deadline) {
                c->timed_out = 1;
                return 0;
            }
            if (deadline - now < (uint64_t)slice)
                slice = (long)(deadline - now);
        }
        struct pollfd p = {c->fd, events, 0};
        int r = poll(&p, 1, (int)slice);
        if (r > 0)
            return 1;
        if (r < 0 && errno != EINTR)
            return -1;
    }
}

static int bio_send(void *ctx, const unsigned char *buf, size_t len) {
    conn *c = ctx;
    ssize_t n = send(c->fd, buf, len, MSG_NOSIGNAL);
    if (n >= 0)
        return (int)n;
    if (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR)
        return MBEDTLS_ERR_SSL_WANT_WRITE;
    return MBEDTLS_ERR_SSL_INTERNAL_ERROR;
}

static int bio_recv(void *ctx, unsigned char *buf, size_t len) {
    conn *c = ctx;
    ssize_t n = recv(c->fd, buf, len, 0);
    if (n > 0)
        return (int)n;
    if (n == 0)
        return MBEDTLS_ERR_SSL_CONN_EOF;
    if (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR)
        return MBEDTLS_ERR_SSL_WANT_READ;
    return MBEDTLS_ERR_SSL_INTERNAL_ERROR;
}

static void conn_close(conn *c) {
    if (c->tls_ready) {
        mbedtls_ssl_free(&c->ssl);
        mbedtls_ssl_config_free(&c->conf);
        mbedtls_ctr_drbg_free(&c->drbg);
        mbedtls_entropy_free(&c->entropy);
        c->tls_ready = 0;
    }
    if (c->fd >= 0)
        close(c->fd);
    c->fd = -1;
    c->pos = c->len = 0;
}

/* Fails with the CURLcode for the wait that ended: 28, or 7/56 when abandoned. */
static int wait_failed(conn *c, int r, int code) {
    c->err = r == 0 ? E_OPERATION_TIMEDOUT : code;
    return -1;
}

static int tcp_connect(conn *c, const url *u, uint64_t deadline) {
    char portstr[16];
    snprintf(portstr, sizeof portstr, "%d", u->port);
    struct addrinfo hints, *res = NULL;
    memset(&hints, 0, sizeof hints);
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    trace(c->j, "resolve-begin", u->host);
    int gai = getaddrinfo(u->host, portstr, &hints, &res);
    trace(c->j, "resolve-end", gai ? "failed" : "ok");
    if (gai != 0 || !res) {
        c->err = E_COULDNT_RESOLVE_HOST;
        return -1;
    }
    int n_addr = 0;
    for (struct addrinfo *a = res; a; a = a->ai_next)
        n_addr++;
    int idx = 0;
    c->err = E_COULDNT_CONNECT;
    for (struct addrinfo *a = res; a; a = a->ai_next, idx++) {
        int fd = socket(a->ai_family, a->ai_socktype, a->ai_protocol);
        if (fd < 0)
            continue;
        fcntl(fd, F_SETFD, FD_CLOEXEC);
        fcntl(fd, F_SETFL, fcntl(fd, F_GETFL, 0) | O_NONBLOCK);
        int one = 1;
        setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
#ifdef SO_NOSIGPIPE
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof one);
#endif
        c->fd = fd;
        int r = connect(fd, a->ai_addr, a->ai_addrlen);
        if (r != 0 && errno != EINPROGRESS) {
            close(fd);
            c->fd = -1;
            continue;
        }
        if (r != 0) {
            uint64_t limit = deadline ? deadline : now_ms() + CONNECT_CAP_MS;
            if (idx + 1 < n_addr && now_ms() + ATTEMPT_CAP_MS < limit)
                limit = now_ms() + ATTEMPT_CAP_MS;
            int w = wait_fd(c, POLLOUT, limit);
            int soerr = 0;
            socklen_t sl = sizeof soerr;
            if (w == 1 && (getsockopt(fd, SOL_SOCKET, SO_ERROR, &soerr, &sl) != 0 || soerr != 0))
                w = -2;
            if (w != 1) {
                close(fd);
                c->fd = -1;
                c->timed_out = 0;
                if (job_aborted(c->j))
                    break;
                if (deadline && now_ms() >= deadline) {
                    c->err = E_OPERATION_TIMEDOUT;
                    break;
                }
                continue;
            }
        }
        freeaddrinfo(res);
        c->err = 0;
        return 0;
    }
    freeaddrinfo(res);
    return -1;
}

#if SYSTEM_TRUST
/* The chain the server sent, handed to the OS with the name the URL gave. */
static int system_trusts(conn *c, const url *u) {
    const mbedtls_x509_crt *crt = mbedtls_ssl_get_peer_cert(&c->ssl);
    const unsigned char *der[16];
    size_t len[16];
    size_t n = 0;
    for (; crt && n < 16; crt = crt->next, n++) {
        der[n] = crt->raw.p;
        len[n] = crt->raw.len;
    }
    /* fails closed: no chain, a chain cut at 16, or no host name is not trusted */
    trace(c->j, "trust-begin", u->host);
    int trusted = n > 0 && !crt && u->host[0] && qbrt_http_apple_trust(der, len, n, u->host);
    trace(c->j, "trust-end", trusted ? "trusted" : "rejected");
    return trusted;
}
#endif

static int tls_handshake(conn *c, const url *u, uint64_t deadline) {
#if !SYSTEM_TRUST
    int rc = load_roots();
    if (rc) {
        c->err = rc;
        return -1;
    }
#endif
    trace(c->j, "tls-init-begin", NULL);
    if (!init_psa()) {
        c->err = E_SSL_CONNECT_ERROR;
        return -1;
    }
    mbedtls_ssl_init(&c->ssl);
    mbedtls_ssl_config_init(&c->conf);
    mbedtls_entropy_init(&c->entropy);
    mbedtls_ctr_drbg_init(&c->drbg);
    c->tls_ready = 1;
    if (mbedtls_ctr_drbg_seed(&c->drbg, mbedtls_entropy_func, &c->entropy, NULL, 0) != 0 ||
        mbedtls_ssl_config_defaults(&c->conf, MBEDTLS_SSL_IS_CLIENT, MBEDTLS_SSL_TRANSPORT_STREAM,
                                    MBEDTLS_SSL_PRESET_DEFAULT) != 0) {
        c->err = E_SSL_CONNECT_ERROR;
        return -1;
    }
    mbedtls_ssl_conf_min_tls_version(&c->conf, MBEDTLS_SSL_VERSION_TLS1_2);
#if SYSTEM_TRUST
    mbedtls_ssl_conf_authmode(&c->conf, MBEDTLS_SSL_VERIFY_NONE); /* system_trusts, after the handshake */
    mbedtls_ssl_conf_rng(&c->conf, mbedtls_ctr_drbg_random, &c->drbg);
#else
    mbedtls_ssl_conf_authmode(&c->conf, MBEDTLS_SSL_VERIFY_REQUIRED);
    mbedtls_ssl_conf_rng(&c->conf, mbedtls_ctr_drbg_random, &c->drbg);
    mbedtls_ssl_conf_ca_chain(&c->conf, &roots, NULL);
#endif
    if (mbedtls_ssl_setup(&c->ssl, &c->conf) != 0 || mbedtls_ssl_set_hostname(&c->ssl, u->host) != 0) {
        c->err = E_SSL_CONNECT_ERROR;
        return -1;
    }
    mbedtls_ssl_set_bio(&c->ssl, c, bio_send, bio_recv, NULL);
    trace(c->j, "handshake-begin", NULL);
    for (;;) {
        int r = mbedtls_ssl_handshake(&c->ssl);
        if (r == 0) {
#if SYSTEM_TRUST
            if (!system_trusts(c, u)) {
                c->err = E_PEER_FAILED_VERIFICATION;
                return -1;
            }
#endif
            return 0;
        }
        if (r == MBEDTLS_ERR_SSL_WANT_READ || r == MBEDTLS_ERR_SSL_WANT_WRITE) {
            int w = wait_fd(c, r == MBEDTLS_ERR_SSL_WANT_READ ? POLLIN : POLLOUT, deadline);
            if (w == 1)
                continue;
            return wait_failed(c, w, E_SSL_CONNECT_ERROR);
        }
        c->err = r == MBEDTLS_ERR_X509_CERT_VERIFY_FAILED ? E_PEER_FAILED_VERIFICATION : E_SSL_CONNECT_ERROR;
        return -1;
    }
}

/* Writes all of data. 0, or -1 with c->err. */
static int conn_send(conn *c, const char *data, size_t len, uint64_t deadline) {
    while (len > 0) {
        int n;
        if (c->tls) {
            n = mbedtls_ssl_write(&c->ssl, (const unsigned char *)data, len);
            if (n == MBEDTLS_ERR_SSL_WANT_READ || n == MBEDTLS_ERR_SSL_WANT_WRITE) {
                int w = wait_fd(c, n == MBEDTLS_ERR_SSL_WANT_READ ? POLLIN : POLLOUT, deadline);
                if (w == 1)
                    continue;
                return wait_failed(c, w, E_SEND_ERROR);
            }
            if (n < 0) {
                c->err = E_SEND_ERROR;
                return -1;
            }
        } else {
            ssize_t s = send(c->fd, data, len, MSG_NOSIGNAL);
            if (s < 0) {
                if (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR) {
                    int w = wait_fd(c, POLLOUT, deadline);
                    if (w == 1)
                        continue;
                    return wait_failed(c, w, E_SEND_ERROR);
                }
                c->err = E_SEND_ERROR;
                return -1;
            }
            n = (int)s;
        }
        data += n;
        len -= (size_t)n;
    }
    return 0;
}

/* Refills the read buffer. 1 data, 0 end of the connection, -1 failure (c->err). */
static int conn_fill(conn *c, uint64_t deadline) {
    c->pos = c->len = 0;
    for (;;) {
        int n;
        if (c->tls) {
            n = mbedtls_ssl_read(&c->ssl, c->buf, sizeof c->buf);
            if (n == MBEDTLS_ERR_SSL_WANT_READ || n == MBEDTLS_ERR_SSL_WANT_WRITE) {
                int w = wait_fd(c, n == MBEDTLS_ERR_SSL_WANT_READ ? POLLIN : POLLOUT, deadline);
                if (w == 1)
                    continue;
                return wait_failed(c, w, E_RECV_ERROR);
            }
            if (n == 0 || n == MBEDTLS_ERR_SSL_PEER_CLOSE_NOTIFY || n == MBEDTLS_ERR_SSL_CONN_EOF)
                return 0;
            if (n < 0) {
                c->err = E_RECV_ERROR;
                return -1;
            }
        } else {
            ssize_t r = recv(c->fd, c->buf, sizeof c->buf, 0);
            if (r < 0) {
                if (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR) {
                    int w = wait_fd(c, POLLIN, deadline);
                    if (w == 1)
                        continue;
                    return wait_failed(c, w, E_RECV_ERROR);
                }
                c->err = E_RECV_ERROR;
                return -1;
            }
            if (r == 0)
                return 0;
            n = (int)r;
        }
        c->len = (size_t)n;
        return 1;
    }
}

/* One line, with its LF (and CR if sent), into line. 1 ok, 0 end with nothing
 * read, 2 end inside a line, -1 failure. */
static int read_line(conn *c, char *line, size_t cap, size_t *out_len, uint64_t deadline) {
    size_t n = 0;
    for (;;) {
        if (c->pos >= c->len) {
            int f = conn_fill(c, deadline);
            if (f < 0)
                return -1;
            if (f == 0) {
                *out_len = n;
                return n == 0 ? 0 : 2;
            }
        }
        char ch = (char)c->buf[c->pos++];
        if (n + 1 >= cap) {
            c->err = E_RECV_ERROR;
            return -1;
        }
        line[n++] = ch;
        if (ch == '\n') {
            line[n] = 0;
            *out_len = n;
            return 1;
        }
    }
}

/* ---- one transfer -------------------------------------------------------- */

static int ieq_prefix(const char *line, const char *name) {
    size_t n = strlen(name);
    return strncasecmp(line, name, n) == 0 && line[n] == ':';
}

typedef struct request_state {
    int is_post;
    const char *body;
    size_t body_len;
    int strip_auth; /* after a redirect to another origin */
} request_state;

static int header_is(const char *h, const char *name) { return ieq_prefix(h, name); }

static char *build_request(const job *j, const url *u, const request_state *rs, size_t *out_len) {
    int user_accept = 0, user_ctype = 0, user_host = 0;
    size_t cap = 256 + strlen(u->path) + strlen(u->host);
    for (int i = 0; i < j->n_headers; i++) {
        const char *h = j->headers[i];
        if (rs->strip_auth && (header_is(h, "Authorization") || header_is(h, "Cookie") ||
                               header_is(h, "Proxy-Authorization")))
            continue;
        cap += strlen(h) + 2;
        if (header_is(h, "Accept"))
            user_accept = 1;
        else if (header_is(h, "Content-Type"))
            user_ctype = 1;
        else if (header_is(h, "Host"))
            user_host = 1;
    }
    char *r = malloc(cap + 128);
    if (!r)
        return NULL;
    int v6 = strchr(u->host, ':') != NULL;
    int deflt = u->tls ? 443 : 80;
    size_t n = (size_t)sprintf(r, "%s %s HTTP/1.1\r\n", rs->is_post ? "POST" : "GET", u->path);
    if (!user_host) {
        if (u->port == deflt)
            n += (size_t)sprintf(r + n, "Host: %s%s%s\r\n", v6 ? "[" : "", u->host, v6 ? "]" : "");
        else
            n += (size_t)sprintf(r + n, "Host: %s%s%s:%d\r\n", v6 ? "[" : "", u->host, v6 ? "]" : "", u->port);
    }
    /* a Host of the caller's takes the place of the default one, before Accept (libcurl) */
    for (int i = 0; i < j->n_headers; i++) {
        const char *h = j->headers[i];
        size_t hl = strlen(h);
        if (header_is(h, "Host") && hl > 0 && h[hl - 1] != ':')
            n += (size_t)sprintf(r + n, "%s\r\n", h);
    }
    if (!user_accept)
        n += (size_t)sprintf(r + n, "Accept: */*\r\n");
    for (int i = 0; i < j->n_headers; i++) {
        const char *h = j->headers[i];
        size_t hl = strlen(h);
        if (rs->strip_auth && (header_is(h, "Authorization") || header_is(h, "Cookie") ||
                               header_is(h, "Proxy-Authorization")))
            continue;
        if (hl > 0 && h[hl - 1] == ':') /* "Name:" removes the header, as in libcurl */
            continue;
        if (header_is(h, "Host"))
            continue;
        n += (size_t)sprintf(r + n, "%s\r\n", h);
    }
    if (rs->is_post) {
        n += (size_t)sprintf(r + n, "Content-Length: %lu\r\n", (unsigned long)rs->body_len);
        if (!user_ctype)
            n += (size_t)sprintf(r + n, "Content-Type: application/x-www-form-urlencoded\r\n");
    }
    n += (size_t)sprintf(r + n, "\r\n");
    *out_len = n;
    return r;
}

static int is_redirect(long status) {
    return status == 301 || status == 302 || status == 303 || status == 307 || status == 308;
}

/* Reads the body of a response: chunked, Content-Length or until the end of the
 * connection; delivers it unless discard. 0 or the CURLcode. */
static int read_body(job *j, conn *c, int chunked, long long clen, int discard, uint64_t deadline) {
    if (chunked) {
        for (;;) {
            char line[256];
            size_t ll;
            int r = read_line(c, line, sizeof line, &ll, deadline);
            if (r < 0)
                return c->err;
            if (r != 1)
                return E_PARTIAL_FILE;
            char *end;
            unsigned long long sz = strtoull(line, &end, 16);
            if (end == line || (*end != '\r' && *end != '\n' && *end != ';' && *end != ' '))
                return E_RECV_ERROR;
            if (sz == 0) {
                for (;;) { /* trailers go to the header sink */
                    char tl[8192];
                    size_t tn;
                    r = read_line(c, tl, sizeof tl, &tn, deadline);
                    if (r < 0)
                        return c->err;
                    if (r != 1)
                        return E_PARTIAL_FILE;
                    if (tn <= 2)
                        return 0; /* libcurl does not pass the empty line that ends the trailers */
                    if (!discard && emit(j, 1, tl, tn) < 0)
                        return E_RECV_ERROR;
                }
            }
            while (sz > 0) {
                if (c->pos >= c->len) {
                    int f = conn_fill(c, deadline);
                    if (f < 0)
                        return c->err;
                    if (f == 0)
                        return E_PARTIAL_FILE;
                }
                size_t take = c->len - c->pos;
                if (take > sz)
                    take = (size_t)sz;
                if (!discard && emit(j, 0, (const char *)c->buf + c->pos, take) < 0)
                    return E_RECV_ERROR;
                c->pos += take;
                sz -= take;
            }
            r = read_line(c, line, sizeof line, &ll, deadline); /* the CR LF after the data */
            if (r < 0)
                return c->err;
            if (r != 1)
                return E_PARTIAL_FILE;
        }
    }
    long long left = clen;
    for (;;) {
        if (clen >= 0 && left == 0)
            return 0;
        if (c->pos >= c->len) {
            int f = conn_fill(c, deadline);
            if (f < 0)
                return c->err;
            if (f == 0)
                return clen >= 0 ? E_PARTIAL_FILE : 0;
        }
        size_t take = c->len - c->pos;
        if (clen >= 0 && (long long)take > left)
            take = (size_t)left;
        if (!discard && emit(j, 0, (const char *)c->buf + c->pos, take) < 0)
            return E_RECV_ERROR;
        c->pos += take;
        if (clen >= 0)
            left -= (long long)take;
    }
}

static void finish(job *j, int result, long status) {
    pthread_mutex_lock(&j->mu);
    if (!j->fin) {
        j->result = result;
        j->fin = 1;
    }
    if (status)
        j->status = status;
    pthread_mutex_unlock(&j->mu);
}

static void set_status(job *j, long status) {
    pthread_mutex_lock(&j->mu);
    j->status = status;
    pthread_mutex_unlock(&j->mu);
}

static int transfer(job *j) {
    url u;
    int rc = url_parse(j->url, &u);
    if (rc)
        return rc;
    request_state rs = {j->is_post, j->body, j->body_len, 0};
    int redirects = 0;
    conn *c = calloc(1, sizeof *c);
    if (!c) {
        url_free(&u);
        return E_RECV_ERROR;
    }
    c->j = j;
    c->fd = -1;
    trace(j, "start", j->url);
    for (;;) {
        c->err = 0;
        c->timed_out = 0;
        uint64_t deadline = j->deadline_ms;
        if (tcp_connect(c, &u, deadline) != 0) {
            rc = c->err ? c->err : E_COULDNT_CONNECT;
            break;
        }
        c->tls = u.tls;
        trace(j, "connected", NULL);
        if (u.tls && tls_handshake(c, &u, deadline) != 0) {
            trace(j, "handshake-failed", NULL);
            rc = c->err;
            break;
        }
        trace(j, "handshake-done", NULL);
        size_t rl;
        char *req = build_request(j, &u, &rs, &rl);
        if (!req) {
            rc = E_SEND_ERROR;
            break;
        }
        int sr = conn_send(c, req, rl, deadline);
        free(req);
        if (sr == 0 && rs.is_post && rs.body_len)
            sr = conn_send(c, rs.body, rs.body_len, deadline);
        if (sr != 0) {
            rc = c->err;
            break;
        }
        /* the response: any number of 1xx heads, then the final one */
        long status = 0;
        int chunked = 0;
        long long clen = -1;
        char *location = NULL;
        int got_any = 0;
        for (;;) {
            char line[65536];
            size_t ll;
            int r = read_line(c, line, sizeof line, &ll, deadline);
            if (r < 0) {
                rc = c->err;
                goto out;
            }
            if (r != 1) {
                rc = got_any ? E_RECV_ERROR : E_GOT_NOTHING;
                goto out;
            }
            got_any = 1;
            if (strncmp(line, "HTTP/", 5) != 0 || ll < 12 || line[8] != ' ') {
                rc = E_UNSUPPORTED_PROTOCOL; /* libcurl: HTTP/0.9 is not allowed */
                goto out;
            }
            status = strtol(line + 9, NULL, 10);
            set_status(j, status);
            chunked = 0;
            clen = -1;
            free(location);
            location = NULL;
            if (emit(j, 1, line, ll) < 0) {
                rc = E_RECV_ERROR;
                goto out;
            }
            for (;;) {
                r = read_line(c, line, sizeof line, &ll, deadline);
                if (r < 0) {
                    rc = c->err;
                    goto out;
                }
                if (r != 1) {
                    rc = E_RECV_ERROR;
                    goto out;
                }
                if (emit(j, 1, line, ll) < 0) {
                    rc = E_RECV_ERROR;
                    goto out;
                }
                if (ll <= 2 && (line[0] == '\n' || line[0] == '\r'))
                    break;
                if (ieq_prefix(line, "Content-Length")) {
                    clen = strtoll(line + 15, NULL, 10);
                } else if (ieq_prefix(line, "Transfer-Encoding")) {
                    char *v = line + 18;
                    for (char *q = v; *q; q++)
                        *q = (char)lower((unsigned char)*q);
                    if (strstr(v, "chunked"))
                        chunked = 1;
                } else if (ieq_prefix(line, "Location")) {
                    char *v = line + 9;
                    while (*v == ' ' || *v == '\t')
                        v++;
                    size_t vl = strlen(v);
                    while (vl > 0 && (v[vl - 1] == '\r' || v[vl - 1] == '\n' || v[vl - 1] == ' '))
                        vl--;
                    free(location);
                    location = malloc(vl + 1);
                    if (location) {
                        memcpy(location, v, vl);
                        location[vl] = 0;
                    }
                }
            }
            if (status >= 100 && status < 200 && status != 101)
                continue;
            break;
        }
        int no_body = status == 204 || status == 304 || (status >= 100 && status < 200);
        if (j->fail_on_error && status >= 400) {
            free(location);
            rc = E_HTTP_RETURNED_ERROR;
            break;
        }
        if (j->follow && is_redirect(status) && location) {
            if (redirects >= MAX_REDIRS) {
                free(location);
                rc = E_TOO_MANY_REDIRECTS;
                break;
            }
            char *next = url_resolve(&u, location);
            free(location);
            if (!next) {
                rc = E_URL_MALFORMAT;
                break;
            }
            url nu;
            rc = url_parse(next, &nu);
            free(next);
            if (rc)
                break;
            if (nu.tls != u.tls || nu.port != u.port || strcasecmp(nu.host, u.host) != 0)
                rs.strip_auth = 1;
            if (status != 307 && status != 308 && rs.is_post) {
                rs.is_post = 0;
                rs.body = NULL;
                rs.body_len = 0;
            }
            url_free(&u);
            u = nu;
            conn_close(c);
            redirects++;
            continue;
        }
        free(location);
        rc = no_body ? 0 : read_body(j, c, chunked, clen, 0, deadline);
        break;
    out:
        free(location);
        break;
    }
    conn_close(c);
    free(c);
    url_free(&u);
    return rc;
}

static void *worker(void *arg) {
    job *j = arg;
    int rc = transfer(j);
    finish(j, rc, 0);
    job_unref(j);
    return NULL;
}

/* ---- platform.h section 5 ---------------------------------------------- */

static xfer *get(int handle) {
    if (handle < 0 || handle >= n_xfers)
        return NULL;
    return xfers[handle];
}

static char *dup_n(const char *s, size_t n) {
    char *d = malloc(n + 1);
    if (d) {
        memcpy(d, s, n);
        d[n] = 0;
    }
    return d;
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
    job *j = calloc(1, sizeof *j);
    if (!x || !j) {
        free(x);
        free(j);
        return -1;
    }
    pthread_mutex_init(&j->mu, NULL);
    j->refs = 2;
    j->url = dup_n(req->url, strlen(req->url));
    j->headers = req->n_headers > 0 ? calloc((size_t)req->n_headers, sizeof *j->headers) : NULL;
    int ok = j->url && (req->n_headers == 0 || j->headers);
    for (int i = 0; ok && i < req->n_headers; i++) {
        j->headers[i] = dup_n(req->headers[i], strlen(req->headers[i]));
        j->n_headers = i + 1;
        ok = j->headers[i] != NULL;
    }
    if (ok && req->post_body) {
        j->is_post = 1;
        j->body_len = req->post_len;
        j->body = dup_n(req->post_body, req->post_len);
        ok = j->body != NULL;
    }
    j->follow = req->follow_redirects;
    j->fail_on_error = req->fail_on_error;
    if (req->timeout_s > 0)
        j->deadline_ms = now_ms() + (uint64_t)req->timeout_s * 1000u;
    pthread_t t;
    pthread_attr_t attr;
    pthread_attr_init(&attr);
    pthread_attr_setdetachstate(&attr, PTHREAD_CREATE_DETACHED);
    int started = ok && pthread_create(&t, &attr, worker, j) == 0;
    pthread_attr_destroy(&attr);
    if (!started) {
        j->refs = 0;
        job_free(j);
        free(x);
        return -1;
    }
    x->j = j;
    x->req = *req;
    xfers[h] = x;
    return h;
}

int qbrt_plat_http_poll(int handle, int *result, long *status) {
    xfer *x = get(handle);
    if (!x) {
        *result = 56;
        *status = 0;
        return 1;
    }
    job *j = x->j;
    pthread_mutex_lock(&j->mu);
    if (!j->fin && j->deadline_ms && now_ms() >= j->deadline_ms) {
        j->result = E_OPERATION_TIMEDOUT;
        j->fin = 1;
        j->abort = 1;
    }
    piece *p = j->head;
    j->head = j->tail = NULL;
    j->queued = 0;
    int fin = j->fin;
    *result = j->result;
    *status = fin ? j->status : 0;
    pthread_mutex_unlock(&j->mu);
    while (p) {
        piece *n = p->next;
        qbrt_http_sink sink = p->header ? x->req.on_header : x->req.on_body;
        if (sink)
            sink(x->req.ctx, p->data, p->len);
        free(p);
        p = n;
    }
    return fin;
}

void qbrt_plat_http_end(int handle) {
    xfer *x = get(handle);
    if (!x)
        return;
    pthread_mutex_lock(&x->j->mu);
    x->j->abort = 1;
    pthread_mutex_unlock(&x->j->mu);
    job_unref(x->j);
    free(x);
    xfers[handle] = NULL;
}

const char *qbrt_plat_http_strerror(int result) { return qbrt_http_curl_strerror(result); }
