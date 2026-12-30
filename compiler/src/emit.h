#ifndef QBOOSTER_EMIT_H
#define QBOOSTER_EMIT_H

#include <stddef.h>

#include "ast.h"
#include "sema.h"
#include "util.h"

/* One file of a translated program. suffix is NULL for the output itself;
 * otherwise the file is named the output's stem (its name less a final ".c")
 * followed by suffix, beside it. */
typedef struct {
    char *suffix;
    StrBuf text;
} EmitFile;

typedef struct {
    EmitFile *files;
    int n;
} EmitOutput;

/* The C of a program (emit.c, emit_program: when and how it is split into
 * several files). stem is the output's stem without its directory, which the
 * files of a split program include each other by; NULL never splits. */
void emit_program(EmitOutput *o, Program *prog, SemaResult *sr, const char *src_name, const char *stem,
                  size_t split_size);
/* The default split_size: the bytes of SUB and FUNCTION code a part holds. */
#define EMIT_SPLIT_SIZE 262144
/* on: a watchdog check on every loop back-edge (DO, WHILE, FOR, backward
 * GOTO); off (the default) emits none (docs/adr/1062-*.md) */
void emit_set_watchdog(int on);
/* on: the program sets the runtime's limit of the queue of SOUND and PLAY
 * (qbooster --qbasic-sound). Off by default. */
void emit_set_qbasic_sound(int on);

#endif
