/* Semantic pass: symbols, expression types, conversions.
 *
 * The typing rules reproduce the C++ that qb64pe 4.5.0 generates
 * (operatorusage() and the operator loop of evaluate() in
 * source/qb64pe.bas, checked against its output in conformance/):
 *
 *  + - *     no conversion. QB type: the widest float operand, else
 *            _INTEGER64. The arithmetic itself happens in C types
 *            (INTEGER * INTEGER is a C int multiply).
 *  /         if the left operand is an integer and the right is too, the
 *            right is cast to long double. QB type: widest float.
 *  ^         qbrt_pow2(long double, long double). QB type: SINGLE, or
 *            DOUBLE if an operand is DOUBLE or LONG, _FLOAT if _FLOAT or
 *            _INTEGER64.
 *  \ MOD AND OR XOR EQV IMP NOT
 *            float operands rounded with qbr(); QB type _INTEGER64.
 *  = <> < > <= >=
 *            when both sides are floats, both are cast to the narrower
 *            of SINGLE/DOUBLE; result -1/0 as LONG.
 *  unary -   type of the operand.
 */
#include "sema.h"
#include "names.h"
#include "util.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct AsDecl {
    char *name;
    QType type;
    struct AsDecl *next;
} AsDecl;

typedef struct {
    Program *prog;
    Var *vars, *vars_tail;
    AsDecl *as_decls;
} Sema;

static QType as_type_of(Sema *s, const char *name) {
    for (AsDecl *a = s->as_decls; a; a = a->next)
        if (!strcmp(a->name, name))
            return a->type;
    return QT_NONE;
}

static Var *find_var(Sema *s, const char *name, QType t) {
    for (Var *v = s->vars; v; v = v->next)
        if (v->type == t && !strcmp(v->name, name))
            return v;
    return NULL;
}

static Var *add_var(Sema *s, const char *name, QType t) {
    Var *v = xcalloc(1, sizeof *v);
    v->name = xstrdup(name);
    v->type = t;
    StrBuf b;
    sb_init(&b);
    sb_printf(&b, "V_%s_%c", name, qt_code(t));
    v->cname = sb_take(&b);
    if (s->vars_tail)
        s->vars_tail->next = v;
    else
        s->vars = v;
    s->vars_tail = v;
    return v;
}

static void declare(Sema *s, DimDecl *d) {
    if (d->as_type != QT_NONE) {
        if (as_type_of(s, d->name) != QT_NONE || find_var(s, d->name, d->as_type))
            fatal_at(d->line, "name '%s' is already defined", d->name);
        AsDecl *a = xcalloc(1, sizeof *a);
        a->name = d->name;
        a->type = d->as_type;
        a->next = s->as_decls;
        s->as_decls = a;
        add_var(s, d->name, d->as_type);
        return;
    }
    QType t = d->suffix[0] ? qt_from_suffix(d->suffix) : QT_SINGLE;
    if (find_var(s, d->name, t))
        fatal_at(d->line, "name '%s%s' is already defined", d->name, d->suffix);
    add_var(s, d->name, t);
}

static Var *resolve_var(Sema *s, Expr *e) {
    QType t;
    QType as = as_type_of(s, e->text);
    if (e->suffix[0]) {
        t = qt_from_suffix(e->suffix);
        if (as != QT_NONE && as != t)
            fatal_at(e->line, "'%s' was declared AS %s; '%s%s' has a different type",
                     e->text, qt_name(as), e->text, e->suffix);
    } else {
        t = as != QT_NONE ? as : QT_SINGLE;
    }
    Var *v = find_var(s, e->text, t);
    if (!v) {
        if (s->prog->option_explicit)
            fatal_at(e->line, "variable '%s%s' is not declared (OPTION _EXPLICIT)", e->text, e->suffix);
        v = add_var(s, e->text, t);
    }
    return v;
}

static CType ct_max(CType a, CType b) {
    return a > b ? a : b;
}

static QType float_of_bits(int bits) {
    return bits >= 256 ? QT_FLOAT : bits >= 64 ? QT_DOUBLE : QT_SINGLE;
}

/* widest float among the operands */
static QType widest_float(QType a, QType b) {
    int bits = 0;
    if (qt_is_float(a)) bits = qt_bits(a);
    if (qt_is_float(b) && qt_bits(b) > bits) bits = qt_bits(b);
    return float_of_bits(bits);
}

static void type_expr(Sema *s, Expr *e);

static void need_numeric(Expr *e, const char *what) {
    if (e->qt == QT_STRING)
        fatal_at(e->line, "type mismatch: %s needs a number, got a string", what);
}

/* round a float operand to an integer with qbr() */
static Conv to_int(Expr *x) {
    return qt_is_float(x->qt) ? CV_QBR : CV_NONE;
}

static CType conv_ct(Conv c, CType ct) {
    switch (c) {
    case CV_QBR: return CT_LLONG;
    case CV_LDOUBLE: return CT_LDOUBLE;
    case CV_FLOAT: return CT_FLOAT;
    case CV_DOUBLE: return CT_DOUBLE;
    default: return ct;
    }
}

static const char *op_name(Op op) {
    switch (op) {
    case OP_ADD: return "+"; case OP_SUB: return "-"; case OP_MUL: return "*";
    case OP_DIV: return "/"; case OP_IDIV: return "\\"; case OP_MOD: return "MOD";
    case OP_POW: return "^"; case OP_EQ: return "="; case OP_NE: return "<>";
    case OP_LT: return "<"; case OP_GT: return ">"; case OP_LE: return "<=";
    case OP_GE: return ">="; case OP_AND: return "AND"; case OP_OR: return "OR";
    case OP_XOR: return "XOR"; case OP_EQV: return "EQV"; case OP_IMP: return "IMP";
    case OP_NOT: return "NOT"; case OP_NEG: return "-"; default: return "?";
    }
}

static int pow_bits(QType t) {
    if (qt_is_float(t))
        return qt_bits(t);
    int b = qt_bits(t);
    if (b > 32) return 256;
    if (b > 16) return 64;
    return 32;
}

static void type_binary(Sema *s, Expr *e) {
    type_expr(s, e->a);
    type_expr(s, e->b);
    Expr *a = e->a, *b = e->b;
    int is_rel = e->op >= OP_EQ && e->op <= OP_GE;
    if (a->qt == QT_STRING || b->qt == QT_STRING) {
        if (a->qt != QT_STRING || b->qt != QT_STRING)
            fatal_at(e->line, "type mismatch: '%s' between a string and a number", op_name(e->op));
        if (e->op == OP_ADD) {
            e->qt = QT_STRING;
            e->ct = CT_STR;
            return;
        }
        if (is_rel) {
            e->qt = QT_LONG;
            e->ct = CT_INT;
            return;
        }
        fatal_at(e->line, "type mismatch: '%s' is not defined for strings", op_name(e->op));
    }
    switch (e->op) {
    case OP_ADD:
    case OP_SUB:
    case OP_MUL:
        e->qt = (qt_is_float(a->qt) || qt_is_float(b->qt)) ? widest_float(a->qt, b->qt) : QT_INT64;
        e->ct = ct_max(a->ct, b->ct);
        return;
    case OP_DIV: {
        QType bq = b->qt;
        if (!qt_is_float(a->qt) && !qt_is_float(b->qt)) {
            e->conv_b = CV_LDOUBLE;
            bq = QT_FLOAT;
        }
        e->qt = widest_float(a->qt, bq);
        e->ct = ct_max(a->ct, conv_ct(e->conv_b, b->ct));
        return;
    }
    case OP_POW: {
        int bits = pow_bits(a->qt);
        if (pow_bits(b->qt) > bits)
            bits = pow_bits(b->qt);
        e->qt = float_of_bits(bits);
        e->ct = CT_LDOUBLE;
        return;
    }
    case OP_IDIV:
    case OP_MOD:
    case OP_AND:
    case OP_OR:
    case OP_XOR:
    case OP_EQV:
    case OP_IMP:
        e->conv_a = to_int(a);
        e->conv_b = to_int(b);
        e->qt = QT_INT64;
        e->ct = ct_max(conv_ct(e->conv_a, a->ct), conv_ct(e->conv_b, b->ct));
        return;
    case OP_EQ:
    case OP_NE:
    case OP_LT:
    case OP_GT:
    case OP_LE:
    case OP_GE:
        if (qt_is_float(a->qt) && qt_is_float(b->qt)) {
            int bits = qt_bits(a->qt) < qt_bits(b->qt) ? qt_bits(a->qt) : qt_bits(b->qt);
            if (bits == 32)
                e->conv_a = e->conv_b = CV_FLOAT;
            else if (bits == 64)
                e->conv_a = e->conv_b = CV_DOUBLE;
        }
        e->qt = QT_LONG;
        e->ct = CT_INT;
        return;
    default:
        fatal_at(e->line, "internal error: bad binary operator");
    }
}

static void type_call(Sema *s, Expr *e) {
    for (int i = 0; i < e->nargs; i++)
        type_expr(s, e->args[i]);
    if (e->nargs != 1)
        fatal_at(e->line, "%s takes one argument, got %d", e->text, e->nargs);
    Expr *x = e->args[0];
    const char *f = e->text;
    if (!strcmp(f, "STR$")) {
        need_numeric(x, "STR$");
        e->qt = QT_STRING;
        e->ct = CT_STR;
    } else if (!strcmp(f, "LEN")) {
        if (x->qt != QT_STRING && x->kind != EX_VAR)
            fatal_at(e->line, "LEN of a numeric expression: use a string or a variable");
        e->qt = QT_LONG;
        e->ct = CT_INT;
    } else if (!strcmp(f, "CINT")) {
        need_numeric(x, "CINT");
        e->qt = QT_INTEGER;
        e->ct = CT_INT;
    } else if (!strcmp(f, "CLNG")) {
        need_numeric(x, "CLNG");
        e->qt = QT_LONG;
        e->ct = CT_INT;
    } else if (!strcmp(f, "INT") || !strcmp(f, "FIX")) {
        need_numeric(x, f);
        e->qt = x->qt;
        e->ct = x->ct;
    } else {
        fatal_at(e->line, "unsupported function '%s'", f);
    }
}

static void type_expr(Sema *s, Expr *e) {
    switch (e->kind) {
    case EX_NUM:
        e->qt = e->lit_type;
        if (e->is_int)
            e->ct = e->lit_type == QT_INT64 ? CT_LLONG : CT_INT;
        else
            e->ct = e->lit_type == QT_FLOAT ? CT_LDOUBLE : CT_DOUBLE;
        return;
    case EX_STR:
        e->qt = QT_STRING;
        e->ct = CT_STR;
        return;
    case EX_VAR:
        e->var = resolve_var(s, e);
        e->qt = e->var->type;
        e->ct = qt_value_ctype(e->qt);
        return;
    case EX_UNARY:
        type_expr(s, e->a);
        need_numeric(e->a, op_name(e->op));
        if (e->op == OP_NEG) {
            e->qt = e->a->qt;
            e->ct = e->a->ct;
        } else {
            e->conv_a = to_int(e->a);
            e->qt = QT_INT64;
            e->ct = conv_ct(e->conv_a, e->a->ct);
        }
        return;
    case EX_BINARY:
        type_binary(s, e);
        return;
    case EX_CALL:
        type_call(s, e);
        return;
    }
}

/* Conversion when storing a value into a variable of type t (qb64pe:
 * qbr_float_to_long for targets up to 16 bits, qbr_double_to_long up to
 * 31, qbr from 32 bits up). */
static Conv store_conv(QType t, Expr *v, int line) {
    if (t == QT_STRING) {
        if (v->qt != QT_STRING)
            fatal_at(line, "type mismatch: assigning a number to a string");
        return CV_NONE;
    }
    if (v->qt == QT_STRING)
        fatal_at(line, "type mismatch: assigning a string to a number");
    if (qt_is_int(t) && qt_is_float(v->qt)) {
        int bits = qt_bits(t);
        if (bits <= 16) return CV_QBR_F2L;
        if (bits < 32) return CV_QBR_D2L;
        return CV_QBR;
    }
    return CV_NONE;
}

static void sema_block(Sema *s, Block *b);

static void sema_stmt(Sema *s, Stmt *st) {
    switch (st->kind) {
    case ST_DIM:
        for (int i = 0; i < st->ndecls; i++)
            declare(s, &st->decls[i]);
        return;
    case ST_PRINT:
        for (int i = 0; i < st->nitems; i++)
            if (st->items[i].e)
                type_expr(s, st->items[i].e);
        return;
    case ST_ASSIGN:
        type_expr(s, st->target);
        type_expr(s, st->value);
        st->conv_value = store_conv(st->target->qt, st->value, st->line);
        return;
    case ST_IF:
        for (int i = 0; i < st->nconds; i++) {
            type_expr(s, st->conds[i]);
            need_numeric(st->conds[i], "IF");
            sema_block(s, &st->blocks[i]);
        }
        if (st->else_block)
            sema_block(s, st->else_block);
        return;
    case ST_FOR:
        type_expr(s, st->var);
        if (st->var->qt == QT_STRING)
            fatal_at(st->line, "FOR needs a numeric variable");
        type_expr(s, st->start);
        type_expr(s, st->limit);
        need_numeric(st->start, "FOR");
        need_numeric(st->limit, "FOR");
        if (st->step) {
            type_expr(s, st->step);
            need_numeric(st->step, "STEP");
        }
        sema_block(s, st->body);
        return;
    case ST_END:
    case ST_SYSTEM:
        return;
    }
}

static void sema_block(Sema *s, Block *b) {
    for (int i = 0; i < b->n; i++)
        sema_stmt(s, b->v[i]);
}

SemaResult sema_program(Program *prog) {
    Sema s;
    memset(&s, 0, sizeof s);
    s.prog = prog;
    if (!prog->console_only)
        fatal_at(1, "only $CONSOLE:ONLY programs are supported yet (add $CONSOLE:ONLY)");
    sema_block(&s, &prog->main);
    SemaResult r;
    r.vars = s.vars;
    return r;
}
