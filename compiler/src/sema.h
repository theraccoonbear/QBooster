#ifndef QBOOSTER_SEMA_H
#define QBOOSTER_SEMA_H

#include "ast.h"

typedef struct {
    Var *vars; /* every variable, in order of first appearance */
} SemaResult;

/* Resolves names, types every expression and records the conversions the
 * emitter must apply. Exits with file:line diagnostics on errors. */
SemaResult sema_program(Program *prog);

#endif
