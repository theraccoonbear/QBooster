/* MKI$/MKL$/MKS$/MKD$ and CVI/CVL/CVS/CVD, the Microsoft Binary Format MKSMBF$/MKDMBF$ and
 * CVSMBF/CVDMBF, and the typed _MK$(type, value) and _CV(type, string). Runtime: runtime/core/qbrt_mkcv.c, a port of
 * libqb/src/qbs_mk_cv.cpp. The MK functions convert their argument as an
 * assignment to the named type would (a float to INTEGER or LONG rounds to
 * even); the CV functions raise error 5 on a string shorter than the type.
 * Pinned by conformance/mk_layout.bas, cv_roundtrip.bas, cv_short.bas,
 * mk_typed.bas, cv_typed.bas, mk_typed_more.bas, mk_typed_bit.bas, cv_typed_more.bas, cv_typed_bit.bas and
 * cv_typed_more_short.bas. In qb64pe the type of _MK$/_CV is a type
 * name (source/utilities/type.bas, type2symbol$), not an expression. */
#include "ext.h"
#include "names.h"

#include <stdio.h>
#include <string.h>

/* kind is the parameter kind of the MK function of the six types qbooster had first (ex_as: the
 * value is rounded and cast as MKI$, MKL$ ... do); the others take the value converted as an
 * assignment to the type does (qb64pe: qbr_float_to_long up to 16 bits, qbr_double_to_long up
 * to 31, qbr from 32), cast to the type's C type. */
typedef struct {
    QType qt;
    const char *sfx;   /* runtime function suffix */
    char kind;         /* 0: the value goes through ex_conv and a cast to qt's C type */
} MkType;

static const MkType mk_types[] = {
    {QT_INTEGER, "i", 'L'},
    {QT_LONG, "l", 'L'},
    {QT_INT64, "i64", 'Q'},
    {QT_SINGLE, "s", 'R'},
    {QT_DOUBLE, "d", 'D'},
    {QT_FLOAT, "f", 'F'},
    {QT_BYTE, "b", 0},
    {QT_UBYTE, "ub", 0},
    {QT_UINTEGER, "ui", 0},
    {QT_ULONG, "ul", 0},
    {QT_UINT64, "ui64", 0},
    {QT_OFFSET, "o", 0},
    {QT_UOFFSET, "uo", 0},
    {0},
};

/* the type of _MK$ and _CV, named by the parser (mkcv_args) in as_type; -1 for _BIT, 1 bit */
static int type_index(Sema *s, Expr *e, const char *fn) {
    (void)s;
    QType t = e->as_type;
    if (t == QT_STRING)
        fatal_at(e->line, "%s", !strcmp(fn, "_MK") ? "_MK only accepts numeric types" : "_CV cannot return STRING type!");
    if (qt_is_bit(t))
        return -1;
    for (const MkType *m = mk_types; m->sfx; m++)
        if (m->qt == t)
            return (int)(m - mk_types);
    fatal_at(e->line, "internal error: %s of an unknown type", fn);
}

static void type_mk(Sema *s, Expr *e) {
    if (e->nargs != 2 || !e->args[1])
        fatal_at(e->line, "Incorrect number of arguments - Reference: _MK$(numericalType, numericalValue)");
    e->ival = type_index(s, e, "_MK");
    sx_expr(s, e->args[1]);
    sx_need_num(e->args[1], "_MK$");
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

static void emit_mk(StrBuf *b, Expr *e) {
    Expr *v = e->args[1];
    if (e->ival < 0) {
        int uns = qt_is_unsigned(e->as_type);
        sb_printf(b, RT("mk%sbit(%s"), uns ? "u" : "", uns ? "(uint64_t)" : "");
        ex_as(b, v, 'Q');
        sb_putc(b, ')');
        return;
    }
    const MkType *m = &mk_types[e->ival];
    if (m->kind) {
        char kinds[2] = {m->kind, 0};
        char fn[8];
        snprintf(fn, sizeof fn, "mk%s", m->sfx);
        ex_rt_call(b, fn, e->args + 1, 1, kinds, 0);
        return;
    }
    int bits = qt_bits(m->qt);
    Conv cv = CV_NONE;
    if (qt_is_float(v->qt))
        cv = bits <= 16 ? CV_QBR_F2L : bits < 32 ? CV_QBR_D2L : CV_QBR;
    sb_printf(b, RT("mk%s((%s)("), m->sfx, qt_ctype(m->qt));
    ex_conv(b, cv, v);
    sb_puts(b, "))");
}

static void type_cv(Sema *s, Expr *e) {
    if (e->nargs != 2 || !e->args[1])
        fatal_at(e->line, "Incorrect number of arguments - Reference: _CV(numericalType, stringValue)");
    e->ival = type_index(s, e, "_CV");
    sx_expr(s, e->args[1]);
    sx_need_str(e->args[1], "_CV");
    /* a _BIT comes back as a 64-bit integer (qb64pe: INTEGER64TYPE, UINTEGER64TYPE) */
    e->qt = e->ival < 0 ? (qt_is_unsigned(e->as_type) ? QT_UINT64 : QT_INT64) : e->as_type;
    e->ct = qt_value_ctype(e->qt);
}

static void emit_cv(StrBuf *b, Expr *e) {
    if (e->ival < 0) {
        sb_printf(b, RT("cv%sbit("), qt_is_unsigned(e->as_type) ? "u" : "");
        ex_as(b, e->args[1], 'S');
        sb_putc(b, ')');
        return;
    }
    const MkType *m = &mk_types[e->ival];
    char fn[8];
    snprintf(fn, sizeof fn, "cv%s", m->sfx);
    ex_rt_call(b, fn, e->args + 1, 1, "S", 0);
}

const Builtin mkcv_funcs[] = {
    {"MKI$", "mki", "L", QT_STRING, 0, NULL, NULL, 0},
    {"MKL$", "mkl", "L", QT_STRING, 0, NULL, NULL, 0},
    {"MKS$", "mks", "R", QT_STRING, 0, NULL, NULL, 0},
    {"MKD$", "mkd", "D", QT_STRING, 0, NULL, NULL, 0},
    {"CVI", "cvi", "S", QT_INTEGER, 0, NULL, NULL, 0},
    {"CVL", "cvl", "S", QT_LONG, 0, NULL, NULL, 0},
    {"CVS", "cvs", "S", QT_SINGLE, 0, NULL, NULL, 0},
    {"CVD", "cvd", "S", QT_DOUBLE, 0, NULL, NULL, 0},
    {"MKSMBF$", "mksmbf", "R", QT_STRING, 0, NULL, NULL, 0},
    {"MKDMBF$", "mkdmbf", "D", QT_STRING, 0, NULL, NULL, 0},
    {"CVSMBF", "cvsmbf", "S", QT_SINGLE, 0, NULL, NULL, 0},
    {"CVDMBF", "cvdmbf", "S", QT_DOUBLE, 0, NULL, NULL, 0},
    {"_MK$", "mk", "", QT_STRING, 0, type_mk, emit_mk, 0},
    {"_CV", "cv", "", QT_NONE, 0, type_cv, emit_cv, 0},
    {0},
};

const StmtDef mkcv_stmts[] = {
    {0},
};
