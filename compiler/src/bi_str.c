/* String builtins and the MID$ and ASC statements. The runtime functions port
 * libqb's (runtime/core/qbrt_string.c, qbrt_val.c); argument kinds follow
 * the function table in qb64pe's source/subs_functions/subs_functions.bas.
 * Pinned by conformance/str_funcs.bas, str_mid_instr.bas, str_val.bas and
 * strings.bas; the QB64-PE additions by tostr_*.bas, bin_widths.bas,
 * str_trim_cmp.bas, str_base64.bas, str_hash.bas and str_url.bas. */
#include "ext.h"
#include "names.h"

#include <inttypes.h>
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

/* LEN of a string, or of a variable, array element or TYPE element: its size in bytes.
 * The size of a number, a STRING * n or a TYPE value is a constant; qb64pe evaluates no
 * subscript for it (evaluatetotyp with -5; conformance/len_type_array_elem,
 * len_array_elem). e->ival keeps that size, or -1 for a variable-length STRING. */
static void type_len(Sema *s, Expr *e) {
    if (e->nargs != 1 || !e->args[0])
        fatal_at(e->line, "LEN takes one argument");
    Expr *x = e->args[0];
    if (x->kind == EX_CALL && x->nargs == 0)
        fatal_at(e->line, "'%s()' names a whole array, which only a SUB or FUNCTION argument can be", x->text);
    sx_expr(s, x);
    if (qt_is_bit(x->qt))
        fatal_at(e->line, "Variable/element cannot be _BIT aligned");
    int ref = x->kind == EX_VAR || x->kind == EX_INDEX || x->kind == EX_FIELD;
    if (x->qt != QT_STRING && !ref)
        fatal_at(e->line, "LEN of a numeric expression: use a string or a variable");
    e->ival = -1;
    if (x->qt == QT_UDT) {
        if (x->udt->builtin)
            fatal_at(e->line, "LEN of a _MEM value is not supported");
        if (x->udt->has_strings)
            fatal_at(e->line, "UDT must have fixed size");
        e->ival = sx_udt_bytes(x->udt);
    } else if (x->qt == QT_STRING) {
        if (ref && x->fixlen)
            e->ival = x->fixlen;
        else if (x->kind == EX_VAR && x->var && x->var->deffix) /* a parameter typed by _DEFINE AS STRING * n: conformance/define_fixstr_procs */
            e->ival = x->var->deffix;
    } else {
        e->ival = qt_bits(x->qt) / 8;
    }
    e->qt = QT_LONG;
    e->ct = CT_INT;
}

static void emit_len(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    if (e->ival < 0) {
        sb_puts(b, "((int32_t)(");
        ex_expr(b, x);
        sb_puts(b, ")->len)");
    } else {
        sb_printf(b, "((int32_t)%" PRId64 ")", e->ival);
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
 * the write page, or from the file's column inside a PRINT # or WRITE # statement, a
 * FUNCTION it calls included (qbrt_file_ctx_begin; conformance/print_tab, print_spc,
 * print_tab_spc_file, file_number_once; ADR-1272). */
static void type_tab_spc(Sema *s, Expr *e) {
    e->passed = sx_args(s, &e->args, &e->nargs, "L", e->bi->name, e->line);
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

static void emit_tab_spc(StrBuf *b, Expr *e) {
    ex_rt_call(b, !strcmp(e->bi->name, "TAB") ? "tab" : "spc", e->args, 1, "L", 0);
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

/* _TOSTR$(number[, digits]): qb64pe passes the number cast to its QB type
 * (the -1 argument code, explicitreference), so the C++ overload of
 * qbs__tostr follows the QB type: the integer ones, float, double or long
 * double. digits is a LONG, passed or not (conformance/tostr_*). */
static void bad_count(Expr *e) {
    fatal_at(e->line, "Incorrect number of arguments - Reference: %s", bi_reference(e->bi->name));
}

/* qb64pe's evaluatefunc messages for an argument of the wrong kind: "String required for
 * function" when the function has one parameter, else "2nd function argument requires a
 * string" (str_nth$), and the same with "number" (conformance/errors/str_arg_*) */
static void need_kind(Expr *a, int nth, int nparams, int want_str) {
    static const char *const nths[] = {"1st", "2nd", "3rd"};
    int is_str = a->qt == QT_STRING;
    if (a->qt != QT_UDT && is_str == want_str)
        return;
    if (nparams == 1)
        fatal_at(a->line, "%s required for function", want_str ? "String" : "Number");
    fatal_at(a->line, "%s function argument requires a %s", nths[nth], want_str ? "string" : "number");
}

/* _TRIM$, _STRCMP, _STRICMP: fixed string parameters, emitted generically */
static void type_str_args(Sema *s, Expr *e) {
    int n = (int)strlen(e->bi->args);
    if (e->nargs != n)
        bad_count(e);
    for (int i = 0; i < n; i++) {
        if (!e->args[i])
            bad_count(e);
        sx_expr(s, e->args[i]);
        need_kind(e->args[i], i, n, 1);
    }
    e->qt = e->bi->ret;
    e->ct = e->qt == QT_STRING ? CT_STR : qt_value_ctype(e->qt);
}

static void type_tostr(Sema *s, Expr *e) {
    if (e->nargs < 1 || e->nargs > 2 || !e->args[0] || (e->nargs == 2 && !e->args[1]))
        bad_count(e);
    sx_expr(s, e->args[0]);
    if (e->args[0]->qt == QT_STRING || e->args[0]->qt == QT_UDT)
        fatal_at(e->line, "Number required for function");
    if (e->nargs == 2) {
        sx_expr(s, e->args[1]);
        need_kind(e->args[1], 1, 2, 0);
    }
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

/* _BIN$: qb64pe's special case says "Expected numeric value" for a string */
static void type_bin(Sema *s, Expr *e) {
    if (e->nargs != 1 || !e->args[0])
        bad_count(e);
    sx_expr(s, e->args[0]);
    if (e->args[0]->qt == QT_STRING || e->args[0]->qt == QT_UDT)
        fatal_at(e->line, "Expected numeric value");
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

/* _INFLATE$(data$[, originalSize&&]) */
static void type_inflate(Sema *s, Expr *e) {
    if (e->nargs < 1 || e->nargs > 2 || !e->args[0] || (e->nargs == 2 && !e->args[1]))
        bad_count(e);
    sx_expr(s, e->args[0]);
    need_kind(e->args[0], 0, 2, 1);
    if (e->nargs == 2) {
        sx_expr(s, e->args[1]);
        need_kind(e->args[1], 1, 2, 0);
    }
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

static void emit_inflate(StrBuf *b, Expr *e) {
    sb_puts(b, RT("inflate") "(");
    ex_as(b, e->args[0], 'S');
    if (e->nargs == 2) {
        sb_puts(b, ", ");
        ex_as(b, e->args[1], 'Q');
        sb_puts(b, ", 1)");
    } else {
        sb_puts(b, ", 0, 0)");
    }
}

static void emit_tostr(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    switch (x->qt) {
    case QT_SINGLE: sb_puts(b, RT("tostr_single") "((float)("); break;
    case QT_DOUBLE: sb_puts(b, RT("tostr_double") "((double)("); break;
    case QT_FLOAT: sb_puts(b, RT("tostr_float") "((long double)("); break;
    case QT_UINT64:
    case QT_UOFFSET: sb_puts(b, RT("tostr_u64") "((uint64_t)("); break;
    default: sb_printf(b, RT("tostr_i64") "((int64_t)(%s)(", qt_ctype(x->qt)); break;
    }
    ex_expr(b, x);
    sb_puts(b, "), ");
    if (e->nargs == 2) {
        ex_as(b, e->args[1], 'L');
        sb_puts(b, ", 1)");
    } else {
        sb_puts(b, "0, 0)");
    }
}

/* _BIN$: as HEX$ and OCT$, with func__bin's neg_bits the type's width (0 for
 * a 64-bit value that is not a variable) and func__bin_float for floats */
static void emit_bin(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    if (qt_is_float(x->qt)) {
        sb_puts(b, RT("bin_float") "(");
        ex_expr(b, x);
        sb_putc(b, ')');
        return;
    }
    int bits = qt_bits(x->qt);
    int is_ref = x->kind == EX_VAR && x->var && x->var->kind != VK_CONST;
    if (bits == 64 && !is_ref)
        bits = 0;
    sb_puts(b, RT("bin") "((int64_t)(");
    ex_expr(b, x);
    sb_printf(b, "), %d)", bits);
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
    {"_BIN$", "bin", "N", QT_STRING, 0, type_bin, emit_bin, 0},
    {"_TOSTR$", "tostr", "Nl", QT_STRING, 0, type_tostr, emit_tostr, 0},
    {"_TRIM$", "trim", "S", QT_STRING, 0, type_str_args, NULL, 0},
    {"_STRCMP", "strcmp", "SS", QT_LONG, 0, type_str_args, NULL, 0},
    {"_STRICMP", "stricmp", "SS", QT_LONG, 0, type_str_args, NULL, 0},
    {"_BASE64ENCODE$", "base64encode", "S", QT_STRING, 0, type_str_args, NULL, 0},
    {"_BASE64DECODE$", "base64decode", "S", QT_STRING, 0, type_str_args, NULL, 0},
    {"_CRC32", "crc32", "S", QT_ULONG, 0, type_str_args, NULL, 0},
    {"_ADLER32", "adler32", "S", QT_ULONG, 0, type_str_args, NULL, 0},
    {"_INFLATE$", "inflate", "Sq", QT_STRING, 0, type_inflate, emit_inflate, 0},
    {"_MD5$", "md5", "S", QT_STRING, 0, type_str_args, NULL, 0},
    {"_ENCODEURL$", "encodeurl", "S", QT_STRING, 0, type_str_args, NULL, 0},
    {"_DECODEURL$", "decodeurl", "S", QT_STRING, 0, type_str_args, NULL, 0},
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
    ex_hold(E, (const ExHold[]){{st->value, 0, 1}, {st->args[1], 0, 1}, {st->args[0], 0, 1}, {st->target, 1, 1}}, 4, 0);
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

/* ASC(var$[, position]) = code (qb64pe.bas, 'ASC statement (fully inline)'; conformance/asc_stmt):
 * target, position and code are evaluated in that order, each only if no error is pending;
 * st->target is the string, args[0] the position (NULL: 1), value the code. */
static Stmt *parse_asc_stmt(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    if (!px_accept(p, TK_LPAREN))
        fatal_at(line, "Expected ( after ASC");
    if (px_cur(p)->kind == TK_COMMA)
        fatal_at(line, "Expected ASC ( ... , ... ) = ...");
    s->target = px_expr(p);
    Expr *pos = NULL;
    if (px_accept(p, TK_COMMA)) {
        if (px_cur(p)->kind == TK_RPAREN)
            fatal_at(line, "Expected ASC ( ... , ... ) = ...");
        pos = px_expr(p);
    }
    px_expect(p, TK_RPAREN, "')'");
    Token *t = px_cur(p);
    if (t->kind != TK_OP || strcmp(t->text, "="))
        fatal_at(t->line, "Expected =");
    px_advance(p);
    if (px_at_end(p))
        fatal_at(line, "Expected ASC ( ... , ... ) = ...");
    s->value = px_expr(p);
    px_add_arg(s, pos);
    px_expect_end(p);
    return s;
}

static void sema_asc_stmt(Sema *s, Stmt *st) {
    sx_ref(s, st->target, "Expected ASC ( string-variable , ...");
    if (st->target->qt != QT_STRING)
        fatal_at(st->line, "Expected ASC ( string-variable , ...");
    if (st->args[0]) {
        sx_expr(s, st->args[0]);
        sx_need_num(st->args[0], "ASC");
    }
    sx_expr(s, st->value);
    sx_need_num(st->value, "ASC");
}

static void emit_asc_stmt(Emitter *E, Stmt *st) {
    StrBuf b;
    /* a FUNCTION in the position or the code: the target's address is taken after it */
    int late = st->target->kind != EX_VAR && (ex_calls(st->args[0]) || ex_calls(st->value));
    if (late)
        ex_hold(E, (const ExHold[]){{st->target, 1, 1}}, 1, 1);
    sb_init(&b);
    sb_puts(&b, "{ " RT("str") " *qba = ");
    if (late)
        sb_putc(&b, '0');
    else
        ex_string_target(&b, st->target);
    sb_puts(&b, "; int32_t qbp = 1, qbc = 0; if (!" RT("new_error") ") { ");
    if (st->args[0]) {
        sb_puts(&b, "qbp = ");
        ex_as(&b, st->args[0], 'L');
        sb_puts(&b, "; if (!" RT("new_error") ") { ");
    }
    sb_puts(&b, "qbc = ");
    ex_as(&b, st->value, 'L');
    sb_puts(&b, "; if (!" RT("new_error") ") ");
    if (late) {
        sb_puts(&b, "{ qba = ");
        ex_string_target(&b, st->target);
        sb_puts(&b, "; if (!" RT("new_error") ") ");
    }
    sb_puts(&b, RT("asc_set") "(qba, qbp, qbc); }");
    if (late)
        sb_puts(&b, " }");
    if (st->args[0])
        sb_puts(&b, " }");
    sb_puts(&b, " }");
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

const StmtDef str_stmts[] = {
    {"MID$", NULL, NULL, NULL, parse_mid_stmt, sema_mid_stmt, emit_mid_stmt},
    {"ASC", NULL, NULL, NULL, parse_asc_stmt, sema_asc_stmt, emit_asc_stmt},
    {0},
};
