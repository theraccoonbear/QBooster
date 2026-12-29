/* File I/O: OPEN, CLOSE, LINE INPUT #, INPUT #, WRITE, GET #, PUT #, SEEK, KILL, NAME, MKDIR, RMDIR, CHDIR,
 * _WRITEFILE and the file functions (INPUT$ of a file, EOF, LOF, SEEK, LOC, ...) (runtime/core/qbrt_file.c,
 * ported from libqb's file.cpp; conformance/file_io.bas, file_errors.bas, cwd.bas, writefile.bas,
 * random_*.bas, binary_getput.bas, seek_modes.bas). PRINT # is part of PRINT (emit.c). */
#include "ext.h"
#include "names.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void emit_stmt_text(Emitter *E, StrBuf *b) {
    char *t = sb_take(b);
    ex_line(E, "%s", t);
    free(t);
}

/* OPEN mode$, [#]n, name$ [, reclen] is the legacy form (qbrt_open_gw). */
/* OPEN name$ [FOR RANDOM|BINARY|INPUT|OUTPUT|APPEND] [ACCESS READ|WRITE|READ WRITE]
 * AS [#]n [LEN = reclen]; without FOR the file is RANDOM (libqb sub_open: type 0
 * is 1). The LEN expression is in value; mode is the file type plus 16 times the
 * ACCESS form as libqb's sub_open numbers it: 0 none, 1 READ WRITE, 2 READ, 3 WRITE
 * (conformance/open_access). */
static Stmt *parse_open(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    s->a = px_expr(p);
    if (px_accept(p, TK_COMMA)) {
        /* the legacy form OPEN mode$, [#]n, name$ [, reclen]: mode 64, a is mode$,
         * b the file number, cond the name, value the record length */
        s->mode = 64;
        px_accept(p, TK_HASH);
        s->b = px_expr(p);
        if (!px_accept(p, TK_COMMA))
            fatal_at(line, "expected ',' and the file name after the file number, found %s", px_tok_desc(px_cur(p)));
        s->cond = px_expr(p);
        if (px_accept(p, TK_COMMA))
            s->value = px_expr(p);
        px_expect_end(p);
        return s;
    }
    if (px_accept_kw(p, "FOR")) {
        static const char *const modes[] = {"RANDOM", "BINARY", "INPUT", "OUTPUT", "APPEND", NULL};
        for (int i = 0; modes[i]; i++)
            if (px_accept_kw(p, modes[i])) {
                s->mode = i + 1;
                break;
            }
        if (!s->mode)
            fatal_at(line, "OPEN mode %s is not supported (RANDOM, BINARY, INPUT, OUTPUT or APPEND)",
                     px_tok_desc(px_cur(p)));
    } else {
        s->mode = 1;
    }
    if (px_accept_kw(p, "ACCESS")) {
        if (px_accept_kw(p, "READ"))
            s->mode |= (px_accept_kw(p, "WRITE") ? 1 : 2) << 4;
        else if (px_accept_kw(p, "WRITE"))
            s->mode |= 3 << 4;
        else
            fatal_at(line, "expected READ, WRITE or READ WRITE after ACCESS, found %s", px_tok_desc(px_cur(p)));
    }
    /* SHARED and LOCK READ | WRITE | READ WRITE after ACCESS: libqb's gfs_open
     * ignores the restrictions on every non-Windows target (GFS_C), so they
     * are parsed and dropped (conformance/open_lock_clauses, ADR-1328) */
    if (px_accept_kw(p, "LOCK")) {
        if (px_accept_kw(p, "READ"))
            px_accept_kw(p, "WRITE");
        else if (!px_accept_kw(p, "WRITE"))
            fatal_at(line, "expected READ, WRITE or READ WRITE after LOCK, found %s", px_tok_desc(px_cur(p)));
    } else {
        px_accept_kw(p, "SHARED");
    }
    px_expect_kw(p, "AS");
    px_accept(p, TK_HASH);
    s->b = px_expr(p);
    if (px_accept_kw(p, "LEN")) {
        Token *t = px_cur(p);
        if (t->kind != TK_OP || strcmp(t->text, "="))
            fatal_at(line, "expected '=' after LEN, found %s", px_tok_desc(t));
        px_advance(p);
        s->value = px_expr(p);
    }
    px_expect_end(p);
    return s;
}

static void sema_open(Sema *s, Stmt *st) {
    sx_expr(s, st->a);
    sx_need_str(st->a, "OPEN");
    sx_expr(s, st->b);
    sx_need_num(st->b, "OPEN");
    if (st->cond) {
        sx_expr(s, st->cond);
        sx_need_str(st->cond, "OPEN");
    }
    if (st->value) {
        sx_expr(s, st->value);
        sx_need_num(st->value, "OPEN ... LEN =");
    }
}

static void emit_open(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    if (st->mode == 64) {
        sb_puts(&b, RT("open_gw") "(");
        ex_expr(&b, st->a);
        sb_puts(&b, ", ");
        ex_as(&b, st->b, 'L');
        sb_puts(&b, ", ");
        ex_expr(&b, st->cond);
        sb_puts(&b, ", ");
        if (st->value)
            ex_as(&b, st->value, 'Q');
        else
            sb_putc(&b, '0');
        sb_printf(&b, ", %d);", st->value ? 1 : 0);
        emit_stmt_text(E, &b);
        return;
    }
    sb_puts(&b, RT("open") "(");
    ex_expr(&b, st->a);
    sb_printf(&b, ", %d, %d, ", st->mode & 15, st->mode >> 4);
    ex_as(&b, st->b, 'L');
    sb_puts(&b, ", ");
    if (st->value)
        ex_as(&b, st->value, 'Q');
    else
        sb_putc(&b, '0');
    sb_printf(&b, ", %d);", st->value ? 1 : 0);
    emit_stmt_text(E, &b);
}

/* LOCK [#]n [, record | [start] TO end] and UNLOCK, the same forms (sub_lock,
 * sub_unlock): a is the file, b the start, value the end; mode bit 0 is a given
 * start, bit 1 a given end. */
static Stmt *parse_lock(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    px_accept(p, TK_HASH);
    s->a = px_expr(p);
    if (px_accept(p, TK_COMMA)) {
        s->b = px_expr(p);
        s->mode = 1;
        if (px_accept_kw(p, "TO")) {
            s->value = px_expr(p);
            s->mode |= 2;
        }
    }
    px_expect_end(p);
    return s;
}

static void sema_lock(Sema *s, Stmt *st) {
    sx_expr(s, st->a);
    sx_need_num(st->a, st->def->kw);
    if (st->b) {
        sx_expr(s, st->b);
        sx_need_num(st->b, st->def->kw);
    }
    if (st->value) {
        sx_expr(s, st->value);
        sx_need_num(st->value, st->def->kw);
    }
}

static void emit_lock(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_printf(&b, QBOOSTER_RT_PREFIX "%s(", !strcmp(st->def->kw, "LOCK") ? "lock" : "unlock");
    ex_as(&b, st->a, 'L');
    sb_puts(&b, ", ");
    if (st->b)
        ex_as(&b, st->b, 'Q');
    else
        sb_putc(&b, '0');
    sb_puts(&b, ", ");
    if (st->value)
        ex_as(&b, st->value, 'Q');
    else
        sb_putc(&b, '0');
    sb_printf(&b, ", %d);", st->mode);
    emit_stmt_text(E, &b);
}

/* FIELD [#]n, width AS string$ [, width AS string$]... (field_new, field_add;
 * conformance/field_random): a is the file, args the widths, targets the strings
 * in order (a variable-length STRING variable or array element only) */
static Stmt *parse_field(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    px_accept(p, TK_HASH);
    s->a = px_expr(p);
    do {
        px_expect(p, TK_COMMA, "','");
        px_add_arg(s, px_expr(p));
        px_expect_kw(p, "AS");
        px_add_arg(s, px_variable(p));
    } while (px_cur(p)->kind == TK_COMMA);
    px_expect_end(p);
    return s;
}

static void sema_field(Sema *s, Stmt *st) {
    sx_expr(s, st->a);
    sx_need_num(st->a, "FIELD");
    for (int i = 0; i < st->nargs; i += 2) {
        sx_expr(s, st->args[i]);
        sx_need_num(st->args[i], "FIELD");
        sx_target_as(s, st->args[i + 1], "Expected variable-name");
        sx_need_str(st->args[i + 1], "FIELD");
        if (st->args[i + 1]->fixlen)
            fatal_at(st->line, "Fixed length strings cannot be used in a FIELD statement");
    }
}

static void emit_field(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, "{ " RT("field_new") "(");
    ex_as(&b, st->a, 'L');
    sb_puts(&b, "); ");
    for (int i = 0; i < st->nargs; i += 2) {
        if (ex_calls(st->args[i]) || ex_calls(st->args[i + 1])) {
            emit_stmt_text(E, &b);
            sb_init(&b);
            ex_hold(E, (const ExHold[]){{st->args[i], 0, 1}, {st->args[i + 1], 1, 1}}, 2, 0);
        }
        sb_puts(&b, RT("field_add") "(");
        ex_string_target(&b, st->args[i + 1]);
        sb_puts(&b, ", ");
        ex_as(&b, st->args[i], 'Q');
        sb_puts(&b, "); ");
    }
    sb_puts(&b, "}");
    emit_stmt_text(E, &b);
}

/* LSET string = text and RSET string = text (sub_lset, sub_rset; conformance/lset_rset) */
static Stmt *parse_lrset(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    s->target = px_variable(p);
    Token *t = px_cur(p);
    if (t->kind != TK_OP || strcmp(t->text, "="))
        fatal_at(line, "Expected %s stringvariable=string", d->kw);
    px_advance(p);
    s->a = px_expr(p);
    px_expect_end(p);
    return s;
}

static void sema_lrset(Sema *s, Stmt *st) {
    sx_target_as(s, st->target, "Expected variable-name");
    if (st->target->qt != QT_STRING)
        fatal_at(st->line, "LSET/RSET expects a string variable/array-element as its first argument");
    sx_expr(s, st->a);
    sx_need_str(st->a, st->def->kw);
}

static void emit_lrset(Emitter *E, Stmt *st) {
    int is_l = !strcmp(st->def->kw, "LSET");
    Expr *v = st->target;
    StrBuf b;
    ex_hold(E, (const ExHold[]){{st->a, 0, 1}, {v, 1, 1}}, 2, 0);
    sb_init(&b);
    if (v->fixlen) {
        sb_printf(&b, QBOOSTER_RT_PREFIX "%s_fix(", is_l ? "lset" : "rset");
        ex_fixstr_ptr(&b, v);
        sb_printf(&b, ", %d, ", v->fixlen);
    } else {
        sb_printf(&b, QBOOSTER_RT_PREFIX "%s(", is_l ? "lset" : "rset");
        ex_string_target(&b, v);
        sb_puts(&b, ", ");
    }
    ex_expr(&b, st->a);
    sb_puts(&b, ");");
    emit_stmt_text(E, &b);
}

/* CLOSE [[#]n [, [#]n]...] */
static Stmt *parse_close(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    while (!px_at_end(p)) {
        px_accept(p, TK_HASH);
        px_add_arg(s, px_expr(p));
        if (!px_accept(p, TK_COMMA))
            break;
    }
    px_expect_end(p);
    return s;
}

static void sema_close(Sema *s, Stmt *st) {
    for (int i = 0; i < st->nargs; i++) {
        sx_expr(s, st->args[i]);
        sx_need_num(st->args[i], "CLOSE");
    }
}

static void emit_close(Emitter *E, Stmt *st) {
    if (!st->nargs) {
        ex_line(E, RT("close") "(0, 0);");
        return;
    }
    for (int i = 0; i < st->nargs; i++) {
        StrBuf b;
        sb_init(&b);
        sb_puts(&b, RT("close") "(");
        ex_as(&b, st->args[i], 'L');
        sb_puts(&b, ", 1);");
        emit_stmt_text(E, &b);
    }
}

/* Console INPUT and LINE INPUT: INPUT [;] ["prompt"{;|,}] var[, var]... and
 * LINE INPUT [;] ["prompt"{;|,}] var$ (qb64pe's xinput). The prompt is a string
 * literal in st->b; mode is 1 for a newline (no ';' first, which the console never
 * writes) plus 2 for the "? " after the prompt (a ';' after it or no prompt; never
 * for LINE INPUT). The variables are in st->args (conformance/input_console,
 * line_input_console; ADR-1290). */
static void parse_kbd_input(Parser *p, Stmt *s, int line, int lineinput) {
    static const char syntax[] = "Syntax error - Reference: INPUT [;] \"[Question or statement text]\"{,|;} variable[, ...] or INPUT ; variable[, ...]";
    int question = !lineinput;
    s->mode = px_accept(p, TK_SEMI) ? 0 : 1;
    if (px_cur(p)->kind == TK_STRING) {
        TokKind after = px_peek(p, 1)->kind;
        if (after != TK_SEMI && after != TK_COMMA)
            fatal_at(line, "%s", syntax);
        s->b = px_expr(p);
        if (px_accept(p, TK_SEMI)) {
            if (lineinput)
                question = 0;
        } else {
            px_expect(p, TK_COMMA, "','");
            question = 0;
        }
    }
    if (px_at_end(p))
        fatal_at(line, "%s", syntax);
    do
        px_add_arg(s, px_variable(p));
    while (px_accept(p, TK_COMMA));
    px_expect_end(p);
    if (lineinput && s->nargs > 1)
        fatal_at(line, "Too many variables");
    if (question)
        s->mode |= 2;
}

static void sema_kbd_input(Sema *s, Stmt *st, int lineinput) {
    if (st->b)
        sx_expr(s, st->b);
    for (int i = 0; i < st->nargs; i++) {
        Expr *t = st->args[i];
        sx_target_as(s, t, "Expected variable");
        if (lineinput && t->qt != QT_STRING)
            fatal_at(t->line, "Expected string variable");
        if (t->kind == EX_INDEX && qt_is_bit(t->qt))
            fatal_at(t->line, "INPUT cannot handle _BIT array elements");
    }
}

/* The store of value into number target i of the statement; only if the keys reached its field
 * when after is set. A _BIT variable is never stored (libqb skips ISOFFSETINBITS). late: a subscript
 * calls a FUNCTION, so the element's address is taken anew for each store. */
static void kbd_store(Emitter *E, Expr *t, int i, const char *value, int after, int late) {
    StrBuf b;
    if (t->qt == QT_STRING || qt_is_bit(t->qt))
        return;
    sb_init(&b);
    if (after)
        sb_printf(&b, "if (qbt[%d].set) { ", i);
    if (t->kind == EX_INDEX && !late) {
        char off[16];
        snprintf(off, sizeof off, "qbi%d", i);
        ex_elem_store(&b, t, off, value);
    } else {
        ex_num_store(&b, t, value);
    }
    if (after)
        sb_puts(&b, " }");
    emit_stmt_text(E, &b);
}

/* The statement as qb64pe lays it out: the prompt, then every variable's reference
 * (an array element's subscripts are checked here, before any key is read, and an
 * error pending ends the statement), then the keys; the numbers are stored after
 * them, a _BIT variable not at all. */
static void emit_kbd_input(Emitter *E, Stmt *st, int lineinput) {
    StrBuf b;
    int n = st->nargs, late = 0;
    for (int i = 0; i < n; i++)
        late = late || ex_calls(st->args[i]);
    sb_init(&b);
    sb_printf(&b, "{ " RT("input_target") " qbt[%d] = {{0}};", n);
    for (int i = 0; i < n && !late; i++)
        if (st->args[i]->kind == EX_INDEX && st->args[i]->qt != QT_STRING)
            sb_printf(&b, " int64_t qbi%d;", i);
    emit_stmt_text(E, &b);
    if (st->b) {
        sb_init(&b);
        sb_puts(&b, RT("print_raw") "(");
        ex_expr(&b, st->b);
        sb_puts(&b, ", 0);");
        emit_stmt_text(E, &b);
    }
    if (st->mode & 2)
        ex_line(E, RT("print_raw") "(" RT("str_lit") "(\"? \", 2), 0);");
    /* the subscripts of every target once, in turn (conformance/elem_ref_input) */
    ExHold *refs = xcalloc((size_t)n, sizeof *refs);
    for (int i = 0; late && i < n; i++)
        refs[i] = (ExHold){st->args[i], 1, 1};
    ex_hold(E, refs, n, 1);
    free(refs);
    for (int i = 0; i < n; i++) {
        Expr *t = st->args[i];
        sb_init(&b);
        if (t->qt == QT_STRING) {
            sb_printf(&b, "qbt[%d].flags = 1; qbt[%d].fixlen = %d; qbt[%d].str = ", i, i, t->fixlen, i);
            ex_string_target(&b, t);
            sb_putc(&b, ';');
        } else {
            sb_printf(&b, "qbt[%d].flags = %d; qbt[%d].bits = %d;", i,
                      (qt_is_float(t->qt) ? 2 : 0) | (qt_is_unsigned(t->qt) ? 4 : 0), i, qt_bits(t->qt));
            if (t->kind == EX_INDEX && !late) {
                sb_printf(&b, " qbi%d = ", i);
                ex_arr_offset(&b, t);
                sb_putc(&b, ';');
            }
        }
        emit_stmt_text(E, &b);
    }
    /* qbs_input clears every variable first, then assigns the fields the text reaches: two
     * targets that are one variable end with the first field's value or the second's */
    ex_line(E, "if (!" RT("new_error") ") {");
    for (int i = 0; i < n; i++)
        kbd_store(E, st->args[i], i, "0", 0, late);
    ex_line(E, "}");
    ex_line(E, RT("console_input") "(qbt, %d, %d, %d);", n, st->mode & 1, lineinput);
    ex_line(E, "if (!" RT("new_error") ") {");
    for (int i = 0; i < n; i++) {
        Expr *t = st->args[i];
        char v[64];
        snprintf(v, sizeof v, "(%s)qbt[%d].%c", qt_ctype(t->qt), i, qt_is_float(t->qt) ? 'f' : 'i');
        kbd_store(E, t, i, v, 1, late);
    }
    ex_line(E, "} }");
}

/* LINE INPUT #n, var$ */
static Stmt *parse_line_input(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    if (!px_accept(p, TK_HASH)) {
        parse_kbd_input(p, s, line, 1);
        return s;
    }
    s->a = px_expr(p);
    px_expect(p, TK_COMMA, "','");
    s->target = px_variable(p);
    px_expect_end(p);
    return s;
}

static void sema_line_input(Sema *s, Stmt *st) {
    if (!st->a) {
        sema_kbd_input(s, st, 1);
        return;
    }
    sx_expr(s, st->a);
    sx_need_num(st->a, "LINE INPUT #");
    sx_target_as(s, st->target, "Expected variable-name");
    sx_need_str(st->target, "LINE INPUT #");
}

static void emit_line_input(Emitter *E, Stmt *st) {
    if (!st->a) {
        emit_kbd_input(E, st, 1);
        return;
    }
    StrBuf b;
    ex_hold(E, (const ExHold[]){{st->a, 0, 1}, {st->target, 1, 1}}, 2, 0);
    sb_init(&b);
    sb_puts(&b, RT("file_line_input") "(");
    ex_as(&b, st->a, 'L');
    sb_puts(&b, ", ");
    ex_string_target(&b, st->target);
    sb_puts(&b, ");");
    emit_stmt_text(E, &b);
}

/* INPUT #n, var [, var]... */
static Stmt *parse_input(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    if (!px_accept(p, TK_HASH)) {
        parse_kbd_input(p, s, line, 0);
        return s;
    }
    s->a = px_expr(p);
    px_expect(p, TK_COMMA, "','");
    do
        px_add_arg(s, px_variable(p));
    while (px_accept(p, TK_COMMA));
    px_expect_end(p);
    return s;
}

static void sema_input(Sema *s, Stmt *st) {
    if (!st->a) {
        sema_kbd_input(s, st, 0);
        return;
    }
    sx_expr(s, st->a);
    sx_need_num(st->a, "INPUT #");
    for (int i = 0; i < st->nargs; i++)
        sx_target_as(s, st->args[i], "Expected variable-name");
}

/* One read per target, each skipped once an earlier one has raised an error
 * (libqb jumps past the rest); a failed numeric read still stores 0. */
static void emit_input(Emitter *E, Stmt *st) {
    if (!st->a) {
        emit_kbd_input(E, st, 0);
        return;
    }
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, "int32_t qbf = ");
    ex_as(&b, st->a, 'L');
    sb_putc(&b, ';');
    char *fno = sb_take(&b);
    ex_line(E, "{ %s", fno);
    free(fno);
    for (int i = 0; i < st->nargs; i++) {
        Expr *t = st->args[i];
        sb_init(&b);
        sb_puts(&b, "if (!" RT("new_error") ") ");
        if (t->qt == QT_STRING) {
            /* a STRING * n target takes its field back at once: a later one can be the same variable, or
             * its subscript can resize the array (conformance/input_fixstr_targets) */
            if (t->fixlen)
                sb_puts(&b, "{ size_t qbq = " RT("tmp_mark") "(); ");
            sb_puts(&b, RT("file_input_string") "(qbf, ");
            ex_string_target(&b, t);
            sb_puts(&b, ");");
            if (t->fixlen)
                sb_puts(&b, " " RT("fixstr_flush") "(qbq); }");
        } else {
            StrBuf vb;
            sb_init(&vb);
            if (t->qt == QT_UINT64 || t->qt == QT_UOFFSET)
                sb_puts(&vb, RT("file_input_uint64") "(qbf)");
            else if (t->qt == QT_INT64 || t->qt == QT_OFFSET)
                sb_puts(&vb, RT("file_input_int64") "(qbf)");
            else
                sb_printf(&vb, "(%s)" RT("file_input_float") "(qbf, %d, %d)", qt_ctype(t->qt), qt_bits(t->qt),
                          qt_is_float(t->qt) | (qt_is_unsigned(t->qt) ? 2 : 0));
            char *v = sb_take(&vb);
            ex_num_store(&b, t, v);
            free(v);
        }
        emit_stmt_text(E, &b);
    }
    ex_line(E, "}");
}

/* WRITE [#n,] [item [, item]...] */
static Stmt *parse_write(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    if (px_accept(p, TK_HASH)) {
        s->a = px_expr(p);
        px_expect(p, TK_COMMA, "',' after the file number");
    }
    while (!px_at_end(p)) {
        px_add_arg(s, px_expr(p));
        if (!px_accept(p, TK_COMMA))
            break;
    }
    px_expect_end(p);
    return s;
}

static void sema_write(Sema *s, Stmt *st) {
    if (st->a) {
        sx_expr(s, st->a);
        sx_need_num(st->a, "WRITE #");
    }
    for (int i = 0; i < st->nargs; i++)
        sx_expr(s, st->args[i]);
}

static void emit_write(Emitter *E, Stmt *st) {
    StrBuf fb;
    char *fno = NULL;
    if (st->a) {
        sb_init(&fb);
        ex_as(&fb, st->a, 'L');
        char *fx = sb_take(&fb);
        ex_line(E, "{ int32_t pfile = " RT("file_ctx_begin") "(%s);", fx);
        free(fx);
        fno = xstrdup("pfile");
    }
    if (!st->nargs) {
        if (fno)
            ex_line(E, RT("file_print") "(%s, " RT("str_lit") "(\"\", 0), 0, 0, 1);", fno);
        else
            ex_line(E, RT("print_newline") "();");
    }
    for (int i = 0; i < st->nargs; i++) {
        Expr *e = st->args[i];
        StrBuf b;
        sb_init(&b);
        if (fno)
            sb_printf(&b, RT("file_write") "(%s, ", fno);
        else
            sb_puts(&b, RT("write") "(");
        if (e->qt == QT_STRING)
            ex_expr(&b, e);
        else
            ex_str_of(&b, e);
        sb_printf(&b, ", %d, %d);", e->qt == QT_STRING, i == st->nargs - 1);
        emit_stmt_text(E, &b);
    }
    if (fno)
        ex_line(E, RT("file_ctx_end") "(); }");
    free(fno);
}

/* GET [#]n, [position], variable and PUT [#]n, [position], variable: the
 * position is a record number in a RANDOM file and a 1-based byte position
 * in a BINARY one. A variable-length STRING goes through libqb's sub_get2 and
 * sub_put2 (qbrt_get_str, qbrt_put_str; qb64pe rejects any other string expression
 * with "Expected variable name/array element", errors/getput_put_*),
 * anything else as its bytes through sub_get and sub_put: a number as it is
 * stored, a STRING * n as its n bytes, a TYPE packed (emit.c, U_<name>_pack). */
static Stmt *parse_getput(Parser *p, const StmtDef *d, int line) {
    /* ( or STEP first: the graphics forms (qb64pe's secondargmustbe) */
    if (px_cur(p)->kind == TK_LPAREN || px_is_kw(px_cur(p), "STEP"))
        return gfx_getput_parse(p, d, line);
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    px_accept(p, TK_HASH);
    s->a = px_expr(p);
    if (px_at_end(p))
        return s;
    px_expect(p, TK_COMMA, "','");
    if (px_cur(p)->kind != TK_COMMA)
        s->b = px_expr(p);
    if (!px_accept(p, TK_COMMA)) {
        px_expect_end(p);
        return s;
    }
    if (strcmp(d->kw, "GET")) {
        s->value = px_expr(p);
    } else {
        int depth = 0;
        while (px_accept(p, TK_LPAREN))
            depth++;
        s->value = px_variable(p);
        while (depth--)
            px_expect(p, TK_RPAREN, "')'");
    }
    px_expect_end(p);
    return s;
}

static int is_var_ref(Expr *e) {
    return (e->kind == EX_VAR && e->var && e->var->kind != VK_CONST) || e->kind == EX_INDEX || e->kind == EX_FIELD;
}

static int udt_has_float(Udt *u) {
    for (int i = 0; i < u->nfields; i++)
        if (u->fields[i].type == QT_FLOAT || (u->fields[i].type == QT_UDT && udt_has_float(u->fields[i].udt)))
            return 1;
    return 0;
}

static void udt_mark_fileio(Udt *u, int dir) {
    u->fileio |= dir;
    for (int i = 0; i < u->nfields; i++)
        if (u->fields[i].type == QT_UDT)
            udt_mark_fileio(u->fields[i].udt, dir);
}

static void sema_getput(Sema *s, Stmt *st) {
    const char *what = st->def->kw;
    int is_get = !strcmp(what, "GET");
    Expr *v = st->value;
    if (st->mode & GETPUT_GFX) {
        gfx_getput_sema(s, st);
        return;
    }
    sx_expr(s, st->a);
    sx_need_num(st->a, what);
    if (st->b) {
        sx_expr(s, st->b);
        sx_need_num(st->b, what);
    }
    if (!v)
        return;
    if (v->kind == EX_CALL && v->nargs == 0)
        fatal_at(st->line, "%s of a whole array is not supported", what);
    if (is_get)
        sx_target_as(s, v, "Expected variable name/array element");
    else
        sx_expr(s, v);
    if (!is_var_ref(v))
        fatal_at(st->line, "%s needs a variable or array element", what);
    if (qt_is_bit(v->qt))
        fatal_at(st->line, "Variable/element cannot be _BIT aligned");
    if (v->qt == QT_STRING && !v->fixlen)
        return;
    if (v->qt == QT_FLOAT || (v->qt == QT_UDT && !v->udt->builtin && udt_has_float(v->udt)))
        fatal_at(st->line, "%s of _FLOAT is not supported (qb64pe's _FLOAT is 32 bytes wide)", what);
    if (v->qt == QT_UDT) {
        if (v->udt->builtin)
            fatal_at(st->line, "%s of a _MEM value is not supported", what);
        if (v->udt->has_strings)
            fatal_at(st->line, "%s of a TYPE with a variable-length STRING element is not possible (it has no fixed size)",
                     what);
        udt_mark_fileio(v->udt, is_get ? 2 : 1);
    }
}

static void emit_getput(Emitter *E, Stmt *st) {
    int is_get = !strcmp(st->def->kw, "GET");
    Expr *v = st->value;
    StrBuf args, b, lv;
    if (st->mode & GETPUT_GFX) {
        gfx_getput_emit(E, st);
        return;
    }
    /* PUT of a string reads it before the other operands, and qb64pe's text of it is there twice */
    int put_str = v && v->qt == QT_STRING && !v->fixlen && !is_get;
    ex_hold(E, (const ExHold[]){{v, !put_str, put_str ? 2 : 1}, {st->b, 0, 1}, {st->a, 0, 1}}, 3, 0);
    sb_init(&args);
    ex_as(&args, st->a, 'L');
    sb_puts(&args, ", ");
    if (st->b)
        ex_as(&args, st->b, 'Q');
    else
        sb_putc(&args, '0');
    char *fp = sb_take(&args);
    int passed = st->b ? 1 : 0;
    sb_init(&b);
    sb_init(&lv);
    if (!v) {
        /* no variable: the record goes through the FIELD buffer (field_get, field_put) */
        sb_printf(&b, RT("field_%s") "(%s, %d);", is_get ? "get" : "put", fp, passed);
    } else if (v->qt == QT_STRING && !v->fixlen) {
        sb_printf(&b, is_get ? RT("get_str") "(%s, " : RT("put_str") "(%s, ", fp);
        if (is_get)
            ex_string_target(&b, v);
        else
            ex_expr(&b, v);
        sb_printf(&b, ", %d);", passed);
    } else if (v->qt == QT_UDT) {
        const char *u = v->udt->cname;
        ex_lvalue(&lv, v);
        if (is_get)
            sb_printf(&b,
                      "{ %s *qbp = &(%s); unsigned char qbb[%s_bytes]; if (" RT("get_bytes") "(%s, qbb, %s_bytes, %d)) "
                      "%s_unpack(qbp, qbb); }",
                      u, lv.s, u, fp, u, passed, u);
        else
            sb_printf(&b,
                      "{ unsigned char qbb[%s_bytes]; %s_pack(&(%s), qbb); " RT("put_bytes") "(%s, qbb, %s_bytes, %d); }",
                      u, u, lv.s, fp, u, passed);
    } else if (v->fixlen) {
        ex_fixstr_ptr(&lv, v);
        sb_printf(&b, "%s(%s, %s, %d, %d);", is_get ? RT("get_bytes") : RT("put_bytes"), fp, lv.s, v->fixlen,
                  passed);
    } else {
        /* a number's little-endian bytes, as qb64pe writes them on any host (runtime/core/qbrt.h) */
        int len = qt_bits(v->qt) / 8;
        ex_lvalue(&lv, v);
        if (is_get)
            sb_printf(&b,
                      "{ void *qbp = &(%s); unsigned char qbb[%d]; if (" RT("get_bytes") "(%s, qbb, %d, %d)) " RT(
                          "le_copy") "(qbp, qbb, %d, %d); }",
                      lv.s, len, fp, len, passed, len, len);
        else
            sb_printf(&b,
                      "{ unsigned char qbb[%d]; " RT("le_copy") "(qbb, &(%s), %d, %d); " RT(
                          "put_bytes") "(%s, qbb, %d, %d); }",
                      len, lv.s, len, len, fp, len, passed);
    }
    sb_free(&lv);
    free(fp);
    emit_stmt_text(E, &b);
}

/* SEEK [#]n, position */
static Stmt *parse_seek(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    px_accept(p, TK_HASH);
    s->a = px_expr(p);
    px_expect(p, TK_COMMA, "','");
    s->b = px_expr(p);
    px_expect_end(p);
    return s;
}

static void sema_seek(Sema *s, Stmt *st) {
    sx_expr(s, st->a);
    sx_need_num(st->a, "SEEK");
    sx_expr(s, st->b);
    sx_need_num(st->b, "SEEK");
}

static void emit_seek(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("seek") "(");
    ex_as(&b, st->a, 'L');
    sb_puts(&b, ", ");
    ex_as(&b, st->b, 'Q');
    sb_puts(&b, ");");
    emit_stmt_text(E, &b);
}

/* NAME old$ AS new$ (libqb sub_name) */
static Stmt *parse_name(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    px_add_arg(s, px_expr(p));
    px_expect_kw(p, "AS");
    px_add_arg(s, px_expr(p));
    px_expect_end(p);
    return s;
}

/* INPUT$(n, [#]f), the parser drops the '#'; INPUT$(n) reads the keyboard, by a function of its
 * own, since only that one waits and yields */
static void type_input_dollar(Sema *s, Expr *e) {
    static const Builtin keys = {"INPUT$", "input_keys", "L", QT_STRING, 0, NULL, NULL, 0};
    if (!sx_args(s, &e->args, &e->nargs, "Ll", "INPUT$", e->line)) {
        e->bi = &keys;
        e->nargs = 1;
    }
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

const Builtin file_funcs[] = {
    {"INPUT$", "input_file", "LL", QT_STRING, 0, type_input_dollar, NULL, 0},
    {"EOF", "eof", "L", QT_LONG, 0, NULL, NULL, 0},
    {"LOF", "lof", "L", QT_INT64, 0, NULL, NULL, 0},
    {"SEEK", "seek_pos", "L", QT_INT64, 0, NULL, NULL, 0},
    {"LOC", "loc", "L", QT_INT64, 0, NULL, NULL, 0},
    {"FREEFILE", "freefile", "", QT_LONG, 1, NULL, NULL, 0},
    {"_FILEEXISTS", "fileexists", "S", QT_LONG, 0, NULL, NULL, 0},
    {"_DIREXISTS", "direxists", "S", QT_LONG, 0, NULL, NULL, 0},
    {"_READFILE$", "readfile", "S", QT_STRING, 0, NULL, NULL, 0},
    {"_FILES$", "files", "s", QT_STRING, 1, NULL, NULL, 0},
    {"_FULLPATH$", "fullpath", "S", QT_STRING, 0, NULL, NULL, 0},
    {"_DIR$", "known_dir", "S", QT_STRING, 0, NULL, NULL, 0},
    {"_OPENCLIENT", "openclient", "S", QT_LONG, 0, NULL, NULL, 0},
    {0},
};

const StmtDef file_stmts[] = {
    {"OPEN", NULL, NULL, NULL, parse_open, sema_open, emit_open},
    {"CLOSE", NULL, NULL, NULL, parse_close, sema_close, emit_close},
    {"LOCK", NULL, NULL, NULL, parse_lock, sema_lock, emit_lock},
    {"UNLOCK", NULL, NULL, NULL, parse_lock, sema_lock, emit_lock},
    {"FIELD", NULL, NULL, NULL, parse_field, sema_field, emit_field},
    {"FILES", NULL, "files_list", "s", NULL, NULL, NULL},
    {"RESET", NULL, "reset", "", NULL, NULL, NULL},
    {"LSET", NULL, NULL, NULL, parse_lrset, sema_lrset, emit_lrset},
    {"RSET", NULL, NULL, NULL, parse_lrset, sema_lrset, emit_lrset},
    {"LINE", "INPUT", NULL, NULL, parse_line_input, sema_line_input, emit_line_input},
    {"INPUT", NULL, NULL, NULL, parse_input, sema_input, emit_input},
    {"WRITE", NULL, NULL, NULL, parse_write, sema_write, emit_write},
    {"GET", NULL, NULL, NULL, parse_getput, sema_getput, emit_getput},
    {"PUT", NULL, NULL, NULL, parse_getput, sema_getput, emit_getput},
    {"SEEK", NULL, NULL, NULL, parse_seek, sema_seek, emit_seek},
    {"KILL", NULL, "kill", "S", NULL, NULL, NULL},
    {"NAME", NULL, "name", "SS", parse_name, NULL, NULL},
    {"MKDIR", NULL, "mkdir", "S", NULL, NULL, NULL},
    {"RMDIR", NULL, "rmdir", "S", NULL, NULL, NULL},
    {"CHDIR", NULL, "chdir", "S", NULL, NULL, NULL},
    {"_WRITEFILE", NULL, "writefile", "SS", NULL, NULL, NULL},
    {0},
};
