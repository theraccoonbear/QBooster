/* Raw sound: _SNDRATE, _SNDRAW, _SNDRAWLEN, _SNDRAWDONE on the default queue
 * (runtime/snd/qbrt_snd.c; conformance/snd_raw.bas; ADR-0005). Handles from
 * _SNDOPENRAW are not supported. */
#include "ext.h"
#include "names.h"

#include <stdlib.h>

const Builtin snd_funcs[] = {
    {"_SNDRATE", "sndrate", "", QT_LONG, 1, NULL, NULL, 0},
    {"_SNDRAWLEN", "sndrawlen", "", QT_DOUBLE, 1, NULL, NULL, 0},
    {0},
};

/* _SNDRAW left [, right]: one sample for both channels, or one per channel. */
static void sema_sndraw(Sema *s, Stmt *st) {
    if (st->nargs > 2)
        fatal_at(st->line, "_SNDRAW with a handle is not supported");
    st->mode = sx_args(s, &st->args, &st->nargs, "Rr", "_SNDRAW", st->line);
}

static void emit_sndraw(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, st->args[1] ? RT("sndraw") "(" : RT("sndraw_mono") "(");
    ex_as(&b, st->args[0], 'R');
    if (st->args[1]) {
        sb_puts(&b, ", ");
        ex_as(&b, st->args[1], 'R');
    }
    sb_puts(&b, ");");
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

const StmtDef snd_stmts[] = {
    {"_SNDRAW", NULL, NULL, NULL, NULL, sema_sndraw, emit_sndraw},
    {"_SNDRAWDONE", NULL, "sndrawdone", "", NULL, NULL, NULL},
    {0},
};
