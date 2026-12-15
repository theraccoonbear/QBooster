/* DATA, READ and RESTORE (runtime/core/qbrt_data.c, ported from libqb;
 * conformance/data_read.bas, data_forms.bas, ADR-0013).
 *
 * The lexer turns the rest of a DATA line into one TK_DATA token holding the
 * items as qb64pe stores them; the DATA statement appends them to the
 * program's stream. The stream is one array in source order, SUBs included.
 * A label remembers the stream size where it stands (parser.c), which is
 * what RESTORE label reads from. */
#include "ext.h"
#include "names.h"

#include <stdlib.h>

static Stmt *parse_data(Parser *p, const StmtDef *d, int line) {
    Token *t = px_cur(p);
    if (t->kind != TK_DATA)
        fatal_at(line, "DATA is not at the start of a statement");
    px_data_add(p, t->text, t->len);
    px_advance(p);
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    return s;
}

static void sema_data(Sema *s, Stmt *st) {
    (void)s;
    (void)st;
}

static void emit_data(Emitter *E, Stmt *st) {
    (void)E;
    (void)st;
}

static void sema_read(Sema *s, Stmt *st) {
    if (!st->nargs)
        fatal_at(st->line, "READ needs a variable");
    for (int i = 0; i < st->nargs; i++) {
        Expr *e = st->args[i];
        if (!e || e->kind != EX_VAR)
            fatal_at(st->line, "READ needs a variable");
        sx_target(s, e);
        if (e->qt == QT_BYTE || qt_is_unsigned(e->qt) || qt_is_offset(e->qt))
            fatal_at(st->line, "READ into %s is not supported yet", qt_name(e->qt));
    }
    sx_uses_data(s);
}

static void emit_read(Emitter *E, Stmt *st) {
    for (int i = 0; i < st->nargs; i++) {
        Expr *e = st->args[i];
        Var *v = e->var;
        StrBuf b;
        sb_init(&b);
        if (e->qt == QT_STRING) {
            if (v->fixlen) {
                sb_printf(&b, RT("read_fixstr") "(qb_data, &qb_data_off, qb_data_size, %s, %d);", v->cname, v->fixlen);
            } else {
                sb_puts(&b, RT("read_string") "(qb_data, &qb_data_off, qb_data_size, ");
                ex_lvalue(&b, e);
                sb_puts(&b, ");");
            }
        } else {
            ex_lvalue(&b, e);
            if (e->qt == QT_INT64)
                sb_puts(&b, " = " RT("read_int64") "(qb_data, &qb_data_off, qb_data_size);");
            else
                sb_printf(&b, " = (%s)" RT("read_float") "(qb_data, &qb_data_off, qb_data_size, %d, %d);",
                          qt_ctype(e->qt), qt_bits(e->qt), qt_is_float(e->qt));
        }
        char *t = sb_take(&b);
        ex_line(E, "%s", t);
        free(t);
    }
}

/* RESTORE [label | line number] */
static Stmt *parse_restore(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    if (!px_at_end(p)) {
        Token *t = px_cur(p);
        if (!((t->kind == TK_NUMBER && t->is_int) || (t->kind == TK_IDENT && !t->suffix[0])))
            fatal_at(line, "expected a label after RESTORE, found %s", px_tok_desc(t));
        s->label = t->text;
        px_advance(p);
    }
    px_expect_end(p);
    return s;
}

static void sema_restore(Sema *s, Stmt *st) {
    st->mode = st->label ? (int)sx_data_label(s, st->label, st->line) : 0;
    sx_uses_data(s);
}

static void emit_restore(Emitter *E, Stmt *st) {
    ex_line(E, "qb_data_off = %d;", st->mode);
}

const Builtin data_funcs[] = {
    {0},
};

const StmtDef data_stmts[] = {
    {"DATA", NULL, NULL, NULL, parse_data, sema_data, emit_data},
    {"READ", NULL, NULL, NULL, NULL, sema_read, emit_read},
    {"RESTORE", NULL, NULL, NULL, parse_restore, sema_restore, emit_restore},
    {0},
};
