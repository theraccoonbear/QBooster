/* $EMBED registry. The checks and their messages follow qb64pe's
 * source/qb64pe.bas ($EMBED branch of the metacommand handler, and the
 * "_EMBEDDED" special case of evaluatefunc); path resolution is ADR-0015. */
#include "embed.h"
#include "util.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static Embed *list;
static int nlist, caplist;

void embed_reset(void) {
    nlist = 0;
}

int embed_count(void) {
    return nlist;
}

const Embed *embed_at(int index) {
    return &list[index];
}

static char *trim_dup(const char *s, size_t n) {
    while (n && (*s == ' ' || *s == '\t'))
        s++, n--;
    while (n && (s[n - 1] == ' ' || s[n - 1] == '\t' || s[n - 1] == '\r'))
        n--;
    return xstrndup(s, n);
}

/* The text between the next pair of quotes at or after *pp; advances *pp past the closing quote. */
static char *quoted(const char **pp) {
    const char *a = strchr(*pp, '\'');
    if (!a)
        return NULL;
    const char *b = strchr(a + 1, '\'');
    if (!b)
        return NULL;
    *pp = b + 1;
    return trim_dup(a + 1, (size_t)(b - a - 1));
}

static void check_handle(int loc, const char *h) {
    if (!isalpha((unsigned char)h[0]) || (unsigned char)h[0] > 127)
        fatal_at(loc, "First char of Embed-Handle '%s' must be a letter", h);
    for (const char *c = h + 1; *c; c++)
        if (!isalnum((unsigned char)*c) || (unsigned char)*c > 127)
            fatal_at(loc, "Embed-Handle '%s' has invalid chars, use Aa-Zz/0-9 only", h);
}

static unsigned char *read_file(const char *path, size_t *len) {
    FILE *f = fopen(path, "rb");
    if (!f)
        return NULL;
    size_t cap = 4096, n = 0;
    unsigned char *buf = xmalloc(cap);
    for (;;) {
        size_t got = fread(buf + n, 1, cap - n, f);
        n += got;
        if (n < cap)
            break;
        cap *= 2;
        buf = xrealloc(buf, cap);
    }
    fclose(f);
    *len = n;
    return buf;
}

void embed_add(int loc, const char *raw, const char *source_dir) {
    const char *p = raw;
    char *file = quoted(&p);
    if (!file || !*file)
        fatal_at(loc, "Expected $EMBED:'filename','handle'");
    char *handle = quoted(&p);
    if (!handle || !*handle)
        fatal_at(loc, "Expected $EMBED:'filename','handle'");
    for (char *c = file; *c; c++)
        if (*c == '\\')
            *c = '/';

    /* "./x" is relative to the main source file; anything else is used as
     * written, so it is relative to the working directory (qb64pe: to its
     * own directory; ADR-0015). */
    StrBuf b;
    sb_init(&b);
    if (file[0] == '.' && file[1] == '/')
        sb_printf(&b, "%s%s", source_dir, file + 2);
    else
        sb_puts(&b, file);
    char *path = sb_take(&b);

    size_t len = 0;
    unsigned char *data = read_file(path, &len);
    if (!data)
        fatal_at(loc, "File '%s' not found", path);
    check_handle(loc, handle);
    for (int i = 0; i < nlist; i++) {
        if (!strcmp(list[i].path, path))
            fatal_at(loc, "File '%s' was already embedded in line %d", path, LOC_LINE(list[i].line));
        if (!strcmp(list[i].handle, handle))
            fatal_at(loc, "Embed-Handle '%s' is already used in line %d", handle, LOC_LINE(list[i].line));
    }
    if (nlist == caplist) {
        caplist = caplist ? caplist * 2 : 8;
        list = xrealloc(list, (size_t)caplist * sizeof *list);
    }
    Embed *e = &list[nlist++];
    e->handle = handle;
    e->path = path;
    e->data = data;
    e->len = len;
    e->line = loc;
    e->used = 0;
}

Embed *embed_use(int loc, const char *handle) {
    if (!*handle)
        fatal_at(loc, "Embed-Handle cannot be an empty string");
    check_handle(loc, handle);
    for (int i = 0; i < nlist; i++)
        if (!strcmp(list[i].handle, handle)) {
            list[i].used = 1;
            return &list[i];
        }
    fatal_at(loc, "Embed-Handle '%s' is undefined (check your $EMBED lines)", handle);
}
