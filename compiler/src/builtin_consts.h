/* builtin_consts.h - the constants qb64pe predefines in every program (its
 * internal/support/include/beforefirstline.bi). One table, builtin_consts.c;
 * sema.c makes a CONST of the program's own scope out of an entry on first use. */
#ifndef QBOOSTER_BUILTIN_CONSTS_H
#define QBOOSTER_BUILTIN_CONSTS_H

#include <stddef.h>
#include <stdint.h>

typedef struct BuiltinConst {
    const char *name; /* upper case, no suffix */
    int64_t value;    /* an integer constant's value, or the byte of a one-character string */
    int kind;         /* BC_INT, BC_CHAR or BC_STR */
    const char *text; /* BC_STR: the bytes */
    size_t len;
} BuiltinConst;

enum { BC_INT, BC_CHAR, BC_STR };

const BuiltinConst *bconst_lookup(const char *name);

#endif
