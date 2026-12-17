/* Numeric builtins. Result types follow qb64pe 4.5.0 (source/qb64pe.bas,
 * evaluatefunc and its "QB-like conversion of math functions"; the
 * function table in source/subs_functions/subs_functions.bas), pinned by
 * conformance/math_funcs.bas, rounding.bas and rnd.bas:
 *
 *  SIN COS TAN ATN SQR LOG  a float argument keeps its type; an integer one
 *        gives SINGLE up to 16 bits, DOUBLE up to 32, _FLOAT above. The C
 *        call is std::sin & co. on the argument as it is, so an integer
 *        argument is computed in double (Y# = SIN(1) has double precision)
 *        and a SINGLE one in float. SQR and LOG are func_sqr / func_log(double). EXP: see type_exp.
 *  ABS SGN INT FIX  the argument is first cast to its own QB type
 *        (ABS(-32768) is -32768); ABS, INT and FIX return that type, SGN LONG.
 *  _ATAN2 _ASIN  std::atan2/std::asin on the arguments as they are; QB
 *        type _FLOAT.
 *  _PI   func_pi(double), DOUBLE. RND SINGLE (float). TIMER SINGLE, but its
 *        C value is a double.
 *  ABS SGN CINT CLNG on unsigned values: libqb's unsigned overloads (ABS
 *        returns the value, CINT/CLNG of _UNSIGNED _INTEGER64 check the
 *        upper bound only; conformance/int_funcs.bas).
 *  CSNG CDBL _SHL _SHR  see type_cfloat() and type_shift(). */
#include "ext.h"
#include "names.h"

#include <stdlib.h>
#include <string.h>

static void one_num(Sema *s, Expr *e) {
    if (e->nargs != 1 || !e->args[0])
        fatal_at(e->line, "%s takes one argument", e->bi->name);
    sx_expr(s, e->args[0]);
    sx_need_num(e->args[0], e->bi->name);
}

static CType float_ct(CType ct) {
    return ct_is_int(ct) ? CT_DOUBLE : ct;
}

static const char *libm(const char *base, CType ct) {
    static char buf[16];
    strcpy(buf, base);
    if (ct == CT_FLOAT)
        strcat(buf, "f");
    else if (ct == CT_LDOUBLE)
        strcat(buf, "l");
    return buf;
}

/* SQR and LOG are func_sqr(double) / func_log(double): computed in double */
static int is_dbl_fn(const Expr *e) {
    return !strcmp(e->bi->name, "SQR") || !strcmp(e->bi->name, "LOG");
}

static void type_trig(Sema *s, Expr *e) {
    one_num(s, e);
    Expr *x = e->args[0];
    if (qt_is_float(x->qt)) {
        e->qt = x->qt;
    } else {
        int b = qt_bits(x->qt);
        e->qt = b <= 16 ? QT_SINGLE : b <= 32 ? QT_DOUBLE : QT_FLOAT;
    }
    e->ct = is_dbl_fn(e) ? CT_DOUBLE : float_ct(x->ct);
}

static void emit_trig(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    if (is_dbl_fn(e)) {
        sb_printf(b, QBOOSTER_RT_PREFIX "%s((double)(", e->bi->rt);
        ex_expr(b, x);
        sb_puts(b, "))");
        return;
    }
    sb_printf(b, "%s(", libm(e->bi->rt, e->ct));
    if (ct_is_int(x->ct)) {
        sb_puts(b, "(double)(");
        ex_expr(b, x);
        sb_putc(b, ')');
    } else {
        ex_expr(b, x);
    }
    sb_putc(b, ')');
}

/* EXP (qb64pe evaluatefunc "special case"): SINGLE for a SINGLE or an
 * integer argument up to 16 bits (func_exp_single(double), a C double);
 * _FLOAT for a DOUBLE, _FLOAT, 32- and 64-bit integer or _OFFSET argument
 * (func_exp_float(long double)). */
static void type_exp(Sema *s, Expr *e) {
    one_num(s, e);
    Expr *x = e->args[0];
    int single = qt_is_float(x->qt) ? x->qt == QT_SINGLE : qt_bits(x->qt) <= 16;
    e->qt = single ? QT_SINGLE : QT_FLOAT;
    e->ct = single ? CT_DOUBLE : CT_LDOUBLE;
}

static void emit_exp(StrBuf *b, Expr *e) {
    sb_printf(b, QBOOSTER_RT_PREFIX "%s%s(", e->bi->rt, e->qt == QT_SINGLE ? "_single" : "_float");
    ex_expr(b, e->args[0]);
    sb_putc(b, ')');
}

/* the argument cast to its QB type, as qb64pe's explicitreference does */
static void cast_to_qt(StrBuf *b, Expr *x) {
    sb_printf(b, "(%s)(", qt_is_bit(x->qt) ? "int64_t" : qt_ctype(x->qt));
    ex_expr(b, x);
    sb_putc(b, ')');
}

static void type_same(Sema *s, Expr *e) {
    one_num(s, e);
    e->qt = e->args[0]->qt;
    e->ct = qt_value_ctype(e->qt);
}

static void emit_abs(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    if (qt_is_unsigned(x->qt)) {
        cast_to_qt(b, x);
        return;
    }
    switch (x->qt) {
    case QT_BYTE: sb_puts(b, RT("abs_i8") "("); break;
    case QT_INTEGER: sb_puts(b, RT("abs_i16") "("); break;
    case QT_LONG: sb_puts(b, RT("abs_i32") "("); break;
    case QT_INT64:
    case QT_OFFSET: sb_puts(b, RT("abs_i64") "("); break;
    case QT_SINGLE: sb_puts(b, "fabsf("); break;
    case QT_DOUBLE: sb_puts(b, "fabs("); break;
    /* func_abs((int64)(x)) for a _BIT value (conformance/bit_type_funcs) */
    default: sb_puts(b, qt_is_bit(x->qt) ? RT("abs_i64") "(" : "fabsl("); break;
    }
    cast_to_qt(b, x);
    sb_putc(b, ')');
}

static void type_sgn(Sema *s, Expr *e) {
    one_num(s, e);
    e->qt = QT_LONG;
    e->ct = CT_INT;
}

static void emit_sgn(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    switch (x->qt) {
    case QT_SINGLE: sb_puts(b, RT("sgn_f") "("); break;
    case QT_DOUBLE: sb_puts(b, RT("sgn_d") "("); break;
    case QT_FLOAT: sb_puts(b, RT("sgn_ld") "("); break;
    case QT_UINT64:
    case QT_UOFFSET: sb_puts(b, RT("sgn_u64") "("); break;
    default: sb_puts(b, RT("sgn_i64") "("); break;
    }
    cast_to_qt(b, x);
    sb_putc(b, ')');
}

static void emit_int_fix(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    if (!qt_is_float(x->qt)) {
        cast_to_qt(b, x);
        return;
    }
    int is_int = !strcmp(e->bi->name, "INT");
    const char *fn;
    if (x->qt == QT_SINGLE)
        fn = is_int ? "floorf" : RT("fixf");
    else if (x->qt == QT_FLOAT)
        fn = is_int ? "floorl" : RT("fixl");
    else
        fn = is_int ? "floor" : RT("fix");
    sb_printf(b, "%s(", fn);
    cast_to_qt(b, x);
    sb_putc(b, ')');
}

static void type_cint(Sema *s, Expr *e) {
    one_num(s, e);
    int is_cint = !strcmp(e->bi->name, "CINT");
    e->qt = is_cint ? QT_INTEGER : QT_LONG;
    e->ct = CT_INT;
}

static void emit_cint(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    int is_cint = !strcmp(e->bi->name, "CINT");
    if (qt_is_float(x->qt))
        sb_puts(b, is_cint ? RT("cint_double") "(" : RT("clng_double") "(");
    else if (qt_is_unsigned(x->qt) && qt_bits(x->qt) == 64)
        sb_puts(b, is_cint ? RT("cint_u64") "(" : RT("clng_u64") "(");
    else
        sb_puts(b, is_cint ? RT("cint_i64") "(" : RT("clng_i64") "(");
    ex_expr(b, x);
    sb_putc(b, ')');
}

static void type_atan2(Sema *s, Expr *e) {
    int two = !strcmp(e->bi->name, "_ATAN2");
    if (e->nargs != (two ? 2 : 1) || !e->args[0] || (two && !e->args[1]))
        fatal_at(e->line, "%s takes %s", e->bi->name, two ? "two arguments" : "one argument");
    CType ct = 0;
    for (int i = 0; i < e->nargs; i++) {
        sx_expr(s, e->args[i]);
        sx_need_num(e->args[i], e->bi->name);
        CType a = float_ct(e->args[i]->ct);
        if (a > ct)
            ct = a;
    }
    e->qt = QT_FLOAT;
    e->ct = ct;
}

static void emit_atan2(StrBuf *b, Expr *e) {
    sb_printf(b, "%s(", libm(e->bi->rt, e->ct));
    for (int i = 0; i < e->nargs; i++) {
        if (i)
            sb_puts(b, ", ");
        Expr *x = e->args[i];
        if (ct_is_int(x->ct)) {
            sb_puts(b, "(double)(");
            ex_expr(b, x);
            sb_putc(b, ')');
        } else {
            ex_expr(b, x);
        }
    }
    sb_putc(b, ')');
}

/* _SHL/_SHR(value, count): func__shl(uint64_t, int) in libqb bitops.h, so
 * the value is widened to 64 bits (a negative one sign-extended) and the
 * result is _UNSIGNED _INTEGER64. Float arguments are rounded with qbr(). */
static void type_shift(Sema *s, Expr *e) {
    if (e->nargs != 2 || !e->args[0] || !e->args[1])
        fatal_at(e->line, "%s takes two arguments", e->bi->name);
    for (int i = 0; i < 2; i++) {
        sx_expr(s, e->args[i]);
        sx_need_num(e->args[i], e->bi->name);
    }
    e->qt = QT_UINT64;
    e->ct = CT_ULLONG;
}

static void emit_shift(StrBuf *b, Expr *e) {
    sb_printf(b, QBOOSTER_RT_PREFIX "%s((uint64_t)(", e->bi->rt);
    ex_as(b, e->args[0], qt_is_float(e->args[0]->qt) ? 'Q' : 'N');
    sb_puts(b, "), ");
    ex_as(b, e->args[1], 'L');
    sb_putc(b, ')');
}

/* CSNG/CDBL (qb64pe evaluatefunc): an integer argument becomes
 * (double)(x); CSNG of a DOUBLE and CSNG/CDBL of a _FLOAT check the range
 * (error 6) and return a C double; otherwise the argument is unchanged. */
static void type_cfloat(Sema *s, Expr *e) {
    one_num(s, e);
    Expr *x = e->args[0];
    int sng = !strcmp(e->bi->name, "CSNG");
    e->qt = sng ? QT_SINGLE : QT_DOUBLE;
    if (!qt_is_float(x->qt) || x->qt == QT_FLOAT || (sng && x->qt == QT_DOUBLE))
        e->ct = CT_DOUBLE;
    else
        e->ct = x->ct;
}

static void emit_cfloat(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    int sng = !strcmp(e->bi->name, "CSNG");
    if (!qt_is_float(x->qt)) {
        sb_puts(b, "((double)(");
        ex_expr(b, x);
        sb_puts(b, "))");
        return;
    }
    if (x->qt == QT_FLOAT)
        sb_puts(b, sng ? RT("csng_float") "(" : RT("cdbl_float") "(");
    else if (sng && x->qt == QT_DOUBLE)
        sb_puts(b, RT("csng_double") "(");
    else
        sb_putc(b, '(');
    ex_expr(b, x);
    sb_putc(b, ')');
}

const Builtin math_funcs[] = {
    {"SIN", "sin", "N", QT_SINGLE, 0, type_trig, emit_trig, 0},
    {"COS", "cos", "N", QT_SINGLE, 0, type_trig, emit_trig, 0},
    {"TAN", "tan", "N", QT_SINGLE, 0, type_trig, emit_trig, 0},
    {"ATN", "atan", "N", QT_SINGLE, 0, type_trig, emit_trig, 0},
    {"SQR", "sqr", "N", QT_SINGLE, 0, type_trig, emit_trig, 0},
    {"LOG", "log", "N", QT_SINGLE, 0, type_trig, emit_trig, 0},
    {"EXP", "exp", "N", QT_SINGLE, 0, type_exp, emit_exp, 0},
    {"ABS", "abs", "N", QT_SINGLE, 0, type_same, emit_abs, 0},
    {"SGN", "sgn", "N", QT_LONG, 0, type_sgn, emit_sgn, 0},
    {"INT", "int", "N", QT_SINGLE, 0, type_same, emit_int_fix, 0},
    {"FIX", "fix", "N", QT_SINGLE, 0, type_same, emit_int_fix, 0},
    {"CINT", "cint", "N", QT_INTEGER, 0, type_cint, emit_cint, 0},
    {"CLNG", "clng", "N", QT_LONG, 0, type_cint, emit_cint, 0},
    {"CSNG", "csng", "N", QT_SINGLE, 0, type_cfloat, emit_cfloat, 0},
    {"CDBL", "cdbl", "N", QT_DOUBLE, 0, type_cfloat, emit_cfloat, 0},
    {"_SHL", "shl", "NN", QT_UINT64, 0, type_shift, emit_shift, 0},
    {"_SHR", "shr", "NN", QT_UINT64, 0, type_shift, emit_shift, 0},
    {"_ATAN2", "atan2", "NN", QT_FLOAT, 0, type_atan2, emit_atan2, 0},
    {"_ASIN", "asin", "N", QT_FLOAT, 0, type_atan2, emit_atan2, 0},
    {"_PI", "pi", "d", QT_DOUBLE, 1, NULL, NULL, 0},
    {"RND", "rnd", "r", QT_SINGLE, 1, NULL, NULL, 0},
    {"TIMER", "timer", "d", QT_SINGLE, 1, NULL, NULL, CT_DOUBLE},
    {"DATE$", "date", "", QT_STRING, 1, NULL, NULL, 0},
    {"TIME$", "time", "", QT_STRING, 1, NULL, NULL, 0},
    {0},
};

/* RANDOMIZE seed | RANDOMIZE USING seed (sub_randomize's passed: 1, 3) */
static Stmt *parse_randomize(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    s->mode = px_accept_kw(p, "USING") ? 3 : 1;
    if (px_at_end(p))
        fatal_at(line, "RANDOMIZE without a seed is not supported (it prompts for one)");
    s->a = px_expr(p);
    px_expect_end(p);
    return s;
}

static void sema_randomize(Sema *s, Stmt *st) {
    sx_expr(s, st->a);
    sx_need_num(st->a, "RANDOMIZE");
}

static void emit_randomize(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("randomize") "(");
    ex_as(&b, st->a, 'D');
    sb_printf(&b, ", %d);", st->mode);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
}

/* DATE$ = text$ and TIME$ = text$ (sub_date, sub_time; the entry without kw2 is the
 * keyword with no =): qb64pe's syntax error carries the reference
 * (conformance/errors/date_set_*, time_set_*) */
static Stmt *parse_clock_set(Parser *p, const StmtDef *d, int line) {
    const char *ref = d->kw[0] == 'D' ? "DATE$ = dateToSet$" : "TIME$ = timeToSet$";
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    if (!d->kw2 || px_at_end(p))
        fatal_at(line, "Syntax error - Reference: %s", ref);
    px_add_arg(s, px_expr(p));
    if (!px_at_end(p))
        fatal_at(line, "Syntax error - Reference: %s", ref);
    return s;
}

static void sema_clock_set(Sema *s, Stmt *st) {
    sx_expr(s, st->args[0]);
    if (st->args[0]->qt != QT_STRING)
        fatal_at(st->line, "String required for sub");
}

const StmtDef math_stmts[] = {
    {"DATE$", "=", "date_set", "S", parse_clock_set, sema_clock_set, NULL},
    {"DATE$", NULL, NULL, NULL, parse_clock_set, NULL, NULL},
    {"TIME$", "=", "time_set", "S", parse_clock_set, sema_clock_set, NULL},
    {"TIME$", NULL, NULL, NULL, parse_clock_set, NULL, NULL},
    {"RANDOMIZE", NULL, NULL, NULL, parse_randomize, sema_randomize, emit_randomize},
    {"_DELAY", NULL, "delay", "D", NULL, NULL, NULL},
    {"_LIMIT", NULL, "limit", "D", NULL, NULL, NULL},
    {"SLEEP", NULL, "sleep", "l", NULL, NULL, NULL},
    {0},
};
