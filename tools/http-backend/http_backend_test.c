/*
 * The HTTP backends of platform.h section 5, driven directly (no program, no QB
 * library) against a scripted HTTP/1.1 server on 127.0.0.1 that runs inside this
 * process. Every case prints the request as the server received it, then what the
 * backend reported: result, status, header lines and body. scripts/http-backend-test.sh
 * builds this file with the libcurl backend (make HTTP=curl) and with the Mbed TLS
 * backend (make HTTP=mbedtls) and requires the two outputs to be equal, so libcurl is the
 * oracle for the request a client writes, the framing it accepts, redirects (which SSS's
 * calls never follow, so tools/sss-http cannot reach them) and the CURLcodes
 * (docs/adr/1505-*.md). TLS is checked by the HTTPS probe of scripts/sss-http-test.sh.
 *
 * usage: http_backend_test PORT      (PORT and PORT+1 on 127.0.0.1; PORT+1 stays closed)
 */
#define _XOPEN_SOURCE 700
#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

#include "../../runtime/platform.h"

static int listen_fd;
static int server_port;
static char seen[8192]; /* the last request, raw */
static size_t seen_len;
static pthread_mutex_t seen_mu = PTHREAD_MUTEX_INITIALIZER;

static void send_all(int fd, const char *s, size_t n) {
    while (n > 0) {
        ssize_t w = send(fd, s, n, MSG_NOSIGNAL);
        if (w <= 0)
            return;
        s += w;
        n -= (size_t)w;
    }
}

static void send_str(int fd, const char *s) { send_all(fd, s, strlen(s)); }

static void respond(int fd, const char *target, const char *request, size_t req_len) {
    char buf[512];
    (void)req_len;
    if (!strcmp(target, "/ok")) {
        send_str(fd, "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 5\r\nConnection: close\r\n\r\nhello");
    } else if (!strcmp(target, "/echo")) {
        snprintf(buf, sizeof buf, "HTTP/1.1 200 OK\r\nContent-Length: %zu\r\nConnection: close\r\n\r\n", strlen(request));
        send_str(fd, buf);
        send_str(fd, request);
    } else if (!strcmp(target, "/chunked")) {
        send_str(fd, "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n2\r\nab\r\n3;x=y\r\ncde\r\n0\r\n\r\n");
    } else if (!strcmp(target, "/trailer")) {
        send_str(fd, "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n2\r\nab\r\n0\r\nX-Trailer: 1\r\n\r\n");
    } else if (!strcmp(target, "/chunked-cut")) {
        send_str(fd, "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n5\r\nab");
    } else if (!strcmp(target, "/chunked-bad")) {
        send_str(fd, "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\nzz\r\nab\r\n0\r\n\r\n");
    } else if (!strcmp(target, "/closedelim")) {
        send_str(fd, "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n\r\nuntil the close");
    } else if (!strcmp(target, "/empty")) {
        /* closes without a byte */
    } else if (!strcmp(target, "/truncated")) {
        send_str(fd, "HTTP/1.1 200 OK\r\nContent-Length: 10\r\nConnection: close\r\n\r\nabc");
    } else if (!strncmp(target, "/redirect/", 10)) {
        int n = atoi(target + 10);
        if (n > 0)
            snprintf(buf, sizeof buf, "HTTP/1.1 302 Found\r\nLocation: /redirect/%d\r\nContent-Length: 3\r\nConnection: close\r\n\r\nmov", n - 1);
        else
            snprintf(buf, sizeof buf, "HTTP/1.1 200 OK\r\nContent-Length: 4\r\nConnection: close\r\n\r\ndone");
        send_str(fd, buf);
    } else if (!strcmp(target, "/to-echo-301") || !strcmp(target, "/to-echo-302") || !strcmp(target, "/to-echo-303") ||
               !strcmp(target, "/to-echo-307") || !strcmp(target, "/to-echo-308")) {
        snprintf(buf, sizeof buf, "HTTP/1.1 %.3s Moved\r\nLocation: /echo\r\nContent-Length: 0\r\nConnection: close\r\n\r\n",
                 target + 9);
        send_str(fd, buf);
    } else if (!strcmp(target, "/dir/start")) {
        send_str(fd, "HTTP/1.1 302 Found\r\nLocation: next?x=1\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
    } else if (!strcmp(target, "/dir/up")) {
        send_str(fd, "HTTP/1.1 302 Found\r\nLocation: /ok\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
    } else if (!strcmp(target, "/dir/next?x=1")) {
        send_str(fd, "HTTP/1.1 200 OK\r\nContent-Length: 4\r\nConnection: close\r\n\r\nnext");
    } else if (!strcmp(target, "/absolute")) {
        snprintf(buf, sizeof buf, "HTTP/1.1 301 Moved\r\nLocation: http://127.0.0.1:%d/ok\r\nContent-Length: 0\r\nConnection: close\r\n\r\n",
                 server_port);
        send_str(fd, buf);
    } else if (!strcmp(target, "/other-scheme")) {
        send_str(fd, "HTTP/1.1 302 Found\r\nLocation: gopher://127.0.0.1/\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
    } else if (!strcmp(target, "/404")) {
        send_str(fd, "HTTP/1.1 404 Not Found\r\nContent-Length: 2\r\nConnection: close\r\n\r\nnf");
    } else if (!strcmp(target, "/500")) {
        send_str(fd, "HTTP/1.1 500 Internal Server Error\r\nContent-Length: 3\r\nConnection: close\r\n\r\nerr");
    } else if (!strcmp(target, "/204")) {
        send_str(fd, "HTTP/1.1 204 No Content\r\nConnection: close\r\n\r\n");
    } else if (!strcmp(target, "/100")) {
        send_str(fd, "HTTP/1.1 100 Continue\r\n\r\nHTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok");
    } else if (!strcmp(target, "/slow")) {
        struct timespec ts = {3, 0};
        nanosleep(&ts, NULL);
        send_str(fd, "HTTP/1.1 200 OK\r\nContent-Length: 4\r\nConnection: close\r\n\r\nlate");
    } else if (!strcmp(target, "/weird")) {
        send_str(fd, "not http at all\r\n\r\n");
    } else if (!strcmp(target, "/big")) {
        char blk[1000];
        memset(blk, 'x', sizeof blk);
        send_str(fd, "HTTP/1.1 200 OK\r\nContent-Length: 200000\r\nConnection: close\r\n\r\n");
        for (int i = 0; i < 200; i++)
            send_all(fd, blk, sizeof blk);
    } else {
        send_str(fd, "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
    }
}

static void *server(void *arg) {
    (void)arg;
    for (;;) {
        int fd = accept(listen_fd, NULL, NULL);
        if (fd < 0)
            return NULL;
        char req[8192];
        size_t n = 0, head_end = 0;
        long want = 0;
        while (n < sizeof req - 1) {
            ssize_t r = recv(fd, req + n, sizeof req - 1 - n, 0);
            if (r <= 0)
                break;
            n += (size_t)r;
            req[n] = 0;
            char *he = strstr(req, "\r\n\r\n");
            if (he && !head_end) {
                head_end = (size_t)(he - req) + 4;
                const char *cl = strstr(req, "Content-Length: ");
                want = cl && cl < he ? atol(cl + 16) : 0;
            }
            if (head_end && n >= head_end + (size_t)want)
                break;
        }
        req[n] = 0;
        pthread_mutex_lock(&seen_mu);
        memcpy(seen, req, n + 1);
        seen_len = n;
        pthread_mutex_unlock(&seen_mu);
        char target[256] = "";
        sscanf(req, "%*s %255s", target);
        respond(fd, target, req, n);
        close(fd);
    }
}

typedef struct sinks {
    char hdr[16384];
    size_t nh;
    char body[300000];
    size_t nb;
} sinks;

static void on_body(void *ctx, const char *d, size_t n) {
    sinks *s = ctx;
    if (s->nb + n <= sizeof s->body)
        memcpy(s->body + s->nb, d, n);
    s->nb += n;
}

static void on_header(void *ctx, const char *d, size_t n) {
    sinks *s = ctx;
    if (s->nh + n <= sizeof s->hdr)
        memcpy(s->hdr + s->nh, d, n);
    s->nh += n;
}

static void show(const char *label, const char *d, size_t n) {
    printf("%s [", label);
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)d[i];
        if (c == '\r')
            printf("<CR>");
        else if (c == '\n')
            printf("<LF>\n");
        else if (c < 32 || c > 126)
            printf("<%d>", c);
        else
            putchar(c);
    }
    printf("]\n");
}

static void run(const char *name, const char *url, const char *post, int follow, int fail, long timeout_s,
                const char *const *headers, int n_headers) {
    static sinks s;
    memset(&s, 0, sizeof s);
    qbrt_http_request r;
    memset(&r, 0, sizeof r);
    r.url = url;
    r.headers = headers;
    r.n_headers = n_headers;
    r.post_body = post;
    r.post_len = post ? strlen(post) : 0;
    r.timeout_s = timeout_s;
    r.follow_redirects = follow;
    r.fail_on_error = fail;
    r.on_body = on_body;
    r.on_header = on_header;
    r.ctx = &s;
    pthread_mutex_lock(&seen_mu);
    seen_len = 0;
    seen[0] = 0;
    pthread_mutex_unlock(&seen_mu);
    printf("--- %s\n", name);
    int h = qbrt_plat_http_start(&r);
    printf("start %s\n", h >= 0 ? "ok" : "failed");
    if (h < 0)
        return;
    int res = -1;
    long st = 0;
    time_t t0 = time(NULL);
    while (!qbrt_plat_http_poll(h, &res, &st) && time(NULL) - t0 < 20) {
        struct timespec ts = {0, 2000000};
        nanosleep(&ts, NULL);
    }
    printf("result %d\nstatus %ld\n", res, st);
    qbrt_plat_http_end(h);
    pthread_mutex_lock(&seen_mu);
    show("request", seen, seen_len);
    pthread_mutex_unlock(&seen_mu);
    show("headers", s.hdr, s.nh);
    if (s.nb > 1000)
        printf("body length %zu\n", s.nb);
    else
        show("body", s.body, s.nb);
}

int main(int argc, char **argv) {
    if (argc < 2)
        return 2;
    int port = atoi(argv[1]);
    server_port = port;
    listen_fd = socket(AF_INET, SOCK_STREAM, 0);
    int one = 1;
    setsockopt(listen_fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    struct sockaddr_in a;
    memset(&a, 0, sizeof a);
    a.sin_family = AF_INET;
    a.sin_port = htons((unsigned short)port);
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (bind(listen_fd, (struct sockaddr *)&a, sizeof a) != 0 || listen(listen_fd, 16) != 0) {
        perror("bind");
        return 2;
    }
    pthread_t t;
    pthread_create(&t, NULL, server, NULL);

    char u[256];
    char url[300];
#define URL(path) (snprintf(url, sizeof url, "http://127.0.0.1:%d%s", port, path), url)
    const char *sss_get[] = {"Accept: application/json", "apikey: k", "Authorization: Bearer k"};
    const char *sss_post[] = {"Content-Type: application/json", "apikey: k", "Authorization: Bearer k",
                              "Prefer: return=minimal"};
    const char *plain[] = {"X-One: 1"};
    const char *drop[] = {"Accept:", "X-Two: 2"};
    const char *host[] = {"Host: example.test"};

    qbrt_plat_http_available();
    printf("available %d\n", qbrt_plat_http_available());
    run("GET ok, SSS's headers", URL("/ok"), NULL, 0, 0, 10, sss_get, 3);
    run("POST ok, SSS's headers", URL("/echo"), "{\"a\":1}", 0, 1, 5, sss_post, 4);
    run("POST ok, no headers", URL("/echo"), "a=b", 0, 0, 0, NULL, 0);
    run("POST empty body", URL("/echo"), "", 0, 0, 0, NULL, 0);
    run("GET custom headers", URL("/echo"), NULL, 0, 0, 0, plain, 1);
    run("GET header removed", URL("/echo"), NULL, 0, 0, 0, drop, 2);
    run("GET own Host", URL("/echo"), NULL, 0, 0, 0, host, 1);
    run("GET query", URL("/echo?x=1&y=two"), NULL, 0, 0, 0, NULL, 0);
    run("GET chunked", URL("/chunked"), NULL, 0, 0, 0, NULL, 0);
    run("GET chunked with a trailer", URL("/trailer"), NULL, 0, 0, 0, NULL, 0);
    run("GET chunked cut short", URL("/chunked-cut"), NULL, 0, 0, 0, NULL, 0);
    run("GET chunked, bad size", URL("/chunked-bad"), NULL, 0, 0, 0, NULL, 0);
    run("GET close-delimited", URL("/closedelim"), NULL, 0, 0, 0, NULL, 0);
    run("GET empty reply", URL("/empty"), NULL, 0, 0, 0, NULL, 0);
    run("GET truncated body", URL("/truncated"), NULL, 0, 0, 0, NULL, 0);
    run("GET not HTTP", URL("/weird"), NULL, 0, 0, 0, NULL, 0);
    run("GET 204", URL("/204"), NULL, 0, 0, 0, NULL, 0);
    run("GET 100 then 200", URL("/100"), NULL, 0, 0, 0, NULL, 0);
    run("GET 404", URL("/404"), NULL, 0, 0, 0, NULL, 0);
    run("GET 404 fail_on_error", URL("/404"), NULL, 0, 1, 0, NULL, 0);
    run("POST 500 fail_on_error", URL("/500"), "{}", 0, 1, 5, sss_post, 4);
    run("GET big body", URL("/big"), NULL, 0, 0, 0, NULL, 0);
    run("GET slow, 1 s limit", URL("/slow"), NULL, 0, 0, 1, NULL, 0);
    run("GET redirect/3, not followed", URL("/redirect/3"), NULL, 0, 0, 0, NULL, 0);
    run("GET redirect/3, followed", URL("/redirect/3"), NULL, 1, 0, 0, NULL, 0);
    run("GET redirect/30, followed", URL("/redirect/30"), NULL, 1, 0, 0, NULL, 0);
    run("GET redirect/31, followed (47)", URL("/redirect/31"), NULL, 1, 0, 0, NULL, 0);
    run("GET relative redirect", URL("/dir/start"), NULL, 1, 0, 0, NULL, 0);
    run("GET absolute redirect", URL("/absolute"), NULL, 1, 0, 0, NULL, 0);
    run("GET redirect to another scheme", URL("/other-scheme"), NULL, 1, 0, 0, NULL, 0);
    static const char *const codes[] = {"301", "302", "303", "307", "308"};
    for (int i = 0; i < 5; i++) {
        snprintf(u, sizeof u, "/to-echo-%s", codes[i]);
        char label[64];
        snprintf(label, sizeof label, "POST redirect %s, followed", codes[i]);
        run(label, URL(u), "{\"p\":1}", 1, 0, 0, sss_post, 4);
    }
    run("GET unsupported scheme", "nosuch://127.0.0.1/", NULL, 0, 0, 0, NULL, 0);
    run("GET no host", "http:///x", NULL, 0, 0, 0, NULL, 0);
    run("GET bad port", "http://127.0.0.1:99999/x", NULL, 0, 0, 0, NULL, 0);
    snprintf(u, sizeof u, "http://127.0.0.1:%d/x", port + 1);
    run("GET refused", u, NULL, 0, 0, 5, NULL, 0);
    run("GET unresolved host", "http://nosuch.invalid/x", NULL, 0, 0, 5, NULL, 0);
    return 0;
}
