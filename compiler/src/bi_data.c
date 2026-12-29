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
    st->own_order = 1;
    if (!st->nargs)
        fatal_at(st->line, "READ needs a variable");
    for (int i = 0; i < st->nargs; i++) {
        Expr *e = st->args[i];
        if (!e || (e->kind != EX_VAR && e->kind != EX_CALL && e->kind != EX_FIELD))
            fatal_at(st->line, "READ needs a variable");
        sx_target(s, e);
        if (e->qt == QT_UDT)
            fatal_at(st->line, "READ cannot read a whole TYPE value");
    }
    sx_uses_data(s);
}

/* qb64pe's xread: 64-bit integer targets (_OFFSET included) through
 * func_read_int64 or func_read_uint64, every other number through
 * func_read_float with the target's width and signedness. An array element
 * gets its offset first and the value only if no error is pending; a TYPE
 * element is stored like a variable (conformance/read_targets). */
static void emit_read(Emitter *E, Stmt *st) {
    for (int i = 0; i < st->nargs; i++) {
        Expr *e = st->args[i];
        StrBuf b;
        sb_init(&b);
        if (e->fixlen) {
            sb_puts(&b, RT("read_fixstr") "(qb_data, &qb_data_off, qb_data_size, ");
            ex_fixstr_ptr(&b, e);
            sb_printf(&b, ", %d);", e->fixlen);
        } else if (e->qt == QT_STRING) {
            sb_puts(&b, RT("read_string") "(qb_data, &qb_data_off, qb_data_size, ");
            ex_lvalue(&b, e);
            sb_puts(&b, ");");
        } else {
            StrBuf vb;
            sb_init(&vb);
            if (e->qt == QT_UINT64 || e->qt == QT_UOFFSET)
                sb_puts(&vb, RT("read_uint64") "(qb_data, &qb_data_off, qb_data_size)");
            else if (e->qt == QT_INT64 || e->qt == QT_OFFSET)
                sb_puts(&vb, RT("read_int64") "(qb_data, &qb_data_off, qb_data_size)");
            else
                sb_printf(&vb, "(%s)" RT("read_float") "(qb_data, &qb_data_off, qb_data_size, %d, %d)",
                          qt_ctype(e->qt), qt_bits(e->qt), qt_is_float(e->qt) | (qt_is_unsigned(e->qt) ? 2 : 0));
            char *v = sb_take(&vb);
            ex_num_store(&b, e, v);
            free(v);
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
