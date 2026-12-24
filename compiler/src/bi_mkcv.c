/* MKI$/MKL$/MKS$/MKD$ and CVI/CVL/CVS/CVD, the Microsoft Binary Format MKSMBF$/MKDMBF$ and
 * CVSMBF/CVDMBF, and the typed _MK$(type, value) and _CV(type, string). Runtime: runtime/core/qbrt_mkcv.c, a port of
 * libqb/src/qbs_mk_cv.cpp. The MK functions convert their argument as an
 * assignment to the named type would (a float to INTEGER or LONG rounds to
 * even); the CV functions raise error 5 on a string shorter than the type.
 * Pinned by conformance/mk_layout.bas, cv_roundtrip.bas, cv_short.bas,
 * mk_typed.bas and cv_typed.bas. In qb64pe the type of _MK$/_CV is a type
 * name (source/utilities/type.bas, type2symbol$), not an expression. */
#include "ext.h"

#include <stdio.h>
#include <string.h>

typedef struct {
    const char *name;  /* as written, upper case */
    QType qt;
    const char *mk;    /* runtime function suffix */
    char kind;         /* parameter kind of the MK function */
} MkType;

static const MkType mk_types[] = {
    {"INTEGER", QT_INTEGER, "i", 'L'},
    {"LONG", QT_LONG, "l", 'L'},
    {"_INTEGER64", QT_INT64, "i64", 'Q'},
    {"SINGLE", QT_SINGLE, "s", 'R'},
    {"DOUBLE", QT_DOUBLE, "d", 'D'},
    {"_FLOAT", QT_FLOAT, "f", 'F'},
    {0},
};

static const MkType *type_arg(Expr *t, const char *fn) {
    if (t && t->kind == EX_VAR && !t->suffix[0])
        for (const MkType *m = mk_types; m->name; m++)
            if (!strcmp(m->name, t->text))
                return m;
    if (t && t->kind == EX_VAR && !strcmp(t->text, "STRING"))
        fatal_at(t->line, "%s %s", fn, !strcmp(fn, "_MK$") ? "only accepts numeric types" : "cannot return STRING type!");
    fatal_at(t ? t->line : 0, "%s: unsupported type", fn);
}

static void type_mk(Sema *s, Expr *e) {
    if (e->nargs != 2 || !e->args[0] || !e->args[1])
        fatal_at(e->line, "_MK$ takes a type and a value");
    const MkType *m = type_arg(e->args[0], "_MK$");
    e->ival = m - mk_types;
    sx_expr(s, e->args[1]);
    sx_need_num(e->args[1], "_MK$");
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

static void emit_mk(StrBuf *b, Expr *e) {
    const MkType *m = &mk_types[e->ival];
    char kinds[2] = {m->kind, 0};
    char fn[8];
    snprintf(fn, sizeof fn, "mk%s", m->mk);
    ex_rt_call(b, fn, e->args + 1, 1, kinds, 0);
}

static void type_cv(Sema *s, Expr *e) {
    if (e->nargs != 2 || !e->args[0] || !e->args[1])
        fatal_at(e->line, "_CV takes a type and a string");
    const MkType *m = type_arg(e->args[0], "_CV");
    e->ival = m - mk_types;
    sx_expr(s, e->args[1]);
    sx_need_str(e->args[1], "_CV");
    e->qt = m->qt;
    e->ct = qt_value_ctype(m->qt);
}

static void emit_cv(StrBuf *b, Expr *e) {
    const MkType *m = &mk_types[e->ival];
    char fn[8];
    snprintf(fn, sizeof fn, "cv%s", m->mk);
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
