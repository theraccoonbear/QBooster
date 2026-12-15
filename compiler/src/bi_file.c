/* File I/O: OPEN, CLOSE, LINE INPUT #, PUT #, KILL, MKDIR and the file
 * functions (runtime/core/qbrt_file.c, ported from libqb's file.cpp;
 * conformance/file_io.bas, file_errors.bas). PRINT # is part of PRINT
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
    if (st->target->var->fixlen)
        fatal_at(st->line, "LINE INPUT # into a STRING * n variable is not supported yet");
}

static void emit_line_input(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("file_line_input") "(");
    ex_as(&b, st->a, 'L');
    sb_puts(&b, ", ");
    ex_lvalue(&b, st->target);
    sb_puts(&b, ");");
    emit_stmt_text(E, &b);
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

const Builtin file_funcs[] = {
    {"EOF", "eof", "L", QT_LONG, 0, NULL, NULL, 0},
    {"LOF", "lof", "L", QT_INT64, 0, NULL, NULL, 0},
    {"FREEFILE", "freefile", "", QT_LONG, 1, NULL, NULL, 0},
    {"_FILEEXISTS", "fileexists", "S", QT_LONG, 0, NULL, NULL, 0},
    {"_DIREXISTS", "direxists", "S", QT_LONG, 0, NULL, NULL, 0},
    {"_READFILE$", "readfile", "S", QT_STRING, 0, NULL, NULL, 0},
    {"_FILES$", "files", "s", QT_STRING, 1, NULL, NULL, 0},
    {0},
};

const StmtDef file_stmts[] = {
    {"OPEN", NULL, NULL, NULL, parse_open, sema_open, emit_open},
    {"CLOSE", NULL, NULL, NULL, parse_close, sema_close, emit_close},
    {"LINE", "INPUT", NULL, NULL, parse_line_input, sema_line_input, emit_line_input},
    {"PUT", NULL, NULL, NULL, parse_put, sema_put, emit_put},
    {"KILL", NULL, "kill", "S", NULL, NULL, NULL},
    {"MKDIR", NULL, "mkdir", "S", NULL, NULL, NULL},
    {0},
};
