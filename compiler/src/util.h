#ifndef QBOOSTER_UTIL_H
#define QBOOSTER_UTIL_H

#include <stdarg.h>
#include <stddef.h>

void *xmalloc(size_t n);
void *xcalloc(size_t n, size_t size);
void *xrealloc(void *p, size_t n);
char *xstrdup(const char *s);
char *xstrndup(const char *s, size_t n);

/* Diagnostics: "file:line: error: message", then exit status 1. */
void diag_set_file(const char *path);
#if defined(__GNUC__)
__attribute__((noreturn, format(printf, 2, 3)))
#endif
void fatal_at(int line, const char *fmt, ...);
#if defined(__GNUC__)
__attribute__((noreturn, format(printf, 1, 2)))
#endif
void fatal(const char *fmt, ...);

/* Growable string buffer. */
typedef struct {
    char *s;
    size_t len, cap;
} StrBuf;

void sb_init(StrBuf *b);
void sb_free(StrBuf *b);
void sb_putc(StrBuf *b, char c);
void sb_puts(StrBuf *b, const char *s);
#if defined(__GNUC__)
__attribute__((format(printf, 2, 3)))
#endif
void sb_printf(StrBuf *b, const char *fmt, ...);
/* Returns the buffer's string and leaves the buffer empty. */
char *sb_take(StrBuf *b);

#endif
