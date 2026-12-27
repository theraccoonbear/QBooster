/*
 * tls_relay: the HTTPS and scenario server in front of SSS's HTTP mock
 * (scripts/sss-http-test.sh, docs/adr/1465-*.md). Test tool only: its TLS
 * comes from the dev image's OpenSSL and is independent of every runtime
 * backend under test.
 *
 * usage: tls_relay (--mock PORT | --builtin-mock) [--good-port PORT] [--max-secs N]
 *                  --listen plain:PORT | --listen tls:PORT:CERT:KEY ...
 *
 * Every listener serves the same routes, over plain TCP or TLS (no ALPN, so
 * HTTP/1.1). The routes below are the scenarios; any other request is passed
 * to the mock on 127.0.0.1:PORT and its answer returned unchanged. With
 * --builtin-mock the relay answers the mock's routes itself, byte for byte as
 * SSS's tools/http_mock_server.bas does, for hosts that cannot build the mock
 * (it needs qb64pe): POST /fast, /fail and /slow/MS, GET /get_ok and
 * /requests (always []), DELETE /requests, 404 otherwise.
 *
 *   /echo             200, the request exactly as received (head and body)
 *   /redirect/N       302 to /redirect/N-1; /redirect/0 is 200 "landed"
 *   /to-https/N       302 to https://localhost:GOODPORT/redirect/N
 *   /chunked          200, Transfer-Encoding: chunked, five chunks
 *   /closedelim       200 with neither Content-Length nor chunking, then close
 *   /empty            closes the connection without a reply
 *   /truncated        Content-Length 100, ten bytes, then close
 *
 * A plain listener answers a TLS ClientHello with a 400 and a close, as web
 * servers do. One process per connection; each ends after 30 s whatever
 * happens, and the parent after --max-secs (default 150).
 *
 * Prints "ready" on stdout once every listener is bound.
 */
#include <arpa/inet.h>
#include <ctype.h>
#include <errno.h>
#include <netinet/in.h>
#include <openssl/err.h>
#include <openssl/ssl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/select.h>
#include <sys/socket.h>
#include <unistd.h>

#define MAXL 8
#define MAXREQ (256 * 1024)

typedef struct listener {
    int fd;
    SSL_CTX *ctx; /* NULL: plain */
} listener;

typedef struct conn {
    int fd;
    SSL *ssl;
} conn;

static int mock_port;
static int builtin_mock;
static int good_port;

static int c_read(conn *c, char *buf, int n) {
    if (c->ssl)
        return SSL_read(c->ssl, buf, n);
    return (int)read(c->fd, buf, (size_t)n);
}

static int c_write(conn *c, const char *buf, size_t n) {
    while (n > 0) {
        int w = c->ssl ? SSL_write(c->ssl, buf, (int)n) : (int)write(c->fd, buf, n);
        if (w <= 0)
            return -1;
        buf += w;
        n -= (size_t)w;
    }
    return 0;
}

static void c_close(conn *c) {
    if (c->ssl) {
        SSL_shutdown(c->ssl);
        SSL_free(c->ssl);
    }
    close(c->fd);
}

static void send_str(conn *c, const char *s) { c_write(c, s, strlen(s)); }

static void send_ok(conn *c, const char *type, const char *body) {
    char head[256];
    snprintf(head, sizeof head,
             "HTTP/1.1 200 OK\r\nContent-Type: %s\r\nContent-Length: %zu\r\nConnection: close\r\n\r\n",
             type, strlen(body));
    send_str(c, head);
    send_str(c, body);
}

static long header_len(const char *buf, size_t n) {
    for (size_t i = 3; i < n; i++)
        if (buf[i - 3] == '\r' && buf[i - 2] == '\n' && buf[i - 1] == '\r' && buf[i] == '\n')
            return (long)i + 1;
    return -1;
}

static long content_length(const char *head, size_t hlen) {
    for (size_t i = 0; i + 16 < hlen; i++)
        if ((i == 0 || head[i - 1] == '\n') && strncasecmp(head + i, "content-length:", 15) == 0)
            return strtol(head + i + 15, NULL, 10);
    return 0;
}

static int has_expect(const char *head, size_t hlen) {
    for (size_t i = 0; i + 7 < hlen; i++)
        if ((i == 0 || head[i - 1] == '\n') && strncasecmp(head + i, "expect:", 7) == 0)
            return 1;
    return 0;
}

static int connect_mock(void) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    struct sockaddr_in a;
    memset(&a, 0, sizeof a);
    a.sin_family = AF_INET;
    a.sin_port = htons((unsigned short)mock_port);
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (fd < 0 || connect(fd, (struct sockaddr *)&a, sizeof a) != 0) {
        if (fd >= 0)
            close(fd);
        return -1;
    }
    return fd;
}

/* http_mock_server.bas's Route and BuildResp. */
static void answer_as_mock(conn *c, const char *req, size_t n, const char *path) {
    const char *ok = "{\"ok\":true}";
    const char *body = "{\"error\":\"not found\"}";
    int code = 404;
    long delay_ms = 0;
    size_t ml = 0;
    while (ml < n && req[ml] != ' ')
        ml++;
    if (ml == 4 && strncmp(req, "POST", 4) == 0) {
        if (strcmp(path, "/fast") == 0) {
            code = 200;
            body = ok;
        } else if (strncmp(path, "/slow/", 6) == 0) {
            code = 200;
            body = ok;
            delay_ms = isdigit((unsigned char)path[6]) ? atol(path + 6) : 100;
        } else if (strcmp(path, "/fail") == 0) {
            code = 500;
            body = "{\"error\":\"mock failure\"}";
        }
    } else if (ml == 3 && strncmp(req, "GET", 3) == 0) {
        if (strcmp(path, "/get_ok") == 0) {
            code = 200;
            body = ok;
        } else if (strcmp(path, "/requests") == 0) {
            code = 200;
            body = "[]";
        }
    } else if (ml == 6 && strncmp(req, "DELETE", 6) == 0) {
        if (strcmp(path, "/requests") == 0) {
            code = 200;
            body = "{\"reset\":true}";
        }
    } else {
        code = 405;
        body = "{\"error\":\"method not allowed\"}";
    }
    if (delay_ms > 0)
        usleep((useconds_t)delay_ms * 1000);
    const char *text = code == 200 ? "OK" : code == 404 ? "Not Found" : code == 405 ? "Method Not Allowed" : "Internal Server Error";
    char head[256];
    snprintf(head, sizeof head,
             "HTTP/1.1 %d %s\r\nContent-Type: application/json\r\nContent-Length: %zu\r\nConnection: close\r\n\r\n",
             code, text, strlen(body));
    send_str(c, head);
    send_str(c, body);
}

/* The mock's answers go back unchanged; it closes after each one. */
static void pass_to_mock(conn *c, const char *req, size_t n, const char *path) {
    if (builtin_mock) {
        answer_as_mock(c, req, n, path);
        return;
    }
    int m = connect_mock();
    char buf[8192];
    if (m < 0) {
        send_str(c, "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
        return;
    }
    size_t off = 0;
    while (off < n) {
        ssize_t w = write(m, req + off, n - off);
        if (w <= 0)
            break;
        off += (size_t)w;
    }
    for (;;) {
        ssize_t r = read(m, buf, sizeof buf);
        if (r <= 0 || c_write(c, buf, (size_t)r) != 0)
            break;
    }
    close(m);
}

static void serve(conn *c) {
    static char req[MAXREQ];
    size_t n = 0;
    long hl = -1;
    int sent100 = 0;
    for (;;) {
        if (n >= MAXREQ)
            return;
        int r = c_read(c, req + n, (int)(MAXREQ - n));
        if (r <= 0)
            return;
        n += (size_t)r;
        if (n >= 2 && (unsigned char)req[0] == 0x16 && req[1] == 0x03 && !c->ssl) {
            send_str(c, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
            return;
        }
        if (hl < 0)
            hl = header_len(req, n);
        if (hl >= 0) {
            long cl = content_length(req, (size_t)hl);
            if ((long)n - hl >= cl)
                break;
            if (!sent100 && has_expect(req, (size_t)hl)) {
                send_str(c, "HTTP/1.1 100 Continue\r\n\r\n");
                sent100 = 1;
            }
        }
    }

    char path[1024] = "";
    char *sp = memchr(req, ' ', n);
    if (sp) {
        char *e = memchr(sp + 1, ' ', n - (size_t)(sp + 1 - req));
        if (e && (size_t)(e - sp - 1) < sizeof path) {
            memcpy(path, sp + 1, (size_t)(e - sp - 1));
            path[e - sp - 1] = 0;
        }
    }

    if (strcmp(path, "/echo") == 0) {
        char head[256];
        snprintf(head, sizeof head,
                 "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: %zu\r\nConnection: close\r\n\r\n", n);
        send_str(c, head);
        c_write(c, req, n);
    } else if (strncmp(path, "/redirect/", 10) == 0) {
        int k = atoi(path + 10);
        char head[256];
        if (k <= 0) {
            send_ok(c, "text/plain", "landed");
        } else {
            snprintf(head, sizeof head,
                     "HTTP/1.1 302 Found\r\nLocation: /redirect/%d\r\nContent-Length: 0\r\nConnection: close\r\n\r\n", k - 1);
            send_str(c, head);
        }
    } else if (strncmp(path, "/to-https/", 10) == 0) {
        char head[300];
        snprintf(head, sizeof head,
                 "HTTP/1.1 302 Found\r\nLocation: https://localhost:%d/redirect/%d\r\nContent-Length: 0\r\nConnection: close\r\n\r\n",
                 good_port, atoi(path + 10));
        send_str(c, head);
    } else if (strcmp(path, "/chunked") == 0) {
        send_str(c, "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n");
        send_str(c, "5\r\nhello\r\n");
        send_str(c, "1\r\n,\r\n");
        send_str(c, "6\r\n world\r\n");
        send_str(c, "b\r\n 0123456789\r\n");
        send_str(c, "0\r\n\r\n");
    } else if (strcmp(path, "/closedelim") == 0) {
        send_str(c, "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nConnection: close\r\n\r\nuntil the close");
    } else if (strcmp(path, "/empty") == 0) {
        return;
    } else if (strcmp(path, "/truncated") == 0) {
        send_str(c, "HTTP/1.1 200 OK\r\nContent-Length: 100\r\nConnection: close\r\n\r\n0123456789");
    } else {
        pass_to_mock(c, req, n, path);
    }
}

static SSL_CTX *make_ctx(const char *cert, const char *key) {
    SSL_CTX *ctx = SSL_CTX_new(TLS_server_method());
    if (!ctx || SSL_CTX_use_certificate_chain_file(ctx, cert) != 1 ||
        SSL_CTX_use_PrivateKey_file(ctx, key, SSL_FILETYPE_PEM) != 1) {
        ERR_print_errors_fp(stderr);
        fprintf(stderr, "tls_relay: cannot load %s and %s\n", cert, key);
        exit(2);
    }
    return ctx;
}

static int bind_port(int port) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    int one = 1;
    struct sockaddr_in a;
    memset(&a, 0, sizeof a);
    a.sin_family = AF_INET;
    a.sin_port = htons((unsigned short)port);
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    if (fd < 0 || bind(fd, (struct sockaddr *)&a, sizeof a) != 0 || listen(fd, 16) != 0) {
        fprintf(stderr, "tls_relay: cannot listen on 127.0.0.1:%d: %s\n", port, strerror(errno));
        exit(2);
    }
    return fd;
}

int main(int argc, char **argv) {
    listener ls[MAXL];
    int nl = 0;
    int max_secs = 150;
    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--mock") == 0 && i + 1 < argc) {
            mock_port = atoi(argv[++i]);
        } else if (strcmp(argv[i], "--builtin-mock") == 0) {
            builtin_mock = 1;
        } else if (strcmp(argv[i], "--good-port") == 0 && i + 1 < argc) {
            good_port = atoi(argv[++i]);
        } else if (strcmp(argv[i], "--max-secs") == 0 && i + 1 < argc) {
            max_secs = atoi(argv[++i]);
        } else if (strcmp(argv[i], "--listen") == 0 && i + 1 < argc && nl < MAXL) {
            char *spec = argv[++i];
            if (strncmp(spec, "plain:", 6) == 0) {
                ls[nl].ctx = NULL;
                ls[nl].fd = bind_port(atoi(spec + 6));
            } else if (strncmp(spec, "tls:", 4) == 0) {
                char *port = spec + 4;
                char *cert = strchr(port, ':');
                char *key = cert ? strchr(cert + 1, ':') : NULL;
                if (!key) {
                    fprintf(stderr, "tls_relay: bad listener %s\n", spec);
                    return 2;
                }
                *cert++ = 0;
                *key++ = 0;
                ls[nl].ctx = make_ctx(cert, key);
                ls[nl].fd = bind_port(atoi(port));
            } else {
                fprintf(stderr, "tls_relay: bad listener %s\n", spec);
                return 2;
            }
            nl++;
        } else {
            fprintf(stderr, "usage: tls_relay (--mock PORT | --builtin-mock) [--good-port PORT] [--max-secs N] --listen SPEC...\n");
            return 2;
        }
    }
    if (nl == 0 || (mock_port == 0 && !builtin_mock)) {
        fprintf(stderr, "tls_relay: --mock or --builtin-mock and at least one --listen are needed\n");
        return 2;
    }
    signal(SIGCHLD, SIG_IGN);
    signal(SIGPIPE, SIG_IGN);
    alarm((unsigned)max_secs);
    printf("ready\n");
    fflush(stdout);
    for (;;) {
        fd_set rs;
        int maxfd = 0;
        FD_ZERO(&rs);
        for (int i = 0; i < nl; i++) {
            FD_SET(ls[i].fd, &rs);
            if (ls[i].fd > maxfd)
                maxfd = ls[i].fd;
        }
        if (select(maxfd + 1, &rs, NULL, NULL, NULL) < 0)
            continue;
        for (int i = 0; i < nl; i++) {
            if (!FD_ISSET(ls[i].fd, &rs))
                continue;
            int cfd = accept(ls[i].fd, NULL, NULL);
            if (cfd < 0)
                continue;
            if (fork() == 0) {
                conn c = {cfd, NULL};
                alarm(30);
                for (int j = 0; j < nl; j++)
                    close(ls[j].fd);
                if (ls[i].ctx) {
                    c.ssl = SSL_new(ls[i].ctx);
                    SSL_set_fd(c.ssl, cfd);
                    if (SSL_accept(c.ssl) != 1) {
                        SSL_free(c.ssl);
                        close(cfd);
                        _exit(0);
                    }
                }
                serve(&c);
                c_close(&c);
                _exit(0);
            }
            close(cfd);
        }
    }
}
