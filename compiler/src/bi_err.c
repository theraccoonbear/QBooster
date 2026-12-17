/* Error handling builtins: ERR, ERL, _ERRORLINE, _INCLERRORLINE,
 * _INCLERRORFILE$, _ERRORMESSAGE$, the ERROR and _ASSERT statements
 * (runtime/core/qbrt_error.c; conformance/on_error.bas). ON ERROR and
 * RESUME are core statements (parser.c), since they jump to labels. */
#include "ext.h"

const Builtin err_funcs[] = {
    {"ERR", "err", "", QT_LONG, 1, NULL, NULL, 0},
    {"ERL", "erl", "", QT_DOUBLE, 1, NULL, NULL, 0},
    {"_ERRORLINE", "errorline", "", QT_LONG, 1, NULL, NULL, 0},
    {"_INCLERRORLINE", "inclerrorline", "", QT_LONG, 1, NULL, NULL, 0},
    {"_INCLERRORFILE$", "inclerrorfile", "", QT_STRING, 1, NULL, NULL, 0},
    {"_ERRORMESSAGE$", "errormessage", "l", QT_STRING, 1, NULL, NULL, 0},
    {0},
};

/* _ASSERT condition[, message$] (sub__assert; conformance/assert_*.bas,
 * errors/assert_*.bas): qb64pe's messages for a wrong argument list */
#define ASSERT_SYNTAX "Syntax error - Reference: _ASSERT condition[, errorMessage$]"

static Stmt *parse_assert(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    if (px_at_end(p))
        fatal_at(line, ASSERT_SYNTAX);
    px_add_arg(s, px_expr(p));
    if (px_accept(p, TK_COMMA)) {
        if (px_at_end(p))
            fatal_at(line, ASSERT_SYNTAX);
        px_add_arg(s, px_expr(p));
    }
    if (!px_at_end(p))
        fatal_at(line, ASSERT_SYNTAX);
    return s;
}

static void sema_assert(Sema *s, Stmt *st) {
    sx_expr(s, st->args[0]);
    if (st->args[0]->qt == QT_STRING || st->args[0]->qt == QT_UDT)
        fatal_at(st->line, "1st sub argument requires a number");
    Expr **args = xcalloc(2, sizeof *args);
    args[0] = st->args[0];
    st->mode = 0;
    if (st->nargs > 1) {
        sx_expr(s, st->args[1]);
        if (st->args[1]->qt != QT_STRING)
            fatal_at(st->line, "2nd sub argument requires a string");
        args[1] = st->args[1];
        st->mode = 1;
    }
    st->args = args;
    st->nargs = 2;
}

const StmtDef err_stmts[] = {
    {"ERROR", NULL, "error", "L", NULL, NULL, NULL},
    {"_ASSERT", NULL, "assert", "Ls", parse_assert, sema_assert, NULL},
    {0},
};
