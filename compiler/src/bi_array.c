/* Arrays: LBOUND, UBOUND and ERASE (runtime/core/qbrt_array.c;
 * docs/adr/0011-arrays.md). DIM, REDIM, subscripts and array arguments are
 * core (parser.c, sema.c, emit.c). */
#include "ext.h"
#include "names.h"

#include <inttypes.h>
#include <stdlib.h>

/* LBOUND(array[, dimension]): _INTEGER64, as qb64pe types func_lbound */
static void type_bound(Sema *s, Expr *e) {
    if (e->nargs < 1 || e->nargs > 2 || !e->args[0] || (e->nargs == 2 && !e->args[1]))
        fatal_at(e->line, "%s takes an array name and an optional dimension", e->bi->name);
    if (e->args[0]->kind == EX_FIELD)
        sx_field_array(s, e->args[0], e->bi->name);
    else
        sx_array_implicit(s, e->args[0], e->bi->name);
    if (e->nargs == 2) {
        sx_expr(s, e->args[1]);
        sx_need_num(e->args[1], e->bi->name);
    }
    e->qt = QT_INT64;
    e->ct = CT_LLONG;
}

/* An array element of a TYPE has constant bounds; qb64pe emits a function
 * per element that returns them or raises error 9 for another dimension
 * (udt_array_bound_N), without evaluating the TYPE value. */
static void emit_field_bound(StrBuf *b, Expr *e) {
    Field *f = e->args[0]->field;
    int upper = e->bi->rt[0] == 'u';
    sb_puts(b, RT("udt_bound") "(");
    if (e->nargs == 2)
        ex_as(b, e->args[1], 'Q');
    else
        sb_putc(b, '1');
    sb_printf(b, ", %d, (const int64_t[]){", f->ndims);
    for (int d = 0; d < f->ndims; d++)
        sb_printf(b, "%s%" PRId64 "LL", d ? ", " : "", upper ? f->lb[d] + f->n[d] - 1 : f->lb[d]);
    sb_puts(b, "})");
}

static void emit_bound(StrBuf *b, Expr *e) {
    if (e->args[0]->kind == EX_FIELD) {
        emit_field_bound(b, e);
        return;
    }
    sb_printf(b, QBOOSTER_RT_PREFIX "%s(", e->bi->rt);
    ex_array(b, e->args[0]->var);
    sb_puts(b, ", ");
    if (e->nargs == 2)
        ex_as(b, e->args[1], 'L');
    else
        sb_putc(b, '1');
    sb_putc(b, ')');
}

const Builtin array_funcs[] = {
    {"LBOUND", "lbound", "", QT_INT64, 0, type_bound, emit_bound, 0},
    {"UBOUND", "ubound", "", QT_INT64, 0, type_bound, emit_bound, 0},
    {0},
};

/* ERASE name[, name ...]; a name may be an array element of a TYPE
 * (base.element), whose values are zeroed in place, with qb64pe's messages
 * (source/qb64pe.bas, 'ERASE') */
static void sema_erase(Sema *s, Stmt *st) {
    st->own_order = 1;
    if (st->nargs == 0)
        fatal_at(st->line, "ERASE needs an array name");
    for (int i = 0; i < st->nargs; i++) {
        Expr *a = st->args[i];
        if (!a)
            fatal_at(st->line, "ERASE needs an array name");
        if (a->kind != EX_FIELD) {
            sx_array(s, a, "ERASE");
            continue;
        }
        if (a->has_args)
            fatal_at(a->line, "Incorrect number of arguments");
        if (!sx_field(s, a)->ndims)
            fatal_at(a->line, "Undefined array passed to ERASE");
    }
}

static void emit_erase(Emitter *E, Stmt *st) {
    for (int i = 0; i < st->nargs; i++) {
        if (st->args[i]->kind == EX_FIELD) {
            ex_member_clear(E, st->args[i]);
            continue;
        }
        StrBuf b;
        sb_init(&b);
        sb_puts(&b, RT("arr_erase") "(");
        ex_array(&b, st->args[i]->var);
        sb_puts(&b, ");");
        char *t = sb_take(&b);
        ex_line(E, "%s", t);
        free(t);
    }
}

const StmtDef array_stmts[] = {
    {"ERASE", NULL, NULL, NULL, NULL, sema_erase, emit_erase},
    {0},
};
