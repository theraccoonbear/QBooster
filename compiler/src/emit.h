#ifndef QBOOSTER_EMIT_H
#define QBOOSTER_EMIT_H

#include <stdio.h>

#include "ast.h"
#include "sema.h"

void emit_program(FILE *out, Program *prog, SemaResult *sr, const char *src_name);

#endif
