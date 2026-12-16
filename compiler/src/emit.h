#ifndef QBOOSTER_EMIT_H
#define QBOOSTER_EMIT_H

#include <stdio.h>

#include "ast.h"
#include "sema.h"

void emit_program(FILE *out, Program *prog, SemaResult *sr, const char *src_name);
/* on: a watchdog check on every loop back-edge (DO, WHILE, FOR, backward
 * GOTO); off (the default) emits none (docs/adr/1062-*.md) */
void emit_set_watchdog(int on);

#endif
