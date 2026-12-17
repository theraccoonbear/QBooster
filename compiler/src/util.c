#include "util.h"
#include "names.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static SrcFile *files;
static int nfiles;

void *xmalloc(size_t n) {
    void *p = malloc(n ? n : 1);
    if (!p)
        fatal("out of memory");
    return p;
}

void *xcalloc(size_t n, size_t size) {
    void *p = calloc(n ? n : 1, size ? size : 1);
    if (!p)
        fatal("out of memory");
    return p;
}

void *xrealloc(void *p, size_t n) {
    void *q = realloc(p, n ? n : 1);
    if (!q)
        fatal("out of memory");
    return q;
}

char *xstrdup(const char *s) {
    return xstrndup(s, strlen(s));
}

char *xstrndup(const char *s, size_t n) {
    char *r = xmalloc(n + 1);
    memcpy(r, s, n);
    r[n] = 0;
    return r;
}

int src_add(const char *path, const char *name, int main_line) {
    files = xrealloc(files, (size_t)(nfiles + 1) * sizeof *files);
    files[nfiles].path = xstrdup(path);
    files[nfiles].name = xstrdup(name);
    files[nfiles].main_line = main_line;
    return nfiles++;
}

const SrcFile *src_get(int index) {
    return &files[index];
}

void src_reset(void) {
    nfiles = 0;
}

int src_count(void) {
    return nfiles;
}

void fatal_at(int loc, const char *fmt, ...) {
    va_list ap;
    int f = LOC_FILE(loc);
    fprintf(stderr, "%s:%d: error: ", f < nfiles ? files[f].path : "<input>", LOC_LINE(loc));
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
    exit(1);
}

void fatal(const char *fmt, ...) {
    va_list ap;
    fprintf(stderr, QBOOSTER_TOOL_NAME ": error: ");
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
    exit(1);
}

void sb_init(StrBuf *b) {
    b->s = NULL;
    b->len = b->cap = 0;
}

void sb_free(StrBuf *b) {
    free(b->s);
    sb_init(b);
}

static void sb_reserve(StrBuf *b, size_t extra) {
    if (b->len + extra + 1 > b->cap) {
        size_t nc = b->cap ? b->cap * 2 : 256;
        while (nc < b->len + extra + 1)
            nc *= 2;
        b->s = xrealloc(b->s, nc);
        b->cap = nc;
    }
}

void sb_putc(StrBuf *b, char c) {
    sb_reserve(b, 1);
    b->s[b->len++] = c;
    b->s[b->len] = 0;
}

void sb_puts(StrBuf *b, const char *s) {
    size_t n = strlen(s);
    sb_reserve(b, n);
    memcpy(b->s + b->len, s, n + 1);
    b->len += n;
}

void sb_printf(StrBuf *b, const char *fmt, ...) {
    va_list ap, ap2;
    va_start(ap, fmt);
    va_copy(ap2, ap);
    int n = vsnprintf(NULL, 0, fmt, ap);
    va_end(ap);
    if (n < 0)
        fatal("formatting failed");
    sb_reserve(b, (size_t)n);
    vsnprintf(b->s + b->len, (size_t)n + 1, fmt, ap2);
    va_end(ap2);
    b->len += (size_t)n;
}

char *sb_take(StrBuf *b) {
    char *s = b->s ? b->s : xstrdup("");
    sb_init(b);
    return s;
}
