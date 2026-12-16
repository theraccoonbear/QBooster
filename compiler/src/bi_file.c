/* File I/O: OPEN, CLOSE, LINE INPUT #, INPUT #, WRITE, PUT #, KILL, MKDIR, RMDIR, CHDIR, _WRITEFILE
 * and the file functions (INPUT$ of a file, EOF, LOF, ...) (runtime/core/qbrt_file.c, ported from libqb's file.cpp;
 * conformance/file_io.bas, file_errors.bas, cwd.bas, writefile.bas). PRINT # is part of PRINT
 * (emit.c). */
#include "ext.h"
#include "names.h"

#include <stdlib.h>
#include <string.h>

static void emit_stmt_text(Emitter *E, StrBuf *b) {
    char *t = sb_take(b);
    ex_line(E, "%s", t);
    free(t);
}

/* OPEN name$ FOR INPUT|OUTPUT|APPEND|BINARY AS [#]n */
static Stmt *parse_open(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    s->a = px_expr(p);
    px_expect_kw(p, "FOR");
    static const char *const modes[] = {"BINARY", "INPUT", "OUTPUT", "APPEND", NULL};
    for (int i = 0; modes[i]; i++)
        if (px_accept_kw(p, modes[i])) {
            s->mode = i + 2;
            break;
        }
    if (!s->mode)
        fatal_at(line, "OPEN mode %s is not supported (INPUT, OUTPUT, APPEND or BINARY)",
                 px_tok_desc(px_cur(p)));
    if (px_is_kw(px_cur(p), "ACCESS") || px_is_kw(px_cur(p), "LOCK") || px_is_kw(px_cur(p), "SHARED"))
        fatal_at(line, "OPEN with ACCESS, LOCK or SHARED is not supported yet");
    px_expect_kw(p, "AS");
    px_accept(p, TK_HASH);
    s->b = px_expr(p);
    if (px_is_kw(px_cur(p), "LEN"))
        fatal_at(line, "OPEN ... LEN = is not supported yet");
    px_expect_end(p);
    return s;
}

static void sema_open(Sema *s, Stmt *st) {
    sx_expr(s, st->a);
    sx_need_str(st->a, "OPEN");
    sx_expr(s, st->b);
    sx_need_num(st->b, "OPEN");
}

static void emit_open(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("open") "(");
    ex_expr(&b, st->a);
    sb_printf(&b, ", %d, ", st->mode);
    ex_as(&b, st->b, 'L');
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

/* LINE INPUT #n, var$ */
static Stmt *parse_line_input(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    if (!px_accept(p, TK_HASH))
        fatal_at(line, "LINE INPUT from the keyboard is not supported yet");
    s->a = px_expr(p);
    px_expect(p, TK_COMMA, "','");
    s->target = px_variable(p);
    px_expect_end(p);
    return s;
}

static void sema_line_input(Sema *s, Stmt *st) {
    sx_expr(s, st->a);
    sx_need_num(st->a, "LINE INPUT #");
    sx_target(s, st->target);
    sx_need_str(st->target, "LINE INPUT #");
}

static void emit_line_input(Emitter *E, Stmt *st) {
    StrBuf b;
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
    if (!px_accept(p, TK_HASH))
        fatal_at(line, "INPUT from the keyboard is not supported yet");
    s->a = px_expr(p);
    px_expect(p, TK_COMMA, "','");
    do
        px_add_arg(s, px_variable(p));
    while (px_accept(p, TK_COMMA));
    px_expect_end(p);
    return s;
}

static void sema_input(Sema *s, Stmt *st) {
    sx_expr(s, st->a);
    sx_need_num(st->a, "INPUT #");
    for (int i = 0; i < st->nargs; i++)
        sx_target(s, st->args[i]);
}

/* One read per target, each skipped once an earlier one has raised an error
 * (libqb jumps past the rest); a failed numeric read still stores 0. */
static void emit_input(Emitter *E, Stmt *st) {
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
            sb_puts(&b, RT("file_input_string") "(qbf, ");
            ex_string_target(&b, t);
            sb_puts(&b, ");");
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
        fno = sb_take(&fb);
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
    free(fno);
}

/* PUT #n, [position], string-expression */
static Stmt *parse_put(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    px_accept(p, TK_HASH);
    s->a = px_expr(p);
    px_expect(p, TK_COMMA, "','");
    if (px_cur(p)->kind != TK_COMMA)
        s->b = px_expr(p);
    px_expect(p, TK_COMMA, "','");
    s->value = px_expr(p);
    px_expect_end(p);
    return s;
}

static void sema_put(Sema *s, Stmt *st) {
    sx_expr(s, st->a);
    sx_need_num(st->a, "PUT");
    if (st->b) {
        sx_expr(s, st->b);
        sx_need_num(st->b, "PUT");
    }
    sx_expr(s, st->value);
    if (st->value->qt != QT_STRING)
        fatal_at(st->line, "PUT of a number is not supported yet (only strings)");
}

static void emit_put(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("put_str") "(");
    ex_as(&b, st->a, 'L');
    sb_puts(&b, ", ");
    if (st->b)
        ex_as(&b, st->b, 'Q');
    else
        sb_putc(&b, '0');
    sb_puts(&b, ", ");
    ex_expr(&b, st->value);
    sb_printf(&b, ", %d);", st->b ? 1 : 0);
    emit_stmt_text(E, &b);
}

/* INPUT$(n, [#]f); the parser drops the '#' */
static void type_input_file(Sema *s, Expr *e) {
    if (e->nargs == 1)
        fatal_at(e->line, "INPUT$ from the keyboard is not supported yet");
    e->passed = sx_args(s, &e->args, &e->nargs, "LL", "INPUT$", e->line);
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

const Builtin file_funcs[] = {
    {"INPUT$", "input_file", "LL", QT_STRING, 0, type_input_file, NULL, 0},
    {"EOF", "eof", "L", QT_LONG, 0, NULL, NULL, 0},
    {"LOF", "lof", "L", QT_INT64, 0, NULL, NULL, 0},
    {"FREEFILE", "freefile", "", QT_LONG, 1, NULL, NULL, 0},
    {"_FILEEXISTS", "fileexists", "S", QT_LONG, 0, NULL, NULL, 0},
    {"_DIREXISTS", "direxists", "S", QT_LONG, 0, NULL, NULL, 0},
    {"_READFILE$", "readfile", "S", QT_STRING, 0, NULL, NULL, 0},
    {"_FILES$", "files", "s", QT_STRING, 1, NULL, NULL, 0},
    {"_OPENCLIENT", "openclient", "S", QT_LONG, 0, NULL, NULL, 0},
    {0},
};

const StmtDef file_stmts[] = {
    {"OPEN", NULL, NULL, NULL, parse_open, sema_open, emit_open},
    {"CLOSE", NULL, NULL, NULL, parse_close, sema_close, emit_close},
    {"LINE", "INPUT", NULL, NULL, parse_line_input, sema_line_input, emit_line_input},
    {"INPUT", NULL, NULL, NULL, parse_input, sema_input, emit_input},
    {"WRITE", NULL, NULL, NULL, parse_write, sema_write, emit_write},
    {"PUT", NULL, NULL, NULL, parse_put, sema_put, emit_put},
    {"KILL", NULL, "kill", "S", NULL, NULL, NULL},
    {"MKDIR", NULL, "mkdir", "S", NULL, NULL, NULL},
    {"RMDIR", NULL, "rmdir", "S", NULL, NULL, NULL},
    {"CHDIR", NULL, "chdir", "S", NULL, NULL, NULL},
    {"_WRITEFILE", NULL, "writefile", "SS", NULL, NULL, NULL},
    {0},
};
