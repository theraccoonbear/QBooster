/* Language-core statements and functions that need no group of their own: SWAP, _IIF.
 *
 * SWAP a, b (qb64pe source/qb64pe.bas, 'SWAP'; conformance/swap_*): both
 * operands are variables, array elements or TYPE elements, parentheses
 * ignored. Strings of either kind go through qb64pe's swap_string (a copy of
 * the first, then two string stores, so a STRING * n side is padded or cut);
 * whole TYPE values of one TYPE and numbers of one width swap their memory,
 * so a signed and an unsigned type of one width exchange bits. g++ evaluates
 * the second operand's address first; a failed subscript swaps element 0. */
#include "ext.h"
#include "names.h"

#include <stdlib.h>

/* qb64pe needs two operands split by one comma at the top level, before it looks at them */
static Stmt *parse_swap(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    for (int i = 0; i < 2; i++) {
        if (px_at_end(p))
            fatal_at(line, "Expected SWAP ... , ...");
        px_add_arg(s, px_expr(p));
        if (i == 0 && !px_accept(p, TK_COMMA))
            fatal_at(line, "Expected SWAP ... , ...");
    }
    if (!px_at_end(p))
        fatal_at(line, "Expected SWAP ... , ...");
    return s;
}

static void sema_swap(Sema *s, Stmt *st) {
    st->own_order = 1;
    Expr *a = st->args[0], *b = st->args[1];
    sx_ref(s, a, "Expected variable");
    sx_ref(s, b, "Expected variable");
    if (a->qt == QT_STRING) {
        if (b->qt != QT_STRING)
            fatal_at(st->line, "Type mismatch");
        return;
    }
    if (a->qt == QT_UDT) {
        if (b->qt != QT_UDT || a->udt != b->udt)
            fatal_at(st->line, "Expected SWAP with similar user defined type");
        return;
    }
    if (b->qt == QT_STRING || b->qt == QT_UDT || qt_bits(a->qt) != qt_bits(b->qt) ||
        qt_is_float(a->qt) != qt_is_float(b->qt) || qt_is_offset(a->qt) != qt_is_offset(b->qt))
        fatal_at(st->line, "Type mismatch");
}

/* The operand's address (a qbrt_str * for a string) as the C text of a declaration. */
static void swap_operand(StrBuf *b, Expr *e, int n) {
    if (e->qt == QT_STRING) {
        sb_printf(b, RT("str") " *qbw%d = ", n);
        ex_string_target(b, e);
    } else {
        sb_printf(b, "void *qbw%d = &", n);
        ex_lvalue(b, e);
    }
    sb_puts(b, "; ");
}

static void emit_swap(Emitter *E, Stmt *st) {
    Expr *a = st->args[0];
    StrBuf b;
    if (a->qt == QT_UDT) /* a block copied by qb64pe itself, not an argument list */
        ex_hold(E, (const ExHold[]){{a, 1, 1}, {st->args[1], 1, 1}}, 2, 0);
    else
        ex_hold(E, (const ExHold[]){{st->args[1], 1, 1}, {a, 1, 1}}, 2, 0);
    sb_init(&b);
    sb_puts(&b, "{ ");
    swap_operand(&b, st->args[1], 1);
    swap_operand(&b, a, 0);
    if (a->qt == QT_STRING)
        sb_puts(&b, RT("swap_str") "(qbw0, qbw1); }");
    else
        sb_printf(&b, RT("swap_mem") "(qbw0, qbw1, sizeof(%s)); }", a->qt == QT_UDT ? a->udt->cname : qt_ctype(a->qt));
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* _IIF(cond, truePart, falsePart) (qb64pe source/qb64pe.bas, evaluatefunc "_IIF"; conformance/iif_*):
 * the C++ conditional (cond)?(truePart):(falsePart), so only the chosen part runs. The
 * condition is a number, the parts both strings or both numbers; the result is a string, or
 * the numbers' Type_PromoteArithmeticType. */
static void type_iif(Sema *s, Expr *e) {
    if (e->nargs != 3 || !e->args[0] || !e->args[1] || !e->args[2])
        fatal_at(e->line, "Incorrect number of arguments - Reference: %s", bi_reference(e->bi->name));
    for (int i = 0; i < 3; i++) {
        sx_expr(s, e->args[i]);
        if (e->args[i]->qt == QT_UDT)
            fatal_at(e->args[i]->line, "User defined types in expressions are invalid");
        if (!i && e->args[0]->qt == QT_STRING)
            fatal_at(e->line, "1st function argument requires a number");
    }
    Expr *t = e->args[1], *f = e->args[2];
    if ((t->qt == QT_STRING) != (f->qt == QT_STRING))
        fatal_at(e->line, "falsePart and truePart must be of the same type");
    e->qt = t->qt == QT_STRING ? QT_STRING : qt_promote_arith(t->qt, f->qt);
    e->ct = qt_value_ctype(e->qt);
}

static void emit_iif(StrBuf *b, Expr *e) {
    Expr *c = e->args[0];
    int fl = qt_is_float(c->qt);
    /* the identity function keeps a constant condition from -Wint-in-bool-context */
    const char *id = fl || c->ct == CT_LLONG ? RT("opq_ll") : c->ct == CT_UINT ? RT("opq_uint")
                   : c->ct == CT_ULLONG ? RT("opq_ull") : RT("opq_int");
    sb_printf(b, "((%s(", id);
    if (fl)
        sb_puts(b, RT("qbr") "((long double)(");
    ex_expr(b, c);
    sb_puts(b, fl ? ")))) ? (" : ")) ? (");
    for (int i = 1; i < 3; i++) {
        if (e->qt != QT_STRING)
            sb_printf(b, "(%s)", qt_ctype(e->qt));
        sb_putc(b, '(');
        ex_expr(b, e->args[i]);
        sb_puts(b, i == 1 ? ")) : (" : ")))");
    }
}

const Builtin lang_funcs[] = {
    {"_IIF", "iif", "NNN", QT_DOUBLE, 0, type_iif, emit_iif, 0},
    {0},
};

const StmtDef lang_stmts[] = {
    {"SWAP", NULL, NULL, NULL, parse_swap, sema_swap, emit_swap},
    {0},
};
