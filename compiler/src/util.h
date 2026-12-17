#ifndef QBOOSTER_UTIL_H
#define QBOOSTER_UTIL_H

#include <stdarg.h>
#include <stddef.h>

void *xmalloc(size_t n);
void *xcalloc(size_t n, size_t size);
void *xrealloc(void *p, size_t n);
char *xstrdup(const char *s);
char *xstrndup(const char *s, size_t n);

/* Source locations. Every "line" in tokens and the AST is a location: the
 * file's index times LOC_FILE_MUL plus the line in that file. File 0 is the
 * main program, so for it the location is the line number itself. */
#define LOC_FILE_MUL 1000000
#define LOC(file, line) ((file) * LOC_FILE_MUL + (line))
#define LOC_FILE(loc) ((loc) / LOC_FILE_MUL)
#define LOC_LINE(loc) ((loc) % LOC_FILE_MUL)

typedef struct {
    char *path;      /* as opened */
    char *name;      /* as written in the $INCLUDE metacommand */
    int main_line;   /* line of the main program's $INCLUDE that brought it in */
} SrcFile;

/* Registers a source file; returns its index (the first call registers the
 * main program, index 0). */
int src_add(const char *path, const char *name, int main_line);
const SrcFile *src_get(int index);
int src_count(void);
void src_reset(void); /* forget every file, for a new lexing pass */

/* MinGW-w64's gcc checks a "printf" format as the Microsoft C library's (no
 * %zu); the build uses MinGW-w64's own printf (docs/adr/1344-*.md), which
 * takes GNU's formats. */
#if defined(__MINGW32__) && !defined(__clang__)
#define QB_PRINTF_FORMAT gnu_printf
#else
#define QB_PRINTF_FORMAT printf
#endif

/* Diagnostics: "file:line: error: message", then exit status 1. */
#if defined(__GNUC__)
__attribute__((noreturn, format(QB_PRINTF_FORMAT, 2, 3)))
#endif
void fatal_at(int line, const char *fmt, ...);
#if defined(__GNUC__)
__attribute__((noreturn, format(QB_PRINTF_FORMAT, 1, 2)))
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
__attribute__((format(QB_PRINTF_FORMAT, 2, 3)))
#endif
void sb_printf(StrBuf *b, const char *fmt, ...);
/* Returns the buffer's string and leaves the buffer empty. */
char *sb_take(StrBuf *b);

#endif
