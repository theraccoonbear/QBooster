/* String builtins and the MID$ statement. The runtime functions port
 * libqb's (runtime/core/qbrt_string.c, qbrt_val.c); argument kinds follow
 * the function table in qb64pe's source/subs_functions/subs_functions.bas.
 * Pinned by conformance/str_funcs.bas, str_mid_instr.bas, str_val.bas and
 * strings.bas. */
#include "ext.h"
#include "names.h"

#include <stdlib.h>
#include <string.h>

static void type_str(Sema *s, Expr *e) {
    if (e->nargs != 1 || !e->args[0])
        fatal_at(e->line, "STR$ takes one argument");
    sx_expr(s, e->args[0]);
    sx_need_num(e->args[0], "STR$");
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

static void emit_str(StrBuf *b, Expr *e) {
    ex_str_of(b, e->args[0]);
}

/* LEN of a string, or of a numeric variable (its size in bytes) */
static void type_len(Sema *s, Expr *e) {
    if (e->nargs != 1 || !e->args[0])
        fatal_at(e->line, "LEN takes one argument");
    Expr *x = e->args[0];
    if (x->kind == EX_CALL && x->nargs == 0)
        fatal_at(e->line, "'%s()' names a whole array, which only a SUB or FUNCTION argument can be", x->text);
    sx_expr(s, x);
    if (qt_is_bit(x->qt))
        fatal_at(e->line, "Variable/element cannot be _BIT aligned");
    if (x->qt != QT_STRING && x->kind != EX_VAR)
        fatal_at(e->line, "LEN of a numeric expression: use a string or a variable");
    e->qt = QT_LONG;
    e->ct = CT_INT;
}

static void emit_len(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    if (x->qt == QT_STRING) {
        sb_puts(b, "((int32_t)(");
        ex_expr(b, x);
        sb_puts(b, ")->len)");
    } else {
        sb_printf(b, "((int32_t)%d)", x->qt == QT_FLOAT ? 32 : qt_bits(x->qt) / 8);
    }
}

/* STRING$(n, code) or STRING$(n, text$) */
static void type_string(Sema *s, Expr *e) {
    if (e->nargs != 2 || !e->args[0] || !e->args[1])
        fatal_at(e->line, "STRING$ takes two arguments");
    sx_expr(s, e->args[0]);
    sx_need_num(e->args[0], "STRING$");
    sx_expr(s, e->args[1]);
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

static void emit_string(StrBuf *b, Expr *e) {
    const char *kinds = e->args[1]->qt == QT_STRING ? "LS" : "LL";
    ex_rt_call(b, e->args[1]->qt == QT_STRING ? "string_s" : "string_n", e->args, 2, kinds, 0);
}

/* TAB(column) and SPC(count) (func_tab, func_spc): strings that count from the cursor of
 * the write page, or inside PRINT # and WRITE # from the file's column, which the file
 * number, kept as a second argument, names (conformance/print_tab, print_spc,
 * print_tab_spc_file; ADR-1272). */
static void type_tab_spc(Sema *s, Expr *e) {
    e->passed = sx_args(s, &e->args, &e->nargs, "L", e->bi->name, e->line);
    Expr *file = sx_print_file(s);
    if (file) {
        e->args = xrealloc(e->args, 2 * sizeof *e->args);
        e->args[e->nargs++] = file;
    }
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

static void emit_tab_spc(StrBuf *b, Expr *e) {
    int tab = !strcmp(e->bi->name, "TAB");
    if (e->nargs == 2 && tab) {
        Expr *args[2] = {e->args[1], e->args[0]};
        ex_rt_call(b, "tab_file", args, 2, "LL", 0);
    } else {
        ex_rt_call(b, e->nargs == 2 ? "spc_file" : tab ? "tab" : "spc", e->args, 1, "L", 0);
    }
}

/* HEX$ and OCT$: integers keep their width for negative values (func_hex's
 * neg_size in digits, func_oct's neg_bits). qb64pe's evaluatefunc passes the
 * type's width, except that a 64-bit value passes 0 unless it is a variable
 * (HEX$(-1&&) is empty, HEX$(v&&) is not). Floats go through
 * func_hex_float / func_oct_float. */
static void type_hex(Sema *s, Expr *e) {
    if (e->nargs != 1 || !e->args[0])
        fatal_at(e->line, "%s takes one argument", e->bi->name);
    sx_expr(s, e->args[0]);
    sx_need_num(e->args[0], e->bi->name);
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

static void emit_hex(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    int hex = !strcmp(e->bi->name, "HEX$");
    if (qt_is_float(x->qt)) {
        /* the C value as it is: OCT$(1E+18) passes the double 1E+18 */
        sb_printf(b, QBOOSTER_RT_PREFIX "%s_float(", e->bi->rt);
        ex_expr(b, x);
        sb_putc(b, ')');
        return;
    }
    int bits = qt_bits(x->qt);
    int is_ref = x->kind == EX_VAR && x->var && x->var->kind != VK_CONST;
    if (bits == 64 && !is_ref)
        bits = 0;
    /* no conversion to the QB type: func_hex(70000, 4) for 70000~% (literal_narrow_suffix) */
    sb_printf(b, QBOOSTER_RT_PREFIX "%s((int64_t)(", e->bi->rt);
    ex_expr(b, x);
    sb_printf(b, "), %d)", hex ? (bits + 3) / 4 : bits);
}

/* VAL(text$[, type]) (qb64pe evaluatefunc, 'VAL support'): qbs_val<long double> without a
 * type and for SINGLE, DOUBLE and _FLOAT, qbs_val<int64_t> for a signed integer type and
 * qbs_val<uint64_t> for an unsigned one, so the result is a _FLOAT, an _INTEGER64 or an
 * _UNSIGNED _INTEGER64 whatever the width named (conformance/val_types.bas) */
static void type_val(Sema *s, Expr *e) {
    e->passed = sx_args(s, &e->args, &e->nargs, "S", "VAL", e->line);
    QType t = e->as_type;
    e->qt = t == QT_NONE || qt_is_float(t) ? QT_FLOAT : qt_is_unsigned(t) ? QT_UINT64 : QT_INT64;
    e->ct = qt_value_ctype(e->qt);
}

static void emit_val(StrBuf *b, Expr *e) {
    ex_rt_call(b, e->qt == QT_INT64 ? "val_i64" : e->qt == QT_UINT64 ? "val_u64" : "val", e->args, 1, "S", 0);
}

const Builtin str_funcs[] = {
    {"STR$", "str", "N", QT_STRING, 0, type_str, emit_str, 0},
    {"LEN", "len", "N", QT_LONG, 0, type_len, emit_len, 0},
    {"LEFT$", "left", "SL", QT_STRING, 0, NULL, NULL, 0},
    {"RIGHT$", "right", "SL", QT_STRING, 0, NULL, NULL, 0},
    {"MID$", "mid", "SLl", QT_STRING, 0, NULL, NULL, 0},
    {"LTRIM$", "ltrim", "S", QT_STRING, 0, NULL, NULL, 0},
    {"RTRIM$", "rtrim", "S", QT_STRING, 0, NULL, NULL, 0},
    {"UCASE$", "ucase", "S", QT_STRING, 0, NULL, NULL, 0},
    {"LCASE$", "lcase", "S", QT_STRING, 0, NULL, NULL, 0},
    {"CHR$", "chr", "L", QT_STRING, 0, NULL, NULL, 0},
    {"ASC", "asc", "Sl", QT_LONG, 0, NULL, NULL, 0},
    {"INSTR", "instr", "lSS", QT_LONG, 0, NULL, NULL, 0},
    {"_INSTRREV", "instrrev", "lSS", QT_LONG, 0, NULL, NULL, 0},
    {"SPACE$", "space", "L", QT_STRING, 0, NULL, NULL, 0},
    {"TAB", "tab", "L", QT_STRING, 0, type_tab_spc, emit_tab_spc, 0},
    {"SPC", "spc", "L", QT_STRING, 0, type_tab_spc, emit_tab_spc, 0},
    {"STRING$", "string", "LN", QT_STRING, 0, type_string, emit_string, 0},
    {"VAL", "val", "S", QT_FLOAT, 0, type_val, emit_val, 0},
    {"HEX$", "hex", "N", QT_STRING, 0, type_hex, emit_hex, 0},
    {"OCT$", "oct", "N", QT_STRING, 0, type_hex, emit_hex, 0},
    {0},
};

/* MID$(var$, start[, length]) = text$ (sub_mid) */
static Stmt *parse_mid_stmt(Parser *p, const StmtDef *d, int line) {
    (void)d;
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    px_expect(p, TK_LPAREN, "'(' after MID$");
    s->target = px_variable(p);
    px_expect(p, TK_COMMA, "','");
    px_add_arg(s, px_expr(p));
    if (px_accept(p, TK_COMMA))
        px_add_arg(s, px_expr(p));
    else
        px_add_arg(s, NULL);
    px_expect(p, TK_RPAREN, "')'");
    Token *t = px_cur(p);
    if (t->kind != TK_OP || strcmp(t->text, "="))
        fatal_at(t->line, "expected '=' after MID$(...), found %s", px_tok_desc(t));
    px_advance(p);
    s->value = px_expr(p);
    px_expect_end(p);
    return s;
}

static void sema_mid_stmt(Sema *s, Stmt *st) {
    sx_target_as(s, st->target, "MID$ expects a string variable/array-element as its first argument");
    sx_need_str(st->target, "MID$");
    st->nargs = st->args[1] ? 2 : 1;
    st->mode = sx_args(s, &st->args, &st->nargs, "Ll", "MID$", st->line);
    sx_expr(s, st->value);
    sx_need_str(st->value, "MID$");
}

static void emit_mid_stmt(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("mid_set") "(");
    ex_string_target(&b, st->target);
    sb_puts(&b, ", ");
    ex_as(&b, st->args[0], 'L');
    sb_puts(&b, ", ");
    if (st->args[1])
        ex_as(&b, st->args[1], 'L');
    else
        sb_putc(&b, '0');
    sb_puts(&b, ", ");
    ex_expr(&b, st->value);
    sb_printf(&b, ", %d);", st->mode);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

const StmtDef str_stmts[] = {
    {"MID$", NULL, NULL, NULL, parse_mid_stmt, sema_mid_stmt, emit_mid_stmt},
    {0},
};
