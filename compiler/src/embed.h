/* $EMBED:'file':'HANDLE' and _EMBEDDED$("HANDLE"): the registry of embedded
 * files (ADR-0015). The lexer registers each $EMBED line as it meets it;
 * sema looks handles up and marks the used ones; the emitter writes the bytes
 * of the used ones into the generated C. */
#ifndef QBOOSTER_EMBED_H
#define QBOOSTER_EMBED_H

#include <stddef.h>

typedef struct {
    char *handle;
    char *path;          /* the path as resolved, used for the duplicate check */
    unsigned char *data;
    size_t len;
    int line;            /* location of the $EMBED line */
    int used;            /* referenced by an _EMBEDDED$ call */
} Embed;

/* Handles one $EMBED metacommand. raw is the text after "$EMBED" (":'file':'HANDLE'").
 * source_dir is the main source file's directory with its trailing '/', or "". */
void embed_add(int loc, const char *raw, const char *source_dir);

/* Checks a handle as written in _EMBEDDED$("...") and marks it used.
 * Raises the qb64pe diagnostics for an invalid or undefined handle. */
Embed *embed_use(int loc, const char *handle);

int embed_count(void);
void embed_reset(void); /* forget every $EMBED, for a new lexing pass */
const Embed *embed_at(int index);

#endif
