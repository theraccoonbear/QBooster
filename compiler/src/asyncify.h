#ifndef QBOOSTER_ASYNCIFY_H
#define QBOOSTER_ASYNCIFY_H

#include <stdio.h>

/* The ASYNCIFY_ONLY list of a translated program (make TARGET=wasm
 * WASM=asyncify, docs/adr/1064-*.md): every function that can be on the
 * program's stack when it yields. Reads the C that emit_program wrote (text,
 * len bytes: every file of a split program, ADR-1309) and writes one function
 * name per line to out. */
void asyncify_write_list(const char *text, size_t len, FILE *out);

/* The runtime's part of every list, and the runtime functions generated code
 * calls that can yield, one per line (scripts/asyncify-check.sh compares
 * them with Binaryen's own analysis of the runtime). */
void asyncify_write_runtime(FILE *out);

#endif
