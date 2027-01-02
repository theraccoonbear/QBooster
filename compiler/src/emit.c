/* C99 emitter. Expressions keep the structure (and so the C arithmetic
 * types) of the C++ that qb64pe generates; see sema.c for the rules.
 *
 * Layout of the generated file: module variables and CONSTs at file scope;
 * one C function per SUB (S_NAME) and FUNCTION (F_NAME), parameters as
 * pointers; the module-level code in qb_main(), which the runtime re-enters
 * to run an ON ERROR handler (runtime/core/qbrt_error.c); qbrt_program()
 * sets up strings and CONSTs and calls qb_main(). Every function takes a
 * temporary-string mark (qbm) on entry. After each statement the emitter
 * frees the statement's temporaries and checks for a pending runtime error
 * with the statement's location. A large program is split into several
 * files that compile separately (emit_program). */
#include "emit.h"
#include "embed.h"
#include "ext.h"
#include "names.h"
#include "util.h"

#include <ctype.h>
#include <inttypes.h>
#include <math.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct KeptElem KeptElem;

struct Emitter {
    StrBuf *body;   /* the current function's statements */
    StrBuf *decls;  /* its local declarations (module level: file-scope statics) */
    int indent;
    Proc *proc;     /* NULL for the module-level code */
    Program *prog;
    int has_return; /* the function has a RETURN: GOSUB return points are labels */
    int full_checks; /* an error can be pending when a statement starts: every statement checks */
    /* array elements whose address a SUB or FUNCTION keeps (docs/adr/1220-kept-element-addresses.md) */
    KeptElem *kept;
    int nkept;
    int kept_on;        /* writing a statement that reads kept addresses */
    uint64_t kept_used; /* the kept elements it reads */
    /* RESUME (retry): an error check jumps back to label retryN of the statement it ends */
    int retry;      /* the program has a RESUME (retry) */
    int retry_id;   /* the current statement's label number, 0 at a label (no retry there) */
    int retry_used; /* a jump to it was written */
    int nretry;     /* retry, if_end and sel_end labels numbered so far */
};

static void ind(Emitter *E) {
    for (int i = 0; i < E->indent; i++)
        sb_puts(E->body, "    ");
}

void ex_line(Emitter *E, const char *fmt, ...) {
    va_list ap, ap2;
    va_start(ap, fmt);
    va_copy(ap2, ap);
    int n = vsnprintf(NULL, 0, fmt, ap);
    va_end(ap);
    char *buf = xmalloc((size_t)n + 1);
    vsnprintf(buf, (size_t)n + 1, fmt, ap2);
    va_end(ap2);
    ind(E);
    sb_puts(E->body, buf);
    sb_putc(E->body, '\n');
    free(buf);
}

/* "line, incl_line, file" of a source location for the runtime */
static char *loc_args(int loc) {
    StrBuf b;
    sb_init(&b);
    int f = LOC_FILE(loc);
    if (f == 0) {
        sb_printf(&b, "%d, 0, 0", LOC_LINE(loc));
    } else {
        const SrcFile *sf = src_get(f);
        sb_printf(&b, "%d, %d, \"", sf->main_line, LOC_LINE(loc));
        for (const char *c = sf->name; *c; c++) {
            if (*c == '"' || *c == '\\')
                sb_putc(&b, '\\');
            sb_putc(&b, *c);
        }
        sb_putc(&b, '"');
    }
    return sb_take(&b);
}

/* ---- expressions ------------------------------------------------------------ */

static void emit_expr(StrBuf *b, Expr *e);

void ex_expr(StrBuf *b, Expr *e) {
    emit_expr(b, e);
}

static void emit_conv(StrBuf *b, Conv c, Expr *x) {
    switch (c) {
    case CV_NONE: emit_expr(b, x); return;
    case CV_QBR: sb_puts(b, RT("qbr") "("); break;
    case CV_QBR_F2L: sb_puts(b, RT("qbr_float_to_long") "("); break;
    case CV_QBR_D2L: sb_puts(b, RT("qbr_double_to_long") "("); break;
    case CV_LDOUBLE: sb_puts(b, "((long double)("); break;
    case CV_FLOAT: sb_puts(b, "((float)("); break;
    case CV_DOUBLE: sb_puts(b, "((double)("); break;
    }
    emit_expr(b, x);
    sb_puts(b, (c == CV_QBR || c == CV_QBR_F2L || c == CV_QBR_D2L) ? ")" : "))");
}

static void emit_string_literal(StrBuf *b, const char *s, size_t n) {
    sb_puts(b, RT("str_lit") "(\"");
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)s[i];
        if (c == '"' || c == '\\')
            sb_printf(b, "\\%c", c);
        else if (c < 32 || c >= 127 || c == '?')
            sb_printf(b, "\\%03o", c);
        else
            sb_putc(b, (char)c);
    }
    sb_printf(b, "\", %zu)", n);
}

/* STR$ of a numeric expression: the formatter is chosen by QB type */
void ex_str_of(StrBuf *b, Expr *x) {
    switch (x->qt) {
    case QT_SINGLE: sb_puts(b, RT("str_single") "((float)("); break;
    case QT_DOUBLE: sb_puts(b, RT("str_double") "((double)("); break;
    case QT_FLOAT: sb_puts(b, RT("str_float") "((long double)("); break;
    case QT_UINT64:
    case QT_UOFFSET: sb_puts(b, RT("str_u64") "((uint64_t)("); break;
    default:
        if (qt_is_bit(x->qt)) {
            /* qbs_str((int64)(x)) whatever the width: -ub is 4294967295 for a 1-bit
             * _UNSIGNED variable, a uint32 (conformance/bit_arith) */
            sb_puts(b, RT("str_i64") "((int64_t)(");
            emit_expr(b, x);
            sb_puts(b, "))");
            return;
        }
        /* qb64pe casts to the QB type first: qbs_str((uint32)(x)) */
        sb_printf(b, RT("str_i64") "((int64_t)(%s)(", qt_ctype(x->qt));
        emit_expr(b, x);
        sb_puts(b, "))");
        return;
    }
    emit_expr(b, x);
    sb_puts(b, "))");
}

static const char *c_binop(Op op) {
    switch (op) {
    case OP_ADD: return "+"; case OP_SUB: return "-"; case OP_MUL: return "*";
    case OP_DIV: return "/"; case OP_IDIV: return "/"; case OP_MOD: return "%";
    case OP_EQ: return "=="; case OP_NE: return "!="; case OP_LT: return "<";
    case OP_GT: return ">"; case OP_LE: return "<="; case OP_GE: return ">=";
    case OP_AND: return "&"; case OP_OR: return "|"; case OP_XOR: return "^";
    case OP_EQV: return "^"; case OP_IMP: return "|";
    default: return "?";
    }
}

static const char *str_cmp_fn(Op op) {
    switch (op) {
    case OP_EQ: return RT("str_eq"); case OP_NE: return RT("str_ne");
    case OP_LT: return RT("str_lt"); case OP_GT: return RT("str_gt");
    case OP_LE: return RT("str_le"); default: return RT("str_ge");
    }
}

static void var_ref(StrBuf *b, Var *v) {
    if (v->fixlen)
        sb_printf(b, RT("fixstr_get") "(%s, %d)", v->cname, v->fixlen);
    else if (v->kind == VK_PARAM && v->type != QT_STRING)
        sb_printf(b, "(*%s)", v->cname);
    else
        sb_puts(b, v->cname);
}

static const char *c_type(QType t) {
    return t == QT_STRING ? RT("str") " *" : qt_ctype(t);
}

/* C type of a value of a variable, array element or TYPE element */
static const char *ctype_of(QType t, Udt *u) {
    return t == QT_UDT ? u->cname : c_type(t);
}

/* ---- TYPEs (docs/adr/0017-types-and-static.md) --------------------------------- */

static void emit_lvalue(StrBuf *b, Expr *e);
static int hold_open(StrBuf *b, Expr *e, const char *before);
static void hold_close(int mark);
static int pin_strs; /* the statement being written calls a FUNCTION: see stmt_calls */
static int pin_open(StrBuf *b, Expr *e, int by_ref);
static void emit_fixed_arg(StrBuf *b, Expr *a);
static int calls_func(Expr *e);
static int never_moves(Var *a);
static char *new_temp(const char *type);
static int n_held, n_overrides;

/* base.element, and [offset] for an array element: array_check per
 * dimension times the constant stride, as qb64pe computes it. */
static void emit_field(StrBuf *b, Expr *e) {
    Field *f = e->field;
    emit_lvalue(b, e->a);
    sb_printf(b, ".%s", f->cname);
    if (!f->ndims || !e->has_args)
        return;
    sb_putc(b, '[');
    ex_field_index(b, e);
    sb_putc(b, ']');
}

static void emit_field_sub(StrBuf *b, Expr *e, int d) {
    sb_puts(b, RT("arr_check") "((int64_t)(");
    emit_conv(b, qt_is_float(e->args[d]->qt) ? CV_QBR : CV_NONE, e->args[d]);
    sb_printf(b, ") - (%" PRId64 "LL), %" PRId64 "LL)", e->field->lb[d], e->field->n[d]);
}

void ex_field_index(StrBuf *b, Expr *e) {
    Field *f = e->field;
    int64_t stride = 1;
    for (int d = 0; d < f->ndims; d++) {
        if (d)
            sb_puts(b, " + ");
        if (e->args[d]->held)
            sb_puts(b, e->args[d]->subtmp);
        else
            emit_field_sub(b, e, d);
        if (stride != 1)
            sb_printf(b, " * %" PRId64 "LL", stride);
        stride *= f->n[d];
    }
}

enum { UDT_INIT, UDT_FREE, UDT_COPY, UDT_CLEAR };

/* One element of a TYPE value: what init, free, copy or clear does to it. A
 * nested TYPE without strings is plain memory. */
static void udt_field_code(StrBuf *out, Field *f, int what) {
    int str = f->type == QT_STRING && !f->fixlen;
    int nested = f->type == QT_UDT && f->udt->has_strings;
    const char *idx = f->ndims ? "[i]" : "";
    if ((what == UDT_INIT || what == UDT_FREE) && !str && !nested)
        return;
    sb_printf(out, "    ");
    if (what == UDT_CLEAR && !str && !nested) {
        sb_printf(out, "memset(&u->%s, 0, sizeof u->%s);\n", f->cname, f->cname);
        return;
    }
    if (f->fixlen) {
        sb_printf(out, "memcpy(d->%s, s->%s, sizeof d->%s);\n", f->cname, f->cname, f->cname);
        return;
    }
    if (f->ndims)
        sb_printf(out, "for (int64_t i = 0; i < %" PRId64 "; i++) ", f->count);
    if (what == UDT_INIT) {
        if (str)
            sb_printf(out, "u->%s%s = " RT("str_new_var") "();\n", f->cname, idx);
        else
            sb_printf(out, "%s_init(&u->%s%s);\n", f->udt->cname, f->cname, idx);
    } else if (what == UDT_FREE) {
        if (str)
            sb_printf(out, RT("str_free") "(u->%s%s);\n", f->cname, idx);
        else
            sb_printf(out, "%s_free(&u->%s%s);\n", f->udt->cname, f->cname, idx);
    } else if (what == UDT_CLEAR) {
        if (str)
            sb_printf(out, "u->%s%s->len = 0;\n", f->cname, idx);
        else
            sb_printf(out, "%s_clear(&u->%s%s);\n", f->udt->cname, f->cname, idx);
    } else if (str) {
        sb_printf(out, RT("str_set") "(d->%s%s, s->%s%s);\n", f->cname, idx, f->cname, idx);
    } else if (nested) {
        sb_printf(out, "%s_copy(&d->%s%s, &s->%s%s);\n", f->udt->cname, f->cname, idx, f->cname, idx);
    } else {
        sb_printf(out, "d->%s%s = s->%s%s;\n", f->cname, idx, f->cname, idx);
    }
}

/* GET and PUT of a TYPE value (bi_file.c): qb64pe's TYPEs are packed, the
 * elements' bytes one after another with no padding (conformance/random_types),
 * while the C struct is padded. U_<name>_bytes is the packed size (sx_udt_bytes),
 * _pack writes a value's bytes and _unpack reads them back; each is made only when
 * used. */

/* A program written as one file (types == out) has its TYPE functions static;
 * a split program (see emit_program) has them external, defined in its module
 * part and declared in its header (types). */
static void emit_udt_bytes(StrBuf *types, StrBuf *out, Udt *u) {
    const char *link = types == out ? "static " : "";
    sb_printf(types, "enum { %s_bytes = %" PRId64 " };\n", u->cname, sx_udt_bytes(u));
    for (int dir = 1; dir <= 2; dir++) {
        if (!(u->fileio & dir))
            continue;
        if (dir == 1 && types != out)
            sb_printf(types, "void %s_pack(const void *vp, unsigned char *p);\n", u->cname);
        else if (types != out)
            sb_printf(types, "void %s_unpack(void *vp, const unsigned char *p);\n", u->cname);
        if (dir == 1)
            sb_printf(out, "%svoid %s_pack(const void *vp, unsigned char *p) {\n    const %s *u = vp;\n", link,
                      u->cname, u->cname);
        else
            sb_printf(out, "%svoid %s_unpack(void *vp, const unsigned char *p) {\n    %s *u = vp;\n", link,
                      u->cname, u->cname);
        for (int i = 0; i < u->nfields; i++) {
            Field *f = &u->fields[i];
            if (f->type == QT_UDT) {
                const char *idx = f->ndims ? "[i]" : "";
                sb_printf(out, "    ");
                if (f->ndims)
                    sb_printf(out, "for (int64_t i = 0; i < %" PRId64 "; i++) ", f->count);
                sb_printf(out, "{ %s_%s(&u->%s%s, p); p += %s_bytes; }\n", f->udt->cname, dir == 1 ? "pack" : "unpack",
                          f->cname, idx, f->udt->cname);
            } else {
                /* a number's little-endian bytes (runtime/core/qbrt.h); STRING * n as it is */
                int w = f->fixlen ? 1 : qt_bits(f->type) / 8;
                if (dir == 1)
                    sb_printf(out, "    " RT("le_copy") "(p, &u->%s, sizeof u->%s, %d); p += sizeof u->%s;\n",
                              f->cname, f->cname, w, f->cname);
                else
                    sb_printf(out, "    " RT("le_copy") "(&u->%s, p, sizeof u->%s, %d); p += sizeof u->%s;\n",
                              f->cname, f->cname, w, f->cname);
            }
        }
        sb_printf(out, "    (void)p;\n}\n");
    }
    sb_printf(out, "\n");
}

/* The C struct of each TYPE, with _init and _free (used through _ops by
 * arrays) and, when it holds strings, _copy for whole-value assignment and
 * _clear for ERASE, which empties the strings in place.
 * Each is referenced from _ops, so an unused one draws no warning. The
 * struct, the sizes and (split) the declarations go to types, the functions
 * to out (see emit_udt_bytes). */
static void emit_udts(StrBuf *types, StrBuf *out, Program *prog) {
    const char *link = types == out ? "static " : "";
    for (Udt *u = prog->udts; u; u = u->next) {
        if (!u->resolved || u->builtin)
            continue;
        sb_printf(types, "typedef struct %s {\n", u->cname);
        for (int i = 0; i < u->nfields; i++) {
            Field *f = &u->fields[i];
            if (f->fixlen)
                sb_printf(types, "    char %s", f->cname);
            else
                sb_printf(types, "    %s%s%s", ctype_of(f->type, f->udt), f->type == QT_STRING ? "" : " ", f->cname);
            if (f->ndims)
                sb_printf(types, "[%" PRId64 "]", f->count);
            if (f->fixlen)
                sb_printf(types, "[%d]", f->fixlen);
            sb_printf(types, ";\n");
        }
        sb_printf(types, "} %s;\n", u->cname);
        /* _MEM or _OFFSET relies on qb64pe's packed layout: a C99 compile-time
         * check that this target lays the struct out so (docs/adr/1385-type-layout-check.md) */
        if (u->layout)
            sb_printf(types, "typedef char %s_layout[sizeof(%s) == %" PRId64 " ? 1 : -1];\n", u->cname, u->cname,
                      sx_udt_bytes(u));
        if (types != out) {
            sb_printf(types, "void %s_init(void *p);\nvoid %s_free(void *p);\n", u->cname, u->cname);
            if (u->has_strings)
                sb_printf(types, "void %s_copy(void *dp, const void *sp);\nvoid %s_clear(void *p);\n", u->cname, u->cname);
            sb_printf(types, "extern " RT("udt_ops") " %s_ops;\n", u->cname);
        }
        sb_printf(out, "%svoid %s_init(void *p) {\n    %s *u = p;\n    memset(u, 0, sizeof *u);\n", link, u->cname,
                  u->cname);
        for (int i = 0; i < u->nfields; i++)
            udt_field_code(out, &u->fields[i], UDT_INIT);
        sb_printf(out, "}\n%svoid %s_free(void *p) {\n    %s *u = p;\n    (void)u;\n", link, u->cname, u->cname);
        for (int i = 0; i < u->nfields; i++)
            udt_field_code(out, &u->fields[i], UDT_FREE);
        sb_printf(out, "}\n");
        if (u->has_strings) {
            sb_printf(out, "%svoid %s_copy(void *dp, const void *sp) {\n    %s *d = dp;\n    const %s *s = sp;\n",
                      link, u->cname, u->cname, u->cname);
            for (int i = 0; i < u->nfields; i++)
                udt_field_code(out, &u->fields[i], UDT_COPY);
            sb_printf(out, "}\n%svoid %s_clear(void *p) {\n    %s *u = p;\n", link, u->cname, u->cname);
            for (int i = 0; i < u->nfields; i++)
                udt_field_code(out, &u->fields[i], UDT_CLEAR);
            sb_printf(out, "}\n");
            sb_printf(out, RT("udt_ops") " %s_ops = {%s_init, %s_free, %s_copy, %s_clear, 0};\n\n", u->cname, u->cname,
                      u->cname, u->cname, u->cname);
        } else {
            sb_printf(out, RT("udt_ops") " %s_ops = {%s_init, %s_free, 0, 0, 0};\n\n", u->cname, u->cname, u->cname);
        }
        if (u->fileio)
            emit_udt_bytes(types, out, u);
    }
}

/* The parts qb64pe copies a TYPE value in (conformance/type_assign_subscripts):
 * each string by itself and each run of memory between strings, nested TYPEs
 * with strings walked in place and ending a run on either side. Each part is
 * the C statements that copy it from *s to *d. */
typedef struct {
    char **stmt;
    int n;
    StrBuf run;
    int run_used;
} UdtParts;

static void part_add(UdtParts *ps, char *stmt) {
    ps->stmt = xrealloc(ps->stmt, (size_t)(ps->n + 1) * sizeof *ps->stmt);
    ps->stmt[ps->n++] = stmt;
}

static void part_flush(UdtParts *ps) {
    if (ps->run_used)
        part_add(ps, sb_take(&ps->run));
    ps->run_used = 0;
}

static void udt_parts(UdtParts *ps, Udt *u, const char *prefix) {
    for (int i = 0; i < u->nfields; i++) {
        Field *f = &u->fields[i];
        int str = f->type == QT_STRING && !f->fixlen;
        int nested = f->type == QT_UDT && f->udt->has_strings;
        if (!str && !nested) {
            if (f->ndims || f->fixlen)
                sb_printf(&ps->run, "memcpy(d->%s%s, s->%s%s, sizeof d->%s%s); ", prefix, f->cname, prefix, f->cname,
                          prefix, f->cname);
            else
                sb_printf(&ps->run, "d->%s%s = s->%s%s; ", prefix, f->cname, prefix, f->cname);
            ps->run_used = 1;
            continue;
        }
        part_flush(ps);
        for (int64_t k = 0; k < f->count; k++) {
            char idx[32] = "";
            if (f->ndims)
                snprintf(idx, sizeof idx, "[%" PRId64 "]", k);
            if (str) {
                StrBuf b;
                sb_init(&b);
                sb_printf(&b, RT("str_set") "(d->%s%s%s, s->%s%s%s);", prefix, f->cname, idx, prefix, f->cname, idx);
                part_add(ps, sb_take(&b));
            } else {
                StrBuf np;
                sb_init(&np);
                sb_printf(&np, "%s%s%s.", prefix, f->cname, idx);
                char *path = sb_take(&np);
                udt_parts(ps, f->udt, path);
                part_flush(ps);
                free(path);
            }
        }
    }
}

/* A whole TYPE value assigned: memory, plus the strings copied. */
static void emit_udt_assign(Emitter *E, Udt *u, const char *dst, const char *src) {
    if (u->has_strings)
        ex_line(E, "%s_copy(&(%s), &(%s));", u->cname, dst, src);
    else
        ex_line(E, "%s = %s;", dst, src);
}

/* The same when a subscript of either side calls a FUNCTION: qb64pe copies the
 * parts one statement each and evaluates both subscripts again for every part,
 * source first (type_assign_subscripts); the pointers are taken in that order,
 * because C leaves the operands of "=" unordered (clang evaluates the target
 * first), and after the last call (elem_ref_whole). */
static void emit_udt_parts(Emitter *E, Udt *u, Expr *target, Expr *value) {
    UdtParts ps;
    memset(&ps, 0, sizeof ps);
    sb_init(&ps.run);
    udt_parts(&ps, u, "");
    part_flush(&ps);
    for (int i = 0; i < ps.n; i++) {
        int mark = n_held;
        StrBuf s, d;
        ex_hold(E, (const ExHold[]){{value, 1, 1}, {target, 1, 1}}, 2, 0);
        sb_init(&s);
        sb_init(&d);
        emit_expr(&s, value);
        emit_lvalue(&d, target);
        ex_line(E, "{ const %s *s = &(%s); %s *d = &(%s); %s }", u->cname, s.s, u->cname, d.s, ps.stmt[i]);
        sb_free(&s);
        sb_free(&d);
        hold_close(mark);
        free(ps.stmt[i]);
    }
    free(ps.stmt);
    sb_free(&ps.run);
}

/* ---- arrays (docs/adr/0011-arrays.md) ------------------------------------------ */

void ex_array(StrBuf *b, Var *a) {
    if (a->kind == VK_PARAM)
        sb_puts(b, a->cname);
    else
        sb_printf(b, "(&%s)", a->cname);
}

/* The element offset, as qb64pe computes it: array_check(subscript - lower
 * bound, count) per dimension, times the dimension's stride. */
static void emit_offset(StrBuf *b, Expr *e) {
    int hold = hold_open(b, e, "(");
    if (e->nargs == 0)
        sb_putc(b, '0');
    for (int d = 0; d < e->nargs; d++) {
        Expr *x = e->args[d];
        if (d)
            sb_puts(b, " + ");
        if (x->held) {
            sb_printf(b, RT("arr_check") "(%s, ", x->subtmp);
        } else {
            sb_puts(b, RT("arr_check") "((int64_t)(");
            emit_conv(b, qt_is_float(x->qt) ? CV_QBR : CV_NONE, x);
            sb_puts(b, ") - ");
            ex_array(b, e->var);
            sb_printf(b, "->lb[%d], ", d);
        }
        ex_array(b, e->var);
        sb_printf(b, "->n[%d])", d);
        if (d) {
            sb_puts(b, " * ");
            ex_array(b, e->var);
            sb_printf(b, "->st[%d]", d);
        }
    }
    if (hold >= 0) {
        sb_putc(b, ')');
        hold_close(hold);
    }
}

void ex_arr_offset(StrBuf *b, Expr *elem) {
    emit_offset(b, elem);
}

/* A value stored into a _BIT * n variable, as qb64pe stores it: the low n bits,
 * sign-extended for a signed one (conformance/bit_store, bit_widths) */
static char *bit_value(QType t, const char *v) {
    StrBuf b;
    sb_init(&b);
    int n = qt_bit_width(t);
    if (n == 64)
        sb_printf(&b, "(%s)(%s)", qt_ctype(t), v);
    else if (qt_is_unsigned(t))
        sb_printf(&b, "(%s)((uint64_t)(%s) & %" PRIu64 "ULL)", qt_ctype(t), v, ((uint64_t)1 << n) - 1);
    else
        sb_printf(&b, "(%s)(int64_t)((((uint64_t)(%s) & %" PRIu64 "ULL) ^ %" PRIu64 "ULL) - %" PRIu64 "ULL)",
                  qt_ctype(t), v, ((uint64_t)1 << n) - 1, (uint64_t)1 << (n - 1), (uint64_t)1 << (n - 1));
    return sb_take(&b);
}

/* The store of value into element qbi of a _BIT array */
static void bit_elem_store(StrBuf *b, Var *a, const char *value) {
    sb_printf(b, RT("bits_set") "(%d, (uint64_t *)", qt_bit_width(a->type));
    ex_array(b, a);
    sb_printf(b, "->data, qbi, (int64_t)(%s));", value);
}

/* An element of an array; of a STRING * n array, a char * to its bytes */
static void emit_element(StrBuf *b, Var *a, const char *offset) {
    if (qt_is_bit(a->type)) {
        if (qt_is_unsigned(a->type))
            sb_puts(b, RT("ubits_get") "((uint64_t *)");
        else
            sb_printf(b, RT("bits_get") "(%d, (uint64_t *)", qt_bit_width(a->type));
        ex_array(b, a);
        sb_printf(b, "->data, %s)", offset);
        return;
    }
    if (a->fixlen) {
        sb_puts(b, "((char *)");
        ex_array(b, a);
        sb_printf(b, "->data + (int64_t)(%s) * %d)", offset, a->fixlen);
        return;
    }
    sb_printf(b, "((%s *)", ctype_of(a->type, a->udt));
    ex_array(b, a);
    sb_printf(b, "->data)[%s]", offset);
}

static int kept_use(StrBuf *b, Expr *e);

static void emit_index(StrBuf *b, Expr *e) {
    if (kept_use(b, e))
        return;
    StrBuf ob;
    sb_init(&ob);
    emit_offset(&ob, e);
    char *off = sb_take(&ob);
    emit_element(b, e->var, off);
    free(off);
}

/* (const int64_t[]){lower, upper, ...}: bounds converted as subscripts are */
static void emit_bounds(StrBuf *b, Expr **bounds, int ndims) {
    sb_puts(b, "(const int64_t[]){");
    for (int i = 0; i < 2 * ndims; i++) {
        if (i)
            sb_puts(b, ", ");
        if (!bounds[i]) {
            sb_putc(b, '0');
            continue;
        }
        sb_puts(b, "(int64_t)(");
        emit_conv(b, qt_is_float(bounds[i]->qt) ? CV_QBR : CV_NONE, bounds[i]);
        sb_putc(b, ')');
    }
    sb_putc(b, '}');
}

/* Sets up an array: unallocated, then allocated if it is static. */
static char *array_setup(Var *a) {
    int ndims = a->ndims < 0 ? 1 : a->ndims; /* STATIC name() that has no REDIM and no subscript */
    StrBuf b;
    sb_init(&b);
    if (a->type == QT_UDT)
        sb_printf(&b, RT("arr_init_udt") "(&%s, %d, (int32_t)sizeof(%s), &%s_ops);", a->cname, ndims,
                  a->udt->cname, a->udt->cname);
    else if (a->fixlen)
        sb_printf(&b, RT("arr_init") "(&%s, %d, %d, 0);", a->cname, ndims, a->fixlen);
    else
        sb_printf(&b, RT("arr_init") "(&%s, %d, (int32_t)sizeof(%s), %d);", a->cname, ndims,
                  qt_is_bit(a->type) ? "uint64_t" : c_type(a->type), a->type == QT_STRING);
    if (a->is_static) {
        /* allocated on entry, but a local array of a SUB is not flagged static (conformance/arr_sub_local) */
        sb_printf(&b, " " RT("arr_dim") "(&%s, %d, ", a->cname, a->kind == VK_LOCAL && !a->persist ? 0 : 1);
        emit_bounds(&b, a->bounds, a->ndims);
        sb_puts(&b, ");");
    }
    return sb_take(&b);
}

/* ERASE, and REDIM without _PRESERVE, of an array element of a TYPE: its values
 * zeroed in place, its strings emptied (qb64pe source/qb64pe.bas, 'ERASE' and
 * 'REDIM': memset, ->len=0 and clear_udt_with_varstrings per value). */
void ex_member_clear(Emitter *E, Expr *e) {
    Field *f = e->field;
    StrBuf lv;
    sb_init(&lv);
    emit_lvalue(&lv, e);
    if (f->type == QT_STRING && !f->fixlen)
        ex_line(E, "{ " RT("str") " **qbmp = %s; for (int64_t i = 0; i < %" PRId64 "; i++) qbmp[i]->len = 0; }", lv.s,
                f->count);
    else if (f->type == QT_UDT && f->udt->has_strings)
        ex_line(E, "{ %s *qbmp = %s; for (int64_t i = 0; i < %" PRId64 "; i++) %s_clear(&qbmp[i]); }", f->udt->cname,
                lv.s, f->count, f->udt->cname);
    else
        ex_line(E, "memset(&%s, 0, sizeof(((%s *)0)->%s));", lv.s, e->a->udt->cname, f->cname);
    sb_free(&lv);
}

/* DIM or REDIM of the dynamic arrays of a statement; 0 if there are none */
static int emit_dim(Emitter *E, Stmt *s) {
    int any = 0;
    for (int i = 0; i < s->ndecls; i++) {
        if (s->decls[i].member) {
            if (!s->preserve) {
                ex_member_clear(E, s->decls[i].member);
                any = 1;
            }
            continue;
        }
        Var *a = s->decls[i].var;
        if (!a || (a->is_static && !s->mode && a->bounds == s->decls[i].bounds) || s->decls[i].ndims < 0)
            continue;
        StrBuf b;
        sb_init(&b);
        sb_puts(&b, s->preserve ? RT("arr_redim_preserve") "(" : s->mode ? RT("arr_redim") "(" : RT("arr_dim") "(");
        ex_array(&b, a);
        sb_puts(&b, s->mode ? ", " : ", 0, ");
        emit_bounds(&b, s->decls[i].bounds, s->decls[i].ndims);
        sb_puts(&b, ");");
        char *t = sb_take(&b);
        ex_line(E, "%s", t);
        free(t);
        any = 1;
    }
    return any;
}

static void emit_lvalue(StrBuf *b, Expr *var) {
    /* a comma expression is no lvalue; a STRING * n element is a pointer and a _BIT one a value already */
    int plain = var->kind == EX_INDEX && (var->var->fixlen || qt_is_bit(var->var->type));
    int hold = hold_open(b, var, plain ? "(" : "(*(");
    if (hold >= 0 && !plain)
        sb_putc(b, '&');
    if (var->kind == EX_INDEX)
        emit_index(b, var);
    else if (var->kind == EX_FIELD)
        emit_field(b, var);
    else
        var_ref(b, var->var);
    if (hold >= 0) {
        sb_puts(b, plain ? ")" : "))");
        hold_close(hold);
    }
}

void ex_lvalue(StrBuf *b, Expr *var) {
    emit_lvalue(b, var);
}

/* The bytes of a STRING * n variable, array element or element */
void ex_fixstr_ptr(StrBuf *b, Expr *e) {
    if (e->kind == EX_VAR)
        sb_puts(b, e->var->cname);
    else
        emit_lvalue(b, e);
}

/* A string target written by a runtime call: a STRING * n one is a
 * temporary copy that it takes back, truncated or padded, when the statement
 * ends (qbrt_fixstr_ref). */
void ex_string_target(StrBuf *b, Expr *e) {
    if (e->fixlen) {
        sb_puts(b, RT("fixstr_ref") "(");
        if (pin_strs)
            emit_fixed_arg(b, e);
        else
            ex_fixstr_ptr(b, e);
        sb_printf(b, ", %d)", e->fixlen);
    } else {
        int pinned = pin_strs && pin_open(b, e, 0);
        emit_lvalue(b, e);
        if (pinned)
            sb_putc(b, ')');
    }
}

void ex_elem_store(StrBuf *b, Expr *e, const char *off, const char *value) {
    sb_puts(b, "if (!" RT("new_error") ") ");
    emit_element(b, e->var, off);
    sb_printf(b, " = %s;", value);
}

/* A numeric target stored as qb64pe's C++17 stores it (conformance/read_targets,
 * input_more_targets): an array element gets its offset first and the value
 * only if no error is pending, so a failed check reads nothing; a TYPE
 * element gets the value first, then its subscript checks (a failed one
 * stores into element 0). */
void ex_num_store(StrBuf *b, Expr *e, const char *value) {
    if (e->kind == EX_INDEX) {
        sb_puts(b, "{ int64_t qbi = ");
        emit_offset(b, e);
        sb_puts(b, "; if (!" RT("new_error") ") ");
        if (qt_is_bit(e->var->type)) {
            bit_elem_store(b, e->var, value);
            sb_puts(b, " }");
            return;
        }
        emit_element(b, e->var, "qbi");
        sb_printf(b, " = %s; }", value);
    } else if (e->kind == EX_FIELD) {
        sb_printf(b, "{ %s qbv = %s; ", qt_ctype(e->qt), value);
        emit_lvalue(b, e);
        sb_puts(b, " = qbv; }");
    } else if (qt_is_bit(e->qt)) {
        char *bv = bit_value(e->qt, value);
        emit_lvalue(b, e);
        sb_printf(b, " = %s;", bv);
        free(bv);
    } else {
        emit_lvalue(b, e);
        sb_printf(b, " = %s;", value);
    }
}

/* ---- evaluation order (docs/adr/1129-operand-evaluation-order.md) ------------- */

/* qb64pe leaves the order of operands to its C++ compiler; C leaves it open
 * too. Where it can be observed (a FUNCTION changes what another operand
 * reads), the operands evaluated first are stored in temporaries with comma
 * operators, in the order g++ gives qb64pe's C++. */

static void add_decl(Emitter *E, const char *text);

static Emitter *cur_E; /* the function being emitted: owner of the temporaries */
static int n_evtmp;

static int watchdog; /* qbooster --watchdog */

void emit_set_watchdog(int on) {
    watchdog = on;
}

static int qbasic_sound; /* qbooster --qbasic-sound */

void emit_set_qbasic_sound(int on) {
    qbasic_sound = on;
}

/* The back-edge check of the watchdog (ADR-1062); nothing without --watchdog. */
static void emit_watchdog(Emitter *E) {
    if (watchdog)
        ex_line(E, "if (--" RT("wd_left") " < 0) " RT("watchdog") "();");
}

/* Builtins whose call changes state another operand can read. */
static int bi_has_effect(const Builtin *bi) {
    static const char *const names[] = {
        "RND", "_NEWIMAGE", "_COPYIMAGE", "_LOADIMAGE", "_LOADFONT", "_CLIPBOARDIMAGE", "_KEYHIT", "_DEVICEINPUT", "INKEY$",
        "_MOUSEINPUT", "INPUT$", "_EXIT", "_FILES$", "SHELL", "_SHELLHIDE", "_OPENCLIENT", "_MESSAGEBOX", "_INPUTBOX$",
        "_OPENFILEDIALOG$", "_SAVEFILEDIALOG$", "_SELECTFOLDERDIALOG$", "_COLORCHOOSERDIALOG", "_RESIZE", NULL};
    for (int i = 0; names[i]; i++)
        if (!strcmp(bi->name, names[i]))
            return 1;
    return 0;
}

static int args_have_effect(Expr **args, int n);

/* A FUNCTION call or a stateful builtin anywhere in the expression. */
static int has_effect(Expr *e) {
    if (!e)
        return 0;
    switch (e->kind) {
    case EX_NUM:
    case EX_STR:
    case EX_VAR: return 0;
    case EX_UNARY: return has_effect(e->a);
    case EX_BINARY: return has_effect(e->a) || has_effect(e->b);
    case EX_CALL:
        if (e->proc || (e->bi && bi_has_effect(e->bi)))
            return 1;
        return args_have_effect(e->args, e->nargs);
    case EX_INDEX: return args_have_effect(e->args, e->nargs);
    case EX_FIELD: return has_effect(e->a) || args_have_effect(e->args, e->nargs);
    }
    return 1;
}

static int args_have_effect(Expr **args, int n) {
    for (int i = 0; i < n; i++)
        if (has_effect(args[i]))
            return 1;
    return 0;
}

/* Gives the same value wherever it is evaluated: no variable, no call. */
static int is_fixed(Expr *e) {
    switch (e->kind) {
    case EX_NUM:
    case EX_STR: return 1;
    case EX_VAR: return e->var && e->var->kind == VK_CONST;
    case EX_UNARY: return is_fixed(e->a);
    case EX_BINARY: return is_fixed(e->a) && is_fixed(e->b);
    default: return 0;
    }
}

static int is_qbr(Conv c) {
    return c == CV_QBR || c == CV_QBR_F2L || c == CV_QBR_D2L;
}

/* qb64pe's C++ for the expression calls no function (array_check, qbr, pow2,
 * the qbs_ string functions and most builtins are calls; LEN of a variable,
 * and INT, FIX, CINT, CLNG, CSNG and CDBL of an integer, are not:
 * conformance/eval_order_and). */
static int cpp_call_free(Expr *e) {
    switch (e->kind) {
    case EX_NUM: return 1;
    case EX_STR: return 0;
    case EX_VAR: return e->qt != QT_STRING;
    case EX_UNARY: return !is_qbr(e->conv_a) && cpp_call_free(e->a);
    case EX_BINARY:
        if (e->a->qt == QT_STRING || e->op == OP_POW || e->round_result || is_qbr(e->conv_a) || is_qbr(e->conv_b))
            return 0;
        return cpp_call_free(e->a) && cpp_call_free(e->b);
    case EX_CALL: {
        if (!e->bi || e->nargs != 1 || !e->args[0])
            return 0;
        Expr *x = e->args[0];
        const char *n = e->bi->name;
        if (!strcmp(n, "LEN"))
            return e->ival >= 0 || x->kind == EX_VAR;
        if (!strcmp(n, "INT") || !strcmp(n, "FIX") || !strcmp(n, "CINT") || !strcmp(n, "CLNG") ||
            !strcmp(n, "CSNG") || !strcmp(n, "CDBL"))
            return qt_is_int(x->qt) && cpp_call_free(x);
        return 0;
    }
    case EX_INDEX: return 0;
    case EX_FIELD: return e->nargs == 0 && (e->a->kind == EX_VAR || (e->a->kind == EX_FIELD && cpp_call_free(e->a)));
    }
    return 0;
}

/* qb64pe writes AND as "a & -(b op c)"; when the comparison calls nothing,
 * g++ folds that into "(b op c) * a" and evaluates the comparison first. The
 * same holds for "a & -(b && c)", "a & -(b || c)" and _NEGATE's
 * "a & -(!(b))" (conformance/eval_order_short_circuit). */
static int and_right_first(Expr *e) {
    Expr *r = e->b;
    if (e->op != OP_AND || !cpp_call_free(r))
        return 0;
    if (r->kind == EX_UNARY)
        return r->op == OP_NEGATE;
    return r->kind == EX_BINARY && ((r->op >= OP_EQ && r->op <= OP_GE && r->a->qt != QT_STRING) ||
                                    r->op == OP_ANDALSO || r->op == OP_ORELSE);
}

/* One operand of a sequenced evaluation: its value, or (addr) the address
 * or string a by-reference argument passes. */
typedef struct {
    Expr *e;
    const char *addr_type; /* NULL: the value, held in a temporary of its C type */
} SeqItem;

/* An element passed by reference computes its address: it reads its subscripts. */
static int addr_is_fixed(Expr *e) {
    if (e->kind == EX_INDEX)
        return 0;
    if (e->kind == EX_FIELD)
        return e->nargs == 0 && addr_is_fixed(e->a);
    return 1;
}

static const char *value_ctype(Expr *e) {
    if (e->qt == QT_STRING)
        return RT("str") " *";
    switch (e->ct) {
    case CT_INT: return "int";
    case CT_UINT: return "unsigned int";
    case CT_LLONG: return "long long";
    case CT_ULLONG: return "unsigned long long";
    case CT_FLOAT: return "float";
    case CT_DOUBLE: return "double";
    case CT_LDOUBLE: return "long double";
    default: fatal("internal error: no C type for an evaluation temporary");
    }
    return NULL;
}

static Expr *overrides[256];

static int overridden(Expr *e) {
    for (int i = n_overrides - 1; i >= 0; i--)
        if (overrides[i] == e)
            return 1;
    return 0;
}

/* No SUB or FUNCTION that a statement calls can free the array's memory: it is
 * allocated once (REDIM of it is an error, and ERASE keeps its memory), or it
 * is a local array of this call that no other procedure gets. */
static int never_moves(Var *a) {
    if (a->is_static && (a->kind == VK_GLOBAL || a->persist))
        return 1;
    return a->kind == VK_LOCAL && !a->persist && !a->passed;
}

/* The string that the expression gives can be an array element or an element of
 * a TYPE value itself, not a copy, and a called procedure can free it: the runtime
 * string functions pass on their argument (ADR-0008). */
static int is_elem_str(Expr *e) {
    if (!e || e->qt != QT_STRING || e->fixlen)
        return 0;
    switch (e->kind) {
    case EX_INDEX: return !never_moves(e->var);
    case EX_FIELD: return 1; /* SWAP of two records moves the string itself into the other one */
    case EX_BINARY: return is_elem_str(e->a) || is_elem_str(e->b);
    case EX_CALL:
        for (int i = 0; e->bi && i < e->nargs; i++)
            if (is_elem_str(e->args[i]))
                return 1;
        return 0;
    default: return 0;
    }
}

/* Such a string is kept until the statement ends, whatever a SUB or FUNCTION
 * does to its array before (#797). With by_ref, e is any element whose address
 * is taken: its array's memory is kept (#807), unless the array never moves. */
static int pin_open(StrBuf *b, Expr *e, int by_ref) {
    if (is_elem_str(e)) {
        sb_puts(b, RT("str_pin") "(");
        return 1;
    }
    while (e->kind == EX_FIELD)
        e = e->a;
    if (!by_ref || e->kind != EX_INDEX)
        return 0;
    if (never_moves(e->var))
        return 0;
    sb_puts(b, RT("arr_pin") "(");
    ex_array(b, e->var);
    sb_puts(b, ", ");
    return 1;
}

/* The bytes of a STRING * n argument */
static void emit_fixed_arg(StrBuf *b, Expr *a) {
    int pinned = pin_open(b, a, 1);
    ex_fixstr_ptr(b, a);
    if (pinned)
        sb_putc(b, ')');
}

/* ---- elements whose subscripts call a FUNCTION (docs/adr/1822-element-address-last.md) ---- */

/* The FUNCTION can REDIM the array whose element a statement uses, and C lets a
 * compiler take the element's address before the call. So the subscripts are
 * evaluated and checked first, in qb64pe's order, into temporaries ("held"), and
 * the address is formed after the last call, where each held subscript is checked
 * against the array as it is then. */

enum { HAS_FUNCTION, HAS_EFFECT, HAS_CALL };

static int args_have(Expr **args, int n, int what);

/* Evaluating the expression, as it is written now, calls a FUNCTION of the program
 * (HAS_FUNCTION); that or a builtin that changes state (HAS_EFFECT); or it can see what
 * such a builtin changes, or raise an error, after which such a builtin does nothing (HAS_CALL):
 * any call, a subscript, ^ with an exponent that may have a fraction, \ and MOD (no other
 * operator or conversion raises one: conformance/stmt_order_errors). */
static int expr_has(Expr *e, int what) {
    if (!e || (e->evtmp && overridden(e)))
        return 0;
    switch (e->kind) {
    case EX_UNARY: return expr_has(e->a, what);
    case EX_BINARY:
        if (what == HAS_CALL && ((e->op == OP_POW && !qt_is_int(e->b->qt)) ||
                                 ((e->op == OP_IDIV || e->op == OP_MOD) && e->div_form == DIV_CHECKED)))
            return 1;
        return expr_has(e->a, what) || expr_has(e->b, what);
    case EX_CALL:
        return e->proc || what == HAS_CALL || (what == HAS_EFFECT && e->bi && bi_has_effect(e->bi)) ||
               args_have(e->args, e->nargs, what);
    case EX_FIELD:
        if (expr_has(e->a, what))
            return 1;
        /* fall through */
    case EX_INDEX: return (what == HAS_CALL && e->nargs && !e->args[0]->held) || args_have(e->args, e->nargs, what);
    default: return 0;
    }
}

static int args_have(Expr **args, int n, int what) {
    for (int i = 0; i < n; i++)
        if (args[i] && !args[i]->held && expr_has(args[i], what))
            return 1;
    return 0;
}

static int calls_func(Expr *e) {
    return expr_has(e, HAS_FUNCTION);
}

static Expr **held;
static int cap_held;

/* Writes "t = subscript, " for each subscript on the way to the element, the array's
 * first. The limit is read before the subscript and the lower bound after it, as
 * g++ compiles qb64pe's array_check(subscript - lower, limit). */
static void hold_subs(StrBuf *b, Expr *e) {
    if (e->kind == EX_FIELD)
        hold_subs(b, e->a);
    else if (e->kind != EX_INDEX)
        return;
    for (int d = 0; d < e->nargs; d++) {
        Expr *x = e->args[d];
        if (x->held)
            continue;
        char *t = new_temp("int64_t");
        if (e->kind == EX_INDEX) {
            char *lim = new_temp("int64_t");
            sb_printf(b, "%s = ", lim);
            ex_array(b, e->var);
            sb_printf(b, "->n[%d], %s = (int64_t)(", d, t);
            emit_conv(b, qt_is_float(x->qt) ? CV_QBR : CV_NONE, x);
            sb_printf(b, "), %s = " RT("arr_check") "(%s - ", t, t);
            ex_array(b, e->var);
            sb_printf(b, "->lb[%d], %s), ", d, lim);
            free(lim);
        } else {
            sb_printf(b, "%s = ", t);
            emit_field_sub(b, e, d);
            sb_puts(b, ", ");
        }
        free(x->subtmp);
        x->subtmp = t;
        x->held = 1;
        if (n_held == cap_held) {
            cap_held = cap_held ? 2 * cap_held : 64;
            held = xrealloc(held, (size_t)cap_held * sizeof *held);
        }
        held[n_held++] = x;
    }
}

static void hold_close(int mark) {
    while (n_held > mark)
        held[--n_held]->held = 0;
}

/* The element's subscripts call a FUNCTION: writes before and its held subscripts and returns
 * what hold_close() needs, else -1. One subscript into memory that never moves needs none. */
static int hold_open(StrBuf *b, Expr *e, const char *before) {
    int nsubs = 0;
    Expr *root = e;
    if (!cur_E || (e->kind != EX_INDEX && e->kind != EX_FIELD) || !calls_func(e))
        return -1;
    for (; root->kind == EX_FIELD; root = root->a)
        nsubs += root->nargs;
    if (root->kind == EX_INDEX)
        nsubs += root->nargs;
    if (nsubs == 1 && (root->kind != EX_INDEX || never_moves(root->var)))
        return -1;
    int mark = n_held;
    sb_puts(b, before);
    hold_subs(b, e);
    return mark;
}

int ex_calls(Expr *e) {
    return calls_func(e);
}

int ex_effect(Expr *e) {
    return expr_has(e, HAS_EFFECT);
}

static int n_subs_with_call(Expr *e) {
    int n = 0;
    if (e->kind != EX_INDEX && e->kind != EX_FIELD)
        return 0;
    for (int d = 0; d < e->nargs; d++)
        n += !e->args[d]->held && expr_has(e->args[d], HAS_CALL);
    return n + (e->kind == EX_FIELD ? n_subs_with_call(e->a) : 0);
}

/* The last operand that has to be evaluated before the text of the statement, or -1: the last
 * that calls a FUNCTION; or, after it, the last whose builtin changes state, if another of those
 * operands or another subscript can see that change or qb64pe evaluates the operand more than once. */
static int hold_last(const ExHold *items, int n, int all) {
    int last = -1, effect = -1, order = all, seen = 0;
    for (int i = 0; i < n; i++)
        if (calls_func(items[i].e))
            last = i;
    for (int i = last + 1; i < n; i++) {
        Expr *x = items[i].e;
        if (!expr_has(x, HAS_CALL))
            continue;
        seen++;
        if (!ex_effect(x))
            continue;
        effect = i;
        order = order || items[i].times > 1 || (items[i].elem && n_subs_with_call(x) > 1);
    }
    if (effect >= 0 && (order || seen > 1))
        last = effect;
    return last >= 0 && all ? n - 1 : last;
}

/* The operands of a statement or a call of the runtime in qb64pe's order. When hold_last
 * finds one, writes "t = operand, " for it and those before it: a value into
 * a temporary, an element (elem) as its held subscripts. From then on they emit as those,
 * so the text written next calls nothing and takes its addresses last. With all, every
 * operand is evaluated here if one calls. */
static int hold_items(StrBuf *b, const ExHold *items, int n, int all) {
    int last = hold_last(items, n, all), function = 0;
    if (last < 0)
        return 0;
    for (int i = 0; i < n; i++)
        function = function || calls_func(items[i].e);
    for (int i = 0; i <= last; i++) {
        Expr *x = items[i].e;
        if (!x || (!function && !all && !expr_has(x, HAS_CALL)))
            continue;
        if (items[i].elem) {
            int times = ex_effect(x) ? items[i].times : 1;
            StrBuf h;
            sb_init(&h);
            hold_subs(&h, x);
            char *t = sb_take(&h);
            for (int k = 0; k < times; k++)
                sb_puts(b, t);
            free(t);
            continue;
        }
        if (is_fixed(x) || (x->evtmp && overridden(x)))
            continue;
        free(x->evtmp);
        x->evtmp = NULL;
        char *t = new_temp(value_ctype(x));
        for (int k = 0; k == 0 || (k < items[i].times && ex_effect(x)); k++) {
            sb_printf(b, "%s = ", t);
            int pinned = pin_open(b, x, 0);
            emit_expr(b, x);
            sb_puts(b, pinned ? "), " : ", ");
        }
        if (n_overrides == (int)(sizeof overrides / sizeof overrides[0]))
            fatal("internal error: statement with too many operands to order");
        x->evtmp = t;
        overrides[n_overrides++] = x;
    }
    return 1;
}

/* What was written with ", " after each part, as a statement */
static void hold_line(Emitter *E, StrBuf *b) {
    char *t = sb_take(b);
    size_t len = strlen(t);
    if (len) {
        t[len - 2] = 0;
        ex_line(E, "%s;", t);
    }
    free(t);
}

int ex_hold(Emitter *E, const ExHold *items, int n, int all) {
    StrBuf b;
    sb_init(&b);
    int any = hold_items(&b, items, n, all);
    hold_line(E, &b);
    return any;
}

ExMark ex_hold_in(StrBuf *b, const ExHold *items, int n) {
    ExMark m = {n_held, n_overrides, 0};
    if (!cur_E || hold_last(items, n, 0) < 0)
        return m;
    m.open = 1;
    sb_putc(b, '(');
    hold_items(b, items, n, 0);
    return m;
}

void ex_hold_in_end(StrBuf *b, ExMark m) {
    if (m.open)
        sb_putc(b, ')');
    hold_close(m.held);
    n_overrides = m.over;
}

/* The statement calls a FUNCTION: a string element that it reads is kept until it ends (pin_open), as
 * the statement's hook may write calls of the runtime that hold on to it. */
static int stmt_calls(Stmt *s) {
    for (int i = 0; i < s->nitems; i++)
        if (calls_func(s->items[i].e))
            return 1;
    return calls_func(s->ufmt) || calls_func(s->target) || calls_func(s->value) || calls_func(s->a) ||
           calls_func(s->b) || args_have(s->args, s->nargs, HAS_FUNCTION);
}

/* Items in evaluation order (an item with no expression is a point the
 * sequence must reach last: every operand before it is evaluated first). When
 * one of them has an effect and at least two are not fixed, writes "(t1 = item1, t2 = item2, " for each item before the
 * last that is not fixed, and from then on each such item emits as its
 * temporary. Returns what seq_close() needs, or -1 when no order is forced. */
static int seq_open(StrBuf *b, SeqItem *items, int n) {
    if (!cur_E)
        return -1;
    int effect = 0, live = 0, last = -1;
    for (int i = 0; i < n; i++) {
        Expr *x = items[i].e;
        if (has_effect(x))
            effect = 1;
        if (!x || (items[i].addr_type ? !addr_is_fixed(x) : !is_fixed(x))) {
            live++;
            last = i;
        }
    }
    if (!effect || live < 2)
        return -1;
    sb_putc(b, '(');
    int pushed = 0;
    for (int i = 0; i < last; i++) {
        Expr *x = items[i].e;
        const char *at = items[i].addr_type;
        if (at ? addr_is_fixed(x) : is_fixed(x))
            continue;
        if (!x->evtmp) {
            StrBuf nb;
            sb_init(&nb);
            sb_printf(&nb, "qbt%d", ++n_evtmp);
            x->evtmp = sb_take(&nb);
            sb_printf(&nb, "%s %s;", at ? at : value_ctype(x), x->evtmp);
            char *d = sb_take(&nb);
            add_decl(cur_E, d);
            free(d);
        }
        sb_printf(b, "%s = ", x->evtmp);
        int pinned = pin_open(b, x, at != NULL);
        if (!at)
            emit_expr(b, x);
        else if (x->qt == QT_STRING)
            emit_lvalue(b, x);
        else {
            sb_putc(b, '&');
            emit_lvalue(b, x);
        }
        if (pinned)
            sb_putc(b, ')');
        sb_puts(b, ", ");
        if (n_overrides == (int)(sizeof overrides / sizeof overrides[0]))
            fatal("internal error: expression too deeply sequenced");
        overrides[n_overrides++] = x;
        pushed++;
    }
    return pushed;
}

static void seq_close(StrBuf *b, int pushed) {
    if (pushed < 0)
        return;
    n_overrides -= pushed;
    sb_putc(b, ')');
}

/* An argument that is evaluated as a value (not an array name or a type name). */
static int is_value_arg(Expr *x) {
    if (!x || x->qt == QT_NONE || x->qt == QT_UDT)
        return 0;
    if (x->kind == EX_VAR && (!x->var || x->var->ndims))
        return 0;
    if (x->kind == EX_FIELD && x->field && x->field->ndims && !x->nargs)
        return 0;
    return 1;
}

/* Before the emit hook of a statement writes its text: the operands in the order that qb64pe's
 * calls of libqb give nearly every statement, the last one first and the target at the end
 * (conformance/stmt_order_*). A statement with another order sets own_order. */
static void hold_stmt(Emitter *E, Stmt *s) {
    ExHold *items = xcalloc((size_t)s->nargs + 5, sizeof *items);
    int n = 0, live = 0;
    Expr *const slots[] = {s->value, s->cond, s->b, s->a};
    for (int i = 0; i < 4; i++)
        if (is_value_arg(slots[i]))
            items[n++] = (ExHold){slots[i], 0, 1};
    for (int i = s->nargs - 1; i >= 0; i--)
        if (is_value_arg(s->args[i]))
            items[n++] = (ExHold){s->args[i], 0, 1};
    for (int i = 0; i < n; i++)
        live += !is_fixed(items[i].e);
    if (s->target) {
        items[n++] = (ExHold){s->target, 1, 1};
        /* the runtime works on a copy of a STRING * n: it is made after the FUNCTION calls */
        live += addr_is_fixed(s->target) ? s->target->fixlen > 0 : 2;
    }
    if (live > 1)
        ex_hold(E, items, n, 0);
    free(items);
}

/* Builtin and runtime-call arguments: g++ evaluates them right to left. */
static int seq_open_rt_args(StrBuf *b, Expr **args, int nargs) {
    SeqItem *items = xcalloc((size_t)(nargs ? nargs : 1), sizeof *items);
    int n = 0;
    for (int i = nargs - 1; i >= 0; i--)
        if (is_value_arg(args[i]))
            items[n++] = (SeqItem){args[i], NULL};
    int r = seq_open(b, items, n);
    free(items);
    return r;
}

/* A by-reference element argument: what emit_proc_args passes for it. */
static int is_elem_ref(Proc *pr, Expr *a, int i, int *refs) {
    return (a->kind == EX_FIELD || a->kind == EX_INDEX) && (refs[i] || pr->params[i].type == QT_STRING);
}

/* SUB and FUNCTION arguments, right to left; a variable passed by reference
 * is not evaluated, an element passed by reference evaluates its address. */
static int seq_open_proc_args(StrBuf *b, Proc *pr, Expr **args, int nargs, int *refs, int sentinel) {
    SeqItem *items = xcalloc((size_t)nargs + 1, sizeof *items);
    char **types = xcalloc((size_t)(nargs ? nargs : 1), sizeof *types);
    int n = 0;
    for (int i = nargs - 1; i >= 0; i--) {
        Expr *a = args[i];
        Param *pa = &pr->params[i];
        if (pa->is_array)
            continue;
        if (pa->type == QT_STRING && a->fixlen) {
            /* a STRING * n element: its bytes' address, copied by fixstr_ref later */
            if (a->kind == EX_INDEX || a->kind == EX_FIELD)
                items[n++] = (SeqItem){a, "char *"};
            continue;
        }
        if (is_elem_ref(pr, a, i, refs)) {
            StrBuf tb;
            sb_init(&tb);
            sb_printf(&tb, "%s *", pa->type == QT_STRING ? RT("str") : ctype_of(pa->type, pa->udt));
            types[i] = sb_take(&tb);
            items[n++] = (SeqItem){a, types[i]};
        } else if (pa->type == QT_STRING && a->kind == EX_VAR && a->var->fixlen) {
            continue;
        } else if (refs[i] || (pa->type == QT_STRING && a->kind == EX_VAR && a->var->kind != VK_CONST)) {
            continue;
        } else {
            items[n++] = (SeqItem){a, NULL};
        }
    }
    if (sentinel)
        items[n++] = (SeqItem){NULL, NULL};
    int r = seq_open(b, items, n);
    for (int i = 0; i < nargs; i++)
        free(types[i]);
    free(types);
    free(items);
    return r;
}

static int has_var(Expr *e);
static int is_int_ct(Expr *e);

/* A call's operands in qb64pe's order. A STRING * n argument is a copy that
 * the callee works on and the variable takes back when the callee returns:
 * qb64pe copies each such parameter on entry, after every argument has been
 * evaluated, and writes them back in parameter order, so the last parameter
 * wins when one variable is passed twice (conformance/argalias_fixstr,
 * argalias_order). The C compiler leaves the order of a call's arguments
 * open, so the copies are made in a sequence of their own, last parameter
 * first (the write-backs run in the reverse order of the copies,
 * qbrt_fixstr_flush), and a FUNCTION's write-backs run right after the call,
 * not at the end of the statement. */
typedef struct {
    int seq;
    char **fix;   /* per argument: the temporary holding its copy, or NULL */
    char *mark;   /* the temporary holding the temporary-string mark before the copies */
    char *result; /* a FUNCTION: the temporary holding its result */
} ProcCall;

static const char *result_ctype(Expr *e) {
    if (e->qt == QT_STRING)
        return RT("str") " *";
    switch (e->ct) {
    case CT_INT: return "int";
    case CT_UINT: return "unsigned int";
    case CT_LLONG: return "long long";
    case CT_ULLONG: return "unsigned long long";
    case CT_FLOAT: return "float";
    case CT_DOUBLE: return "double";
    case CT_LDOUBLE: return "long double";
    default: return NULL;
    }
}

static char *new_temp(const char *type) {
    StrBuf nb;
    sb_init(&nb);
    sb_printf(&nb, "qbt%d", ++n_evtmp);
    char *name = sb_take(&nb);
    sb_printf(&nb, "%s %s;", type, name);
    char *d = sb_take(&nb);
    add_decl(cur_E, d);
    free(d);
    return name;
}

/* call: the FUNCTION call expression, or NULL for a SUB statement */
static void proc_call_open(StrBuf *b, ProcCall *pc, Proc *pr, Expr **args, int nargs, int *refs, Expr *call) {
    int nfix = 0;
    for (int i = 0; i < nargs; i++)
        if (!pr->params[i].is_array && pr->params[i].type == QT_STRING && args[i]->fixlen)
            nfix++;
    pc->fix = NULL;
    pc->mark = pc->result = NULL;
    if (!nfix || !cur_E || (nfix == 1 && !call && !args_have_effect(args, nargs))) {
        pc->seq = seq_open_proc_args(b, pr, args, nargs, refs, 0);
        return;
    }
    pc->seq = seq_open_proc_args(b, pr, args, nargs, refs, 1);
    if (pc->seq < 0) {
        sb_putc(b, '(');
        pc->seq = 0;
    }
    if (call && result_ctype(call)) {
        pc->mark = new_temp("size_t");
        sb_printf(b, "%s = " RT("tmp_mark") "(), ", pc->mark);
    }
    pc->fix = xcalloc((size_t)nargs, sizeof *pc->fix);
    for (int i = nargs - 1; i >= 0; i--) {
        Expr *a = args[i];
        if (pr->params[i].is_array || pr->params[i].type != QT_STRING || !a->fixlen)
            continue;
        pc->fix[i] = new_temp(RT("str") " *");
        sb_printf(b, "%s = " RT("fixstr_ref") "(", pc->fix[i]);
        if (a->evtmp && overridden(a))
            sb_puts(b, a->evtmp);
        else
            emit_fixed_arg(b, a);
        sb_printf(b, ", %d), ", a->fixlen);
    }
    if (pc->mark)
        pc->result = new_temp(result_ctype(call));
}

static void proc_call_close(StrBuf *b, ProcCall *pc, int nargs) {
    if (pc->result)
        sb_printf(b, ", " RT("fixstr_flush") "(%s), %s", pc->mark, pc->result);
    seq_close(b, pc->seq);
    for (int i = 0; pc->fix && i < nargs; i++)
        free(pc->fix[i]);
    free(pc->fix);
    free(pc->mark);
    free(pc->result);
}

/* Arguments of a SUB or FUNCTION call. */
static void emit_proc_args(StrBuf *b, Proc *pr, Expr **args, int nargs, Conv *convs, int *refs, char **fix) {
    for (int i = 0; i < nargs; i++) {
        Expr *a = args[i];
        QType pt = pr->params[i].type;
        if (i)
            sb_puts(b, ", ");
        if (pr->params[i].is_array) {
            ex_array(b, a->var);
        } else if (pt == QT_STRING && a->fixlen) {
            /* a STRING * n value: the callee gets a copy, taken back after the call */
            if (fix && fix[i])
                sb_puts(b, fix[i]);
            else if (a->evtmp && overridden(a))
                sb_printf(b, RT("fixstr_ref") "(%s, %d)", a->evtmp, a->fixlen);
            else {
                sb_puts(b, RT("fixstr_ref") "(");
                emit_fixed_arg(b, a);
                sb_printf(b, ", %d)", a->fixlen);
            }
        } else if (a->evtmp && overridden(a) && is_elem_ref(pr, a, i, refs)) {
            /* the element's address, taken earlier (seq_open_proc_args) */
            sb_puts(b, a->evtmp);
        } else if (a->kind == EX_FIELD && (refs[i] || pt == QT_STRING)) {
            /* the element itself; a STRING element even in parentheses */
            int pinned = pin_open(b, a, 1);
            if (pt != QT_STRING)
                sb_putc(b, '&');
            emit_lvalue(b, a);
            if (pinned)
                sb_putc(b, ')');
        } else if (a->kind == EX_INDEX && (refs[i] || pt == QT_STRING)) {
            /* the element itself; a string element even in parentheses (conformance/arr_param_more) */
            int pinned = pin_open(b, a, 1);
            if (pt != QT_STRING)
                sb_putc(b, '&');
            emit_lvalue(b, a);
            if (pinned)
                sb_putc(b, ')');
        } else if (refs[i] || (pt == QT_STRING && a->kind == EX_VAR && a->var->kind != VK_CONST)) {
            /* a string variable is passed by reference even in parentheses */
            Var *v = a->var;
            if (pt == QT_STRING || v->kind == VK_PARAM)
                sb_puts(b, v->cname);
            else
                sb_printf(b, "&%s", v->cname);
        } else if (pt == QT_STRING) {
            if (a->kind == EX_VAR) {
                sb_puts(b, RT("str_tmp_copy") "(");
                emit_expr(b, a);
                sb_putc(b, ')');
            } else {
                int pinned = pin_open(b, a, 0);
                emit_expr(b, a);
                if (pinned)
                    sb_putc(b, ')');
            }
        } else {
            sb_printf(b, "&(%s){", qt_ctype(pt));
            /* a constant that does not fit the parameter wraps, under a cast for -Woverflow (as ST_ASSIGN) */
            if (qt_is_int(pt) && ((a->kind == EX_NUM && a->is_int) ||
                                  (convs[i] == CV_NONE && is_int_ct(a) && !has_var(a))))
                sb_printf(b, "(%s)", qt_ctype(pt));
            emit_conv(b, convs[i], a);
            sb_putc(b, '}');
        }
    }
}

void ex_conv(StrBuf *b, Conv c, Expr *e) {
    emit_conv(b, c, e);
}

void ex_as(StrBuf *b, Expr *e, char kind) {
    switch (kind) {
    case 'S':
    case 'N':
        emit_expr(b, e);
        return;
    case 'L':
        sb_puts(b, "(int32_t)(");
        emit_conv(b, qt_is_float(e->qt) ? CV_QBR : CV_NONE, e);
        sb_putc(b, ')');
        return;
    case 'Q':
        sb_puts(b, "(int64_t)(");
        emit_conv(b, qt_is_float(e->qt) ? CV_QBR : CV_NONE, e);
        sb_putc(b, ')');
        return;
    case 'R': sb_puts(b, "(float)("); break;
    case 'D': sb_puts(b, "(double)("); break;
    case 'F': sb_puts(b, "(long double)("); break;
    default: fatal("internal error: bad argument kind '%c'", kind);
    }
    emit_expr(b, e);
    sb_putc(b, ')');
}

void ex_rt_call(StrBuf *b, const char *fn, Expr **args, int nargs, const char *kinds, int passed) {
    int optional = 0;
    sb_printf(b, QBOOSTER_RT_PREFIX "%s(", fn);
    for (int i = 0; i < nargs; i++) {
        char k = kinds[i];
        if (islower((unsigned char)k))
            optional = 1;
        if (i)
            sb_puts(b, ", ");
        if (!args[i])
            sb_puts(b, toupper((unsigned char)k) == 'S' ? RT("str_lit") "(\"\", 0)" : "0");
        else
            ex_as(b, args[i], (char)toupper((unsigned char)k));
    }
    if (optional)
        sb_printf(b, "%s%d", nargs ? ", " : "", passed);
    sb_putc(b, ')');
}

static void emit_call(StrBuf *b, Expr *e) {
    if (e->proc) {
        ProcCall pc;
        proc_call_open(b, &pc, e->proc, e->args, e->nargs, e->arg_ref, e);
        if (pc.result)
            sb_printf(b, "%s = ", pc.result);
        sb_printf(b, "%s(", e->proc->cname);
        emit_proc_args(b, e->proc, e->args, e->nargs, e->arg_conv, e->arg_ref, pc.fix);
        sb_putc(b, ')');
        proc_call_close(b, &pc, e->nargs);
        return;
    }
    const Builtin *bi = e->bi;
    /* _IIF is a C++ conditional in qb64pe: its parts are never evaluated ahead (conformance/iif_basic) */
    int seq = !strcmp(bi->name, "_IIF") ? -1 : seq_open_rt_args(b, e->args, e->nargs);
    if (bi->emit)
        bi->emit(b, e);
    else
        ex_rt_call(b, bi->rt, e->args, e->nargs, bi->args, e->passed);
    seq_close(b, seq);
}

/* Operands the C compiler would diagnose. The BASIC program may legitimately
 * write constant arithmetic that wraps, an out-of-range comparison or a value
 * compared with itself; the generated C must still compile without warnings
 * (conformance/cwarn_const.bas), so such an operand goes through an identity
 * function (runtime/core/qbrt.h), which hides it from the front end's
 * constant diagnostics and changes neither its value nor its type (the
 * widening one aside). */
enum { WRAP_NONE, WRAP_SAME, WRAP_WIDEN };

/* A variable anywhere in the expression; without one the C compiler can fold
 * it (a call such as FIX(-125) with constant arguments included). */
static int has_var(Expr *e) {
    switch (e->kind) {
    case EX_NUM:
    case EX_STR: return 0;
    case EX_VAR:
    case EX_INDEX:
    case EX_FIELD: return 1;
    case EX_UNARY: return has_var(e->a);
    case EX_BINARY: return has_var(e->a) || has_var(e->b);
    case EX_CALL:
        for (int i = 0; i < e->nargs; i++)
            if (e->args[i] && has_var(e->args[i]))
                return 1;
        return 0;
    }
    return 1;
}

static int is_const_expr(Expr *e) {
    return !has_var(e);
}

static int is_int_ct(Expr *e) {
    return e->qt != QT_STRING && (e->ct == CT_INT || e->ct == CT_LLONG);
}

static void emit_wrapped(StrBuf *b, Conv c, Expr *x, int wrap) {
    const char *fn = NULL;
    if (wrap == WRAP_WIDEN) {
        fn = RT("opq_ll");
    } else if (wrap == WRAP_SAME) {
        switch (x->ct) {
        case CT_INT: fn = RT("opq_int"); break;
        case CT_LLONG: fn = RT("opq_ll"); break;
        case CT_UINT: fn = RT("opq_uint"); break;
        case CT_ULLONG: fn = RT("opq_ull"); break;
        case CT_FLOAT: fn = RT("opq_float"); break;
        case CT_DOUBLE: fn = RT("opq_double"); break;
        case CT_LDOUBLE: fn = RT("opq_ldouble"); break;
        default: break;
        }
    }
    if (!fn) {
        emit_conv(b, c, x);
        return;
    }
    sb_printf(b, "%s(", fn);
    emit_conv(b, c, x);
    sb_putc(b, ')');
}

static char *expr_str(Expr *e);

/* How to wrap the operands of a binary operator that is not a string or POW. */
static void operand_wraps(Expr *e, int *wa, int *wb) {
    *wa = *wb = WRAP_NONE;
    if (e->conv_a != CV_NONE || e->conv_b != CV_NONE)
        return;
    int ca = is_const_expr(e->a), cb = is_const_expr(e->b);
    if (e->op >= OP_EQ && e->op <= OP_GE) {
        /* only where C compares in a signed type: widening to long long
         * when the comparison is unsigned would change it (u~&& < 0 with
         * u = 2^63); an unsigned int against a long long constant is a
         * signed comparison and widens safely (conformance/cwarn_unsigned) */
        CType common = e->a->ct > e->b->ct ? e->a->ct : e->b->ct;
        if (e->a->qt != QT_STRING && e->b->qt != QT_STRING && ct_is_int(e->a->ct) && ct_is_int(e->b->ct) &&
            (common == CT_INT || common == CT_LLONG) && (ca || cb)) {
            /* both constant: a side holding a wrapped constant is no longer
             * constant to the C compiler, so neither may be either */
            if (ca)
                *wb = WRAP_WIDEN;
            if (cb)
                *wa = WRAP_WIDEN;
            return;
        }
        /* the text is thrown away, and that of a call may have declared temporaries (held subscripts);
         * no compiler takes two calls for the same value (conformance/elem_ref_cond) */
        if (!ca && !cb && !calls_func(e->a) && !calls_func(e->b)) {
            char *x = expr_str(e->a), *y = expr_str(e->b);
            if (!strcmp(x, y))
                *wb = WRAP_SAME;
            free(x);
            free(y);
        }
        return;
    }
    if ((e->op == OP_ADD || e->op == OP_SUB || e->op == OP_MUL) && ca && cb &&
        is_int_ct(e->a) && is_int_ct(e->b))
        *wa = WRAP_SAME;
}

static void emit_binary(StrBuf *b, Expr *e);

/* "(opq(x) != 0)" or "(opq(x) == 0)": an operand of _ANDALSO, _ORELSE or
 * _NEGATE as a truth value. The identity function keeps a constant or
 * bitwise operand (1 OR 2) from gcc's -Wint-in-bool-context and clang's
 * -Wconstant-logical-operand and -Wtautological-bitwise-compare. */
static void emit_truth(StrBuf *b, Conv c, Expr *x, const char *cmp) {
    CType ct = is_qbr(c) ? CT_LLONG : x->ct;
    const char *fn = ct == CT_INT ? RT("opq_int") : ct == CT_UINT ? RT("opq_uint") : ct == CT_LLONG ? RT("opq_ll")
                   : ct == CT_ULLONG ? RT("opq_ull") : NULL;
    sb_putc(b, '(');
    if (fn)
        sb_printf(b, "%s(", fn);
    else
        sb_putc(b, '(');
    emit_conv(b, c, x);
    sb_printf(b, ") %s 0)", cmp);
}

/* v converts to a C float (24-bit significand), and so to every wider float type, exactly. */
static int float_exact(uint64_t v) {
    while (v && !(v & 1))
        v >>= 1;
    return v < ((uint64_t)1 << 24);
}

static void emit_elem_value(StrBuf *b, Expr *e) {
    if (e->fixlen) {
        sb_puts(b, RT("fixstr_get") "(");
        emit_lvalue(b, e);
        sb_printf(b, ", %d)", e->fixlen);
        return;
    }
    int pinned = pin_strs && pin_open(b, e, 0);
    emit_lvalue(b, e);
    if (pinned)
        sb_putc(b, ')');
}

static void emit_expr(StrBuf *b, Expr *e) {
    if (e->evtmp && overridden(e)) {
        sb_puts(b, e->evtmp);
        return;
    }
    switch (e->kind) {
    case EX_NUM:
        if (e->is_int) {
            const char *suf = e->ct == CT_LLONG ? "LL" : "";
            if (e->ct == CT_ULLONG && !float_exact((uint64_t)e->ival))
                /* clang warns when such a constant is converted to a float type implicitly
                 * (-Wimplicit-const-int-float-conversion: big_unsigned_literal) */
                sb_printf(b, RT("opq_ull") "(%" PRIu64 "ULL)", (uint64_t)e->ival);
            else if (e->ct == CT_ULLONG)
                sb_printf(b, "%" PRIu64 "ULL", (uint64_t)e->ival);
            else if (e->ival == INT64_MIN)
                sb_puts(b, "(-9223372036854775807LL - 1)");
            else if (e->ival < 0)
                sb_printf(b, "(%" PRId64 "%s)", e->ival, suf);
            else
                sb_printf(b, "%" PRId64 "%s", e->ival, suf);
        } else if (e->ctext[0] == '-') {
            sb_printf(b, "(%s)", e->ctext);
        } else {
            sb_puts(b, e->ctext);
        }
        return;
    case EX_STR:
        emit_string_literal(b, e->text, e->len);
        return;
    case EX_VAR:
        var_ref(b, e->var);
        return;
    case EX_UNARY:
        if (e->op == OP_NEGATE) {
            sb_puts(b, "(-");
            emit_truth(b, e->conv_a, e->a, "==");
            sb_putc(b, ')');
            return;
        }
        sb_puts(b, e->op == OP_NEG ? "(-(" : "(~(");
        emit_conv(b, e->conv_a, e->a);
        sb_puts(b, "))");
        return;
    case EX_CALL:
        emit_call(b, e);
        return;
    case EX_INDEX: {
        /* subscripts left to right, as qb64pe's sum of array_check terms */
        SeqItem *items = xcalloc((size_t)e->nargs, sizeof *items);
        for (int i = 0; i < e->nargs; i++)
            items[i] = (SeqItem){e->args[i], NULL};
        int seq = calls_func(e) ? -1 : seq_open(b, items, e->nargs);
        free(items);
        emit_elem_value(b, e);
        seq_close(b, seq);
        return;
    }
    case EX_FIELD:
        emit_elem_value(b, e);
        return;
    case EX_BINARY:
        break;
    }
    /* C's && and || order their operands and skip the right one, as qb64pe's */
    if (e->op == OP_ANDALSO || e->op == OP_ORELSE) {
        emit_binary(b, e);
        return;
    }
    /* string operators and ^ are calls in qb64pe (qbs_add, qbs_equal, pow2):
     * right operand first; AND with a comparison that calls nothing on its
     * right: the comparison first; otherwise left to right */
    int right_first = e->a->qt == QT_STRING || e->op == OP_POW || and_right_first(e);
    SeqItem items[2] = {{right_first ? e->b : e->a, NULL}, {right_first ? e->a : e->b, NULL}};
    int seq = e->round_result ? -1 : seq_open(b, items, 2);
    emit_binary(b, e);
    seq_close(b, seq);
}

static void emit_binary(StrBuf *b, Expr *e) {
    if (e->a->qt == QT_STRING) {
        sb_puts(b, e->op == OP_ADD ? RT("str_add") "(" : str_cmp_fn(e->op));
        if (e->op != OP_ADD)
            sb_putc(b, '(');
        emit_expr(b, e->a);
        sb_puts(b, ", ");
        emit_expr(b, e->b);
        sb_putc(b, ')');
        return;
    }
    if (e->op == OP_POW) {
        sb_puts(b, RT("pow2") "(");
        emit_conv(b, e->conv_a, e->a);
        sb_puts(b, ", ");
        emit_conv(b, e->conv_b, e->b);
        sb_putc(b, ')');
        return;
    }
    if (e->op == OP_ANDALSO || e->op == OP_ORELSE) {
        /* qb64pe: -(a && b) */
        sb_puts(b, "(-(");
        emit_truth(b, e->conv_a, e->a, "!=");
        sb_puts(b, e->op == OP_ANDALSO ? " && " : " || ");
        emit_truth(b, e->conv_b, e->b, "!=");
        sb_puts(b, "))");
        return;
    }
    if ((e->op == OP_IDIV || e->op == OP_MOD) && e->div_form != DIV_PLAIN && ct_is_int(e->ct)) {
        const char *sfx = e->ct == CT_INT ? "i" : e->ct == CT_UINT ? "u" : e->ct == CT_LLONG ? "ll" : "ull";
        if (e->div_form == DIV_MINUS1) {
            sb_printf(b, "%s%s(", e->op == OP_IDIV ? RT("idivm1_") : RT("modm1_"), sfx);
            emit_conv(b, e->conv_a, e->a);
        } else {
            sb_printf(b, "%s%s(", e->op == OP_IDIV ? RT("idiv_") : RT("mod_"), sfx);
            emit_conv(b, e->conv_a, e->a);
            sb_puts(b, ", ");
            emit_conv(b, e->conv_b, e->b);
        }
        sb_putc(b, ')');
        return;
    }
    int rel = e->op >= OP_EQ && e->op <= OP_GE;
    int notl = e->op == OP_EQV || e->op == OP_IMP;
    if (e->round_result) {
        sb_puts(b, RT("qbr") "(");
        e->round_result = 0;
        emit_expr(b, e);
        e->round_result = 1;
        sb_putc(b, ')');
        return;
    }
    /* Integers compare as C converts them, signed against unsigned included.
     * When that comparison is unsigned, both operands go through an
     * identity function of the common type, which performs the same
     * conversion and keeps -Wsign-compare and -Wtype-limits (u < 0) quiet. */
    const char *ida = NULL, *idb = NULL;
    if (rel && ct_is_int(e->a->ct) && ct_is_int(e->b->ct)) {
        int lit = e->a->kind == EX_NUM || e->b->kind == EX_NUM;
        CType common = e->a->ct > e->b->ct ? e->a->ct : e->b->ct;
        if (e->a->ct != e->b->ct || lit) {
            if (common == CT_UINT)
                ida = idb = RT("opq_uint");
            else if (common == CT_ULLONG)
                ida = idb = RT("opq_ull");
        }
        /* a value narrower than int against a literal outside its range
         * (ubyte > -1): the same, for -Wtype-limits */
        if (!ida && lit && common == CT_INT) {
            if (e->a->kind != EX_NUM && qt_bits(e->a->qt) < 32)
                ida = RT("opq_int");
            if (e->b->kind != EX_NUM && qt_bits(e->b->qt) < 32)
                idb = RT("opq_int");
        }
    }
    sb_puts(b, rel ? "(-(" : "(");
    int wa, wb;
    operand_wraps(e, &wa, &wb);
    if (notl)
        sb_puts(b, "(~");
    /* the comparison's own identity function, where it has one, takes the
     * place of the constant wrap */
    if (ida) {
        sb_printf(b, "%s(", ida);
        emit_conv(b, e->conv_a, e->a);
        sb_putc(b, ')');
    } else {
        emit_wrapped(b, e->conv_a, e->a, wa);
    }
    if (notl)
        sb_putc(b, ')');
    sb_printf(b, " %s ", c_binop(e->op));
    if (idb) {
        sb_printf(b, "%s(", idb);
        emit_conv(b, e->conv_b, e->b);
        sb_putc(b, ')');
    } else {
        emit_wrapped(b, e->conv_b, e->b, wb);
    }
    sb_puts(b, rel ? "))" : ")");
}

/* The value of a folded numeric CONST as a C expression of its own type, spelt so that no C
 * compiler warns whatever the value: integers wrapped to the type with an explicit cast, floats
 * as the value qb64pe reads back from the text of its _FLOAT result (%.19LG): a hex literal, or
 * an opaque division for infinity (a text beyond the type's range reads as INF, below it as 0:
 * conformance/const_float_range.bas). */
static char *const_literal(const Var *v) {
    StrBuf b;
    sb_init(&b);
    const ConstVal *c = v->cv;
    QType t = v->type;
    if (qt_is_float(t)) {
        long double x = c->cls == CK_FLT ? c->f : c->cls == CK_UINT ? (long double)c->u : (long double)c->i;
        char text[64];
        if (x == 0)
            x = c->tiny < 0 ? -0.0L : 0.0L;
        snprintf(text, sizeof text, "%.19Lg", x);
        long double val = strtold(text, NULL);
        /* a SINGLE CONST is a double in C (sema.c const_ctype) */
        if (t == QT_DOUBLE || t == QT_SINGLE)
            val = (double)val;
        const char *cast = t == QT_FLOAT ? "" : "(double)";
        if (isinf(val)) {
            sb_printf(&b, "%s%s(" RT("opq_double") "(1.0) / " RT("opq_double") "(0.0))", val < 0 ? "-" : "", cast);
        } else if (t == QT_FLOAT && val != 0 && (isinf((double)val) || (double)val == 0)) {
            /* beyond the double range: its significand times powers of two that each fit a
             * double, exact where long double is wider and INF or 0 without a warning where it
             * is double (32-bit ARM, PowerPC: TARGET=vita-linux, wiiu-linux) */
            int e;
            long double m = frexpl(val, &e);
            sb_printf(&b, "(%LaL", m);
            for (; e > 1000; e -= 1000)
                sb_puts(&b, " * 0x1p+1000L");
            for (; e < -1000; e += 1000)
                sb_puts(&b, " * 0x1p-1000L");
            sb_printf(&b, " * 0x1p%+dL)", e);
        } else if (t == QT_FLOAT) {
            sb_printf(&b, "%La", val);
            sb_puts(&b, "L");
        } else {
            sb_printf(&b, "%a", (double)val);
        }
        if (val < 0 && !isinf(val)) {
            char *s = sb_take(&b);
            sb_init(&b);
            sb_printf(&b, "(%s)", s);
            free(s);
        }
        return sb_take(&b);
    }
    int bits = qt_bits(t);
    uint64_t u = c->cls == CK_UINT ? c->u : (uint64_t)c->i;
    if (bits < 64)
        u &= ((uint64_t)1 << bits) - 1;
    if (qt_is_unsigned(t)) {
        sb_printf(&b, "(%s)%" PRIu64 "ULL", qt_ctype(t), u);
    } else {
        int64_t i = (int64_t)u;
        if (bits < 64 && (u >> (bits - 1)) & 1)
            i = (int64_t)(u | ~(((uint64_t)1 << bits) - 1));
        if (i == INT64_MIN)
            sb_printf(&b, "(%s)(-9223372036854775807LL - 1)", qt_ctype(t));
        else
            sb_printf(&b, "(%s)(%" PRId64 "LL)", qt_ctype(t), i);
    }
    return sb_take(&b);
}

static char *expr_str(Expr *e) {
    StrBuf b;
    sb_init(&b);
    emit_expr(&b, e);
    return sb_take(&b);
}

static char *conv_str(Conv c, Expr *e) {
    StrBuf b;
    sb_init(&b);
    emit_conv(&b, c, e);
    return sb_take(&b);
}

/* ---- statements -------------------------------------------------------------- */

static void emit_block(Emitter *E, Block *b);

/* What evaluating an expression may do besides computing its value:
 * FX_TMP, leave string temporaries above the mark; FX_ERR, raise a runtime
 * error. The statement end skips the release and the error check it does
 * not need (#166). Anything not known to be free of both has both. */
enum { FX_TMP = 1, FX_ERR = 2, FX_ALL = FX_TMP | FX_ERR };

static int expr_fx(Expr *e);

static int args_fx(Expr **args, int n) {
    int fx = 0;
    for (int i = 0; i < n; i++)
        fx |= args[i] ? expr_fx(args[i]) : FX_ALL;
    return fx;
}

/* Builtins that read only their numeric arguments and never raise an error
 * (SQR, LOG, EXP, CINT, CLNG, CSNG and CDBL can). */
static int bi_is_quiet(const Builtin *bi) {
    static const char *const names[] = {"SIN", "COS", "TAN", "ATN", "ABS", "SGN", "INT", "FIX", "_PI", NULL};
    for (int i = 0; names[i]; i++)
        if (!strcmp(bi->name, names[i]))
            return 1;
    return 0;
}

/* The place an element is read from or stored to: its subscripts. */
static int place_fx(Expr *e) {
    switch (e->kind) {
    case EX_VAR: return e->var && !e->fixlen ? 0 : FX_ALL;
    case EX_INDEX: return e->fixlen ? FX_ALL : FX_ERR | args_fx(e->args, e->nargs);
    case EX_FIELD:
        if (e->fixlen || e->qt == QT_STRING)
            return FX_ALL;
        return place_fx(e->a) | (e->nargs ? FX_ERR | args_fx(e->args, e->nargs) : 0);
    default: return FX_ALL;
    }
}

static int expr_fx(Expr *e) {
    if (e->qt == QT_STRING || e->qt == QT_UDT)
        return FX_ALL;
    switch (e->kind) {
    case EX_NUM: return 0;
    case EX_VAR:
        if (e->args || e->proc || e->bi)
            return FX_ALL;
        return place_fx(e);
    case EX_UNARY: return expr_fx(e->a);
    case EX_BINARY:
        if (e->a->qt == QT_STRING || e->op == OP_POW)
            return FX_ALL;
        return expr_fx(e->a) | expr_fx(e->b);
    case EX_CALL:
        if (e->proc || !e->bi || !bi_is_quiet(e->bi))
            return FX_ALL;
        return args_fx(e->args, e->nargs);
    case EX_INDEX:
    case EX_FIELD: return place_fx(e);
    default: return FX_ALL;
    }
}

/* ---- kept element addresses (docs/adr/1220-kept-element-addresses.md) --------- */

/* A SUB or FUNCTION that reads the same array element (same array, same
 * variables or constants as subscripts) in two or more statements keeps its
 * address in qbkpN. Bit N of qbkv says the address is current: a statement
 * that reads the element computes the address with its subscript checks first
 * when the bit is clear, and sets it when no error is pending. The bits are
 * cleared wherever the address can go stale: a store to a subscript variable,
 * any statement or condition that calls a SUB or FUNCTION or a builtin with
 * effects, any other statement (REDIM, ERASE, READ, SWAP, ...), and before
 * the error handler runs. Only statements whose sole possible error is error
 * 9 of a subscript read kept addresses, so computing them first raises the
 * same error at the same statement. */
#define KEPT_MAX 64

struct KeptElem {
    Expr *e; /* the first such element in the function */
    int uses;
};

/* Evaluating it changes nothing and raises no error but a subscript's
 * error 9: as expr_fx without FX_TMP, where FX_ERR comes only from
 * subscripts. */
static int place_pure(Expr *e);
static int expr_pure(Expr *e);

static int args_pure(Expr **args, int n) {
    for (int i = 0; i < n; i++)
        if (!args[i] || !expr_pure(args[i]))
            return 0;
    return 1;
}

static int place_pure(Expr *e) {
    switch (e->kind) {
    case EX_VAR: return e->var && !e->fixlen;
    case EX_INDEX: return !e->fixlen && args_pure(e->args, e->nargs);
    case EX_FIELD:
        if (e->fixlen || e->qt == QT_STRING)
            return 0;
        return place_pure(e->a) && args_pure(e->args, e->nargs);
    default: return 0;
    }
}

static int expr_pure(Expr *e) {
    if (!e || e->qt == QT_STRING || e->qt == QT_UDT)
        return 0;
    switch (e->kind) {
    case EX_NUM: return 1;
    case EX_VAR:
        if (e->args || e->proc || e->bi)
            return 0;
        return place_pure(e);
    case EX_UNARY: return expr_pure(e->a);
    case EX_BINARY:
        /* the right operand of _ANDALSO or _ORELSE may be skipped: an element
         * there may not have its address computed first (if i <= UBOUND(a)
         * _ANDALSO a(i) ...; conformance/andalso) */
        if (e->a->qt == QT_STRING || e->op == OP_POW || e->op == OP_ANDALSO || e->op == OP_ORELSE)
            return 0;
        return expr_pure(e->a) && expr_pure(e->b);
    case EX_CALL:
        if (e->proc || !e->bi || !bi_is_quiet(e->bi))
            return 0;
        return args_pure(e->args, e->nargs);
    case EX_INDEX:
    case EX_FIELD: return place_pure(e);
    default: return 0;
    }
}

/* A numeric assignment that changes nothing but its target */
static int assign_pure(Stmt *s) {
    Expr *t = s->target;
    return t->qt != QT_STRING && t->qt != QT_UDT && !t->fixlen && place_pure(t) && expr_pure(s->value);
}

/* A subscript the address can be kept for: an integer literal, or a
 * numeric variable that is not a parameter (a parameter may be another
 * name of a variable stored to under its own name). */
static int kept_subscript(Expr *x) {
    if (x->kind == EX_NUM)
        return x->is_int;
    if (x->kind != EX_VAR || x->args || x->proc || x->bi || !x->var)
        return 0;
    Var *v = x->var;
    return !v->fixlen && !v->ndims && v->kind != VK_PARAM && v->type != QT_STRING && v->type != QT_UDT;
}

static int kept_candidate(Expr *e) {
    if (e->kind != EX_INDEX || e->fixlen || !e->var || e->var->type == QT_STRING || e->nargs < 1 ||
        qt_is_bit(e->var->type))
        return 0;
    for (int i = 0; i < e->nargs; i++)
        if (!e->args[i] || !kept_subscript(e->args[i]))
            return 0;
    return 1;
}

static int same_element(Expr *a, Expr *b) {
    if (a->var != b->var || a->nargs != b->nargs)
        return 0;
    for (int i = 0; i < a->nargs; i++) {
        Expr *x = a->args[i], *y = b->args[i];
        if (x->kind != y->kind || (x->kind == EX_NUM ? x->ival != y->ival : x->var != y->var))
            return 0;
    }
    return 1;
}

static int kept_find(Emitter *E, Expr *e) {
    if (!kept_candidate(e))
        return -1;
    for (int k = 0; k < E->nkept; k++)
        if (same_element(E->kept[k].e, e))
            return k;
    return -1;
}

static void kept_count(Emitter *E, Expr *e) {
    if (!e)
        return;
    switch (e->kind) {
    case EX_UNARY: kept_count(E, e->a); return;
    case EX_BINARY:
        kept_count(E, e->a);
        kept_count(E, e->b);
        return;
    case EX_CALL:
        for (int i = 0; i < e->nargs; i++)
            kept_count(E, e->args[i]);
        return;
    case EX_FIELD:
        kept_count(E, e->a);
        for (int i = 0; i < e->nargs; i++)
            kept_count(E, e->args[i]);
        return;
    case EX_INDEX: {
        if (!kept_candidate(e))
            return;
        int k = kept_find(E, e);
        if (k < 0) {
            E->kept = xrealloc(E->kept, (size_t)(E->nkept + 1) * sizeof *E->kept);
            k = E->nkept++;
            E->kept[k].e = e;
            E->kept[k].uses = 0;
        }
        E->kept[k].uses++;
        return;
    }
    default: return;
    }
}

/* The places that read kept addresses: a pure numeric assignment to a
 * variable or a TYPE element (an array element target keeps qb64pe's order,
 * offset, pending-error test, value), the first condition of an IF, a DO or
 * LOOP condition, a FOR's start, limit and step, a numeric SELECT CASE
 * selector. */
static int assign_reads_kept(Stmt *s) {
    return assign_pure(s) && s->target->kind != EX_INDEX;
}

static int for_pure(Stmt *s) {
    return expr_pure(s->start) && expr_pure(s->limit) && (!s->step || expr_pure(s->step));
}

static void kept_scan(Emitter *E, Block *b) {
    for (int i = 0; i < b->n; i++) {
        Stmt *s = b->v[i];
        switch (s->kind) {
        case ST_ASSIGN:
            if (assign_reads_kept(s)) {
                kept_count(E, s->target);
                kept_count(E, s->value);
            }
            break;
        case ST_IF:
            if (expr_pure(s->conds[0]))
                kept_count(E, s->conds[0]);
            for (int j = 0; j < s->nconds; j++)
                kept_scan(E, &s->blocks[j]);
            if (s->else_block)
                kept_scan(E, s->else_block);
            break;
        case ST_FOR:
            if (for_pure(s)) {
                kept_count(E, s->start);
                kept_count(E, s->limit);
                kept_count(E, s->step);
            }
            kept_scan(E, s->body);
            break;
        case ST_DO:
            if (s->cond_pos && expr_pure(s->cond))
                kept_count(E, s->cond);
            kept_scan(E, s->body);
            break;
        case ST_SELECT:
            if (s->sel_var->type != QT_STRING && expr_pure(s->sel))
                kept_count(E, s->sel);
            for (int j = 0; j < s->ncases; j++)
                kept_scan(E, &s->cases[j].body);
            break;
        default: break;
        }
    }
}

/* The elements of a SUB or FUNCTION read in two or more statements, at most
 * KEPT_MAX of them; the module-level code keeps none (an ON ERROR handler
 * re-enters it). */
static void kept_setup(Emitter *E, Block *body) {
    kept_scan(E, body);
    int n = 0;
    for (int k = 0; k < E->nkept && n < KEPT_MAX; k++)
        if (E->kept[k].uses >= 2)
            E->kept[n++] = E->kept[k];
    E->nkept = n;
    if (!n)
        return;
    StrBuf d;
    sb_init(&d);
    add_decl(E, "uint64_t qbkv = 0;");
    for (int k = 0; k < n; k++) {
        Var *a = E->kept[k].e->var;
        sb_printf(&d, "%s *qbkp%d = 0;", ctype_of(a->type, a->udt), k);
        char *t = sb_take(&d);
        add_decl(E, t);
        free(t);
    }
}

static int kept_use(StrBuf *b, Expr *e) {
    if (!cur_E || !cur_E->kept_on)
        return 0;
    int k = kept_find(cur_E, e);
    if (k < 0)
        return 0;
    cur_E->kept_used |= (uint64_t)1 << k;
    sb_printf(b, "(*qbkp%d)", k);
    return 1;
}

/* Start writing a statement, which reads kept addresses when it is pure: its
 * C text is built between kept_begin and kept_validate. */
static void kept_begin(Emitter *E, int pure) {
    E->kept_on = pure && E->nkept > 0;
    E->kept_used = 0;
}

/* The address of each kept element the statement reads, with its checks,
 * where it is not current; then the statement's own text. */
static void kept_validate(Emitter *E) {
    E->kept_on = 0;
    for (int k = 0; k < E->nkept; k++) {
        if (!(E->kept_used & ((uint64_t)1 << k)))
            continue;
        StrBuf b;
        sb_init(&b);
        emit_index(&b, E->kept[k].e);
        char *t = sb_take(&b);
        ex_line(E, "if (!(qbkv & 0x%" PRIx64 "ULL)) { qbkp%d = &%s; if (!" RT("new_error") ") qbkv |= 0x%" PRIx64 "ULL; }",
                (uint64_t)1 << k, k, t, (uint64_t)1 << k);
        free(t);
    }
    E->kept_used = 0;
}

static void kept_clear(Emitter *E) {
    if (E->nkept)
        ex_line(E, "qbkv = 0;");
}

/* After a store to v: the elements with v as a subscript */
static void kept_stored(Emitter *E, Expr *target) {
    if (!E->nkept)
        return;
    if (target->kind != EX_VAR || !target->var) {
        if (target->kind != EX_FIELD && target->kind != EX_INDEX)
            kept_clear(E);
        return;
    }
    Var *v = target->var;
    if (v->kind == VK_PARAM) {
        kept_clear(E);
        return;
    }
    uint64_t m = 0;
    for (int k = 0; k < E->nkept; k++) {
        Expr *e = E->kept[k].e;
        for (int i = 0; i < e->nargs; i++)
            if (e->args[i]->kind == EX_VAR && e->args[i]->var == v)
                m |= (uint64_t)1 << k;
    }
    if (m)
        ex_line(E, "qbkv &= ~0x%" PRIx64 "ULL;", m);
}

/* A condition that may change what a kept address depends on: the bits are
 * cleared each time before it is evaluated. */
static char *kept_cond_text(Expr *c, char *v) {
    if (!cur_E || !cur_E->nkept || expr_pure(c))
        return v;
    StrBuf b;
    sb_init(&b);
    sb_printf(&b, "(qbkv = 0, %s)", v);
    free(v);
    return sb_take(&b);
}

/* The error check in front of a call of qbrt_check, which can run the
 * handler: "if (pending) qbrt_check(...)" with the bits cleared first. */
static void emit_error_check(Emitter *E, const char *l, const char *after) {
    /* qb64pe: evnt() sets r after RESUME (retry), and the statement's
     * do{...}while(r) runs again; at a label r is cleared, so it goes on */
    char retry[64] = "";
    if (E->retry && E->retry_id) {
        snprintf(retry, sizeof retry, " if (" RT("retried") "()) goto retry%d;", E->retry_id);
        E->retry_used = 1;
    } else if (E->retry) {
        snprintf(retry, sizeof retry, " " RT("retry") " = 0;");
    }
    if (E->nkept)
        ex_line(E, "if (" RT("new_error") ") { qbkv = 0; " RT("check") "(%s);%s%s }", l, retry, after);
    else if (*after || *retry)
        ex_line(E, "if (" RT("new_error") ") { " RT("check") "(%s);%s%s }", l, retry, after);
    else
        ex_line(E, "if (" RT("new_error") ") " RT("check") "(%s);", l);
}

/* A condition that may have run the handler (cond_wrap wrote a check, fx
 * after full_checks): RESUME (retry) jumps to label retryN, before it. */
static void emit_cond_retry(Emitter *E, int fx, int id) {
    if (!E->retry || !(fx || E->full_checks))
        return;
    ex_line(E, "if (" RT("retried") "()) goto retry%d;", id);
    if (id == E->retry_id)
        E->retry_used = 1;
}

/* A label "nameN:;" written one level out, as emit_label does */
static void emit_c_label(Emitter *E, const char *name, int n) {
    E->indent--;
    ex_line(E, "%s%d:;", name, n);
    E->indent++;
}

/* End of a statement: free its temporaries, handle a pending error; fx says
 * which of the two the statement can need. */
static void stmt_end_fx(Emitter *E, int loc, int fx) {
    if (E->full_checks)
        fx = FX_ALL;
    if (fx & FX_TMP)
        ex_line(E, RT("tmp_free_to") "(qbm);");
    if (fx & FX_ERR) {
        char *l = loc_args(loc);
        emit_error_check(E, l, "");
        free(l);
    }
}

static void stmt_end(Emitter *E, int loc) {
    stmt_end_fx(E, loc, FX_ALL);
}

/* A condition: v is the C text of its truth value ("x != 0", or a
 * comparison). */
static char *cond_wrap(const char *v, int fx, int loc) {
    StrBuf b;
    sb_init(&b);
    if (cur_E && cur_E->full_checks)
        fx = FX_ALL;
    if (!fx) {
        sb_printf(&b, "(%s)", v);
        return sb_take(&b);
    }
    char *l = loc_args(loc);
    int kept = cur_E && cur_E->nkept;
    if (fx & FX_TMP)
        sb_printf(&b, "%s(qbm, %s, %s%s)", kept ? RT("cond_kept") : RT("cond"), v, kept ? "&qbkv, " : "", l);
    else
        sb_printf(&b, "%s(%s, %s%s)", kept ? RT("cond_err_kept") : RT("cond_err"), v, kept ? "&qbkv, " : "", l);
    free(l);
    return sb_take(&b);
}

/* A condition's truth value, or with neg its negation, written as !(x) and not
 * (x) == 0, which clang's -Wparentheses-equality flags inside the parentheses
 * cond_wrap adds. */
static char *cond_str_neg(Expr *c, int loc, int neg) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, neg ? "!(" : "(");
    emit_expr(&b, c);
    sb_puts(&b, neg ? ")" : ") != 0");
    char *v = kept_cond_text(c, sb_take(&b));
    char *r = cond_wrap(v, expr_fx(c), loc);
    free(v);
    return r;
}

static char *cond_str(Expr *c, int loc) {
    return cond_str_neg(c, loc, 0);
}

/* ELSEIF: qb64pe tests it without handling a pending error. A true ELSEIF
 * handles it at its own line before its block runs (its evnt() call opens
 * the block); a false one leaves it to the next ELSEIF, or to the next
 * statement at that statement's line (conformance/elseif_err). */
static char *elseif_cond_str(Expr *c) {
    StrBuf b;
    sb_init(&b);
    int tmp = (expr_fx(c) & FX_TMP) || cur_E->full_checks;
    sb_puts(&b, tmp ? RT("cond_free") "(qbm, (" : "((");
    emit_expr(&b, c);
    sb_puts(&b, ") != 0)");
    return kept_cond_text(c, sb_take(&b));
}

/* A function whose ELSEIF can raise an error leaves it pending into the next
 * statement, so there every statement checks. ON ... GOTO or GOSUB leaves an
 * error of its selector pending only up to the label, so its labels check
 * (conformance/on_goto_err). */
static int block_defers_error(Block *b) {
    for (int i = 0; i < b->n; i++) {
        Stmt *s = b->v[i];
        switch (s->kind) {
        case ST_IF:
            for (int j = 0; j < s->nconds; j++)
                if ((j && (expr_fx(s->conds[j]) & FX_ERR)) || block_defers_error(&s->blocks[j]))
                    return 1;
            if (s->else_block && block_defers_error(s->else_block))
                return 1;
            break;
        case ST_ON:
            if (expr_fx(s->value) & FX_ERR)
                for (int j = 0; j < s->ntargets; j++)
                    s->targets[j]->lab->err_target = 1;
            break;
        case ST_FOR:
        case ST_DO:
            if (block_defers_error(s->body))
                return 1;
            break;
        case ST_SELECT:
            for (int j = 0; j < s->ncases; j++)
                if (block_defers_error(&s->cases[j].body))
                    return 1;
            break;
        default: break;
        }
    }
    return 0;
}

/* The USING part of PRINT [#n,] [items] USING: the format, then each value
 * while no error is pending, then the text in one write (xprint and
 * xfileprint; runtime/core/qbrt_using.c). fno is the file number's C text,
 * NULL for the console. */
static void emit_using(Emitter *E, Stmt *s, const char *fno) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, "if (!" RT("new_error") ") { " RT("using") " qbu; " RT("using_begin") "(&qbu, ");
    emit_expr(&b, s->ufmt);
    sb_puts(&b, ");");
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
    for (int i = s->ufirst; i < s->nitems; i++) {
        Expr *x = s->items[i].e;
        sb_init(&b);
        sb_puts(&b, "    if (!" RT("new_error") ") ");
        switch (x->qt) {
        case QT_STRING: sb_puts(&b, RT("using_str") "(&qbu, "); break;
        case QT_SINGLE: sb_puts(&b, RT("using_single") "(&qbu, (float)("); break;
        case QT_DOUBLE: sb_puts(&b, RT("using_double") "(&qbu, (double)("); break;
        case QT_FLOAT: sb_puts(&b, RT("using_float") "(&qbu, (long double)("); break;
        case QT_UINT64:
        case QT_UOFFSET: sb_puts(&b, RT("using_u64") "(&qbu, (uint64_t)("); break;
        /* the C value as it is, as qb64pe's print_using_integer64 takes it: a literal keeps
         * digits wider than its suffix (literal_narrow_suffix) */
        default: sb_puts(&b, RT("using_i64") "(&qbu, (int64_t)("); break;
        }
        emit_expr(&b, x);
        sb_puts(&b, x->qt == QT_STRING ? ");" : "));");
        t = sb_take(&b);
        ex_line(E, "%s", t);
        free(t);
    }
    int nl = s->items[s->nitems - 1].sep == 0;
    if (fno)
        ex_line(E, "    " RT("using_file_print") "(&qbu, %s, %d); }", fno, nl);
    else
        ex_line(E, "    " RT("using_print") "(&qbu, %d); }", nl);
}

static void emit_print(Emitter *E, Stmt *s) {
    int newline = 1;
    int n = s->ufmt ? s->ufirst : s->nitems;
    for (int i = 0; i < n; i++) {
        PrintItem *it = &s->items[i];
        if (it->e) {
            StrBuf b;
            sb_init(&b);
            if (it->e->qt == QT_STRING) {
                sb_puts(&b, RT("print") "(");
                emit_expr(&b, it->e);
            } else {
                sb_puts(&b, RT("print_num") "(");
                ex_str_of(&b, it->e);
            }
            sb_puts(&b, ");");
            char *t = sb_take(&b);
            ex_line(E, "%s", t);
            free(t);
        }
        if (it->sep == ',')
            ex_line(E, RT("print_tab") "();");
        newline = it->sep == 0;
    }
    if (s->ufmt)
        emit_using(E, s, NULL);
    else if (newline)
        ex_line(E, RT("print_newline") "();");
}

/* PRINT #n: the file number is evaluated once into a temporary (tmp_fileno), TAB and SPC count
 * in the file until the statement ends (tab_fileno, tab_spc_cr_size), and sub_file_print(n,
 * text, extraspace, tab, newline) runs per item (conformance/file_number_once) */
static void emit_file_print(Emitter *E, Stmt *s) {
    StrBuf fb;
    sb_init(&fb);
    ex_as(&fb, s->a, 'L');
    char *fx = sb_take(&fb);
    ex_line(E, "{ int32_t pfile = " RT("file_ctx_begin") "(%s);", fx);
    free(fx);
    char *fno = xstrdup("pfile");
    if (s->nitems == 0)
        ex_line(E, RT("file_print") "(%s, " RT("str_lit") "(\"\", 0), 0, 0, 1);", fno);
    int n = s->ufmt ? s->ufirst : s->nitems;
    for (int i = 0; i < n; i++) {
        PrintItem *it = &s->items[i];
        int last = !s->ufmt && i == s->nitems - 1;
        int tab = it->sep == ',';
        int nl = last && it->sep == 0;
        StrBuf b;
        sb_init(&b);
        sb_printf(&b, RT("file_print") "(%s, ", fno);
        int extra = 0;
        if (!it->e) {
            sb_puts(&b, RT("str_lit") "(\"\", 0)");
        } else if (it->e->qt == QT_STRING) {
            emit_expr(&b, it->e);
        } else {
            ex_str_of(&b, it->e);
            extra = 1;
        }
        sb_printf(&b, ", %d, %d, %d);", extra, tab, nl);
        char *t = sb_take(&b);
        ex_line(E, "%s", t);
        free(t);
    }
    if (s->ufmt)
        emit_using(E, s, fno);
    ex_line(E, RT("file_ctx_end") "(); }");
    free(fno);
}

/* qb64pe's FOR temporaries: one size up, signed (an _UNSIGNED LONG counter
 * runs in int64, _UNSIGNED _INTEGER64 too). */
static const char *for_temp_ctype(QType t) {
    if (qt_is_int(t)) {
        int bits = qt_bits(t);
        return bits == 8 ? "int16_t" : bits == 16 ? "int32_t" : "int64_t";
    }
    return t == QT_SINGLE ? "double" : "long double";
}

static void add_decl(Emitter *E, const char *text) {
    if (!E->proc)
        sb_puts(E->decls, "static ");
    else
        sb_puts(E->decls, "    ");
    sb_puts(E->decls, text);
    sb_putc(E->decls, '\n');
}

/* FOR, laid out as qb64pe lays it out: the counter is stored from a wider
 * temporary, the step is added to the counter's current value, and the
 * exit test compares the temporary with the limit. */
static void emit_for(Emitter *E, Stmt *s) {
    QType vt = s->var->qt;
    const char *tt = for_temp_ctype(vt);
    int u = s->uid;
    int int_temp = qt_is_int(vt);
    {
        StrBuf d;
        sb_init(&d);
        sb_printf(&d, "%s for_value%d, for_limit%d, for_step%d;", tt, u, u, u);
        char *t = sb_take(&d);
        add_decl(E, t);
        free(t);
        sb_printf(&d, "int for_neg%d;", u);
        t = sb_take(&d);
        add_decl(E, t);
        free(t);
    }
    StrBuf vb;
    sb_init(&vb);
    ex_lvalue(&vb, s->var);
    char *v = sb_take(&vb);
    int pure = for_pure(s);
    if (pure)
        kept_begin(E, 1);
    else
        kept_clear(E);
    char *start = conv_str(int_temp && qt_is_float(s->start->qt) ? CV_QBR : CV_NONE, s->start);
    char *limit = conv_str(int_temp && qt_is_float(s->limit->qt) ? CV_QBR : CV_NONE, s->limit);
    char *step = s->step ? conv_str(int_temp && qt_is_float(s->step->qt) ? CV_QBR : CV_NONE, s->step)
                         : xstrdup("1");
    if (pure)
        kept_validate(E);
    ex_line(E, "for_value%d = %s;", u, start);
    ex_line(E, "for_limit%d = %s;", u, limit);
    ex_line(E, "for_step%d = %s;", u, step);
    ex_line(E, "for_neg%d = for_step%d < 0;", u, u);
    /* qb64pe: an error in the start, limit or step goes into the body
     * without storing the counter or testing it (fornext_error), so RESUME
     * NEXT runs the body (conformance/stmt_end_errors) */
    int fx = E->full_checks ? FX_ALL
                            : place_fx(s->var) | expr_fx(s->start) | expr_fx(s->limit) |
                                  (s->step ? expr_fx(s->step) : 0);
    if (fx & FX_TMP)
        ex_line(E, RT("tmp_free_to") "(qbm);");
    if (fx & FX_ERR) {
        char *l = loc_args(s->line);
        char after[48];
        snprintf(after, sizeof after, " goto for_body%d;", u);
        emit_error_check(E, l, after);
        free(l);
    }
    ex_line(E, "goto for_entry%d;", u);
    ex_line(E, "for (;;) {");
    E->indent++;
    emit_watchdog(E);
    ex_line(E, "for_value%d = for_step%d + (%s);", u, u, v);
    E->indent--;
    ex_line(E, "for_entry%d:", u);
    E->indent++;
    ex_line(E, "%s = for_value%d;", v, u);
    kept_stored(E, s->var);
    ex_line(E, "if (for_neg%d) {", u);
    ex_line(E, "    if (for_value%d < for_limit%d) break;", u, u);
    ex_line(E, "} else {");
    ex_line(E, "    if (for_value%d > for_limit%d) break;", u, u);
    ex_line(E, "}");
    if (fx & FX_ERR) {
        E->indent--;
        ex_line(E, "for_body%d:;", u);
        E->indent++;
    }
    emit_block(E, s->body);
    if (s->continue_used)
        ex_line(E, "loop_cont%d:;", u);
    E->indent--;
    ex_line(E, "}");
    if (s->exit_used)
        ex_line(E, "loop_exit%d:;", u);
    free(v);
    free(start);
    free(limit);
    free(step);
}

/* qb64pe tests a DO/WHILE condition as "cond || is_error_pending()" and a LOOP
 * condition as "cond && !is_error_pending()" (UNTIL negating cond), so an
 * error in the condition enters the body at the top and leaves the loop at
 * the bottom (conformance/loop_cond_err). qbrt_cond reports true on an error,
 * so the top tests whether to go on and the bottom whether to leave. */
static void emit_do(Emitter *E, Stmt *s) {
    ex_line(E, "for (;;) {");
    E->indent++;
    if (s->cond_pos == 1) {
        kept_begin(E, expr_pure(s->cond));
        char *c = cond_str_neg(s->cond, s->line, s->until);
        kept_validate(E);
        ex_line(E, "if (!%s) break;", c);
        free(c);
        /* RESUME (retry): qb64pe's S_n is before the loop */
        emit_cond_retry(E, expr_fx(s->cond), E->retry_id);
    }
    emit_block(E, s->body);
    if (s->continue_used)
        ex_line(E, "loop_cont%d:;", s->uid);
    if (s->cond_pos == 2) {
        /* RESUME (retry) tests the condition again: qb64pe's S_n is at the end of the body */
        int again = E->retry && (expr_fx(s->cond) || E->full_checks) ? ++E->nretry : 0;
        if (again)
            emit_c_label(E, "retry", again);
        /* an error in it is reported at the LOOP line (conformance/stmt_end_errors) */
        kept_begin(E, expr_pure(s->cond));
        char *c = cond_str_neg(s->cond, s->loop_line, !s->until);
        kept_validate(E);
        if (again)
            ex_line(E, "if (%s) { if (" RT("retried") "()) goto retry%d; break; }", c, again);
        else
            ex_line(E, "if (%s) break;", c);
        free(c);
    }
    emit_watchdog(E);
    E->indent--;
    ex_line(E, "}");
    if (s->exit_used)
        ex_line(E, "loop_exit%d:;", s->uid);
}

static void emit_select_copy(Emitter *E, Stmt *s);

static void emit_select(Emitter *E, Stmt *s) {
    /* With RESUME (retry) each CASE is its own test, as in qb64pe, so that a
     * retry label sits in front of it; a matched CASE jumps to sel_endN.
     * SELECT EVERYCASE tests every CASE; with a CASE ELSE, one whose block
     * ran sets qbecN, and CASE ELSE runs while it is 0 (qb64pe's sc_N_var). */
    int every = s->mode == 1, every_else = 0;
    int flat = E->retry || every, sel_end = 0;
    for (int i = 0; every && i < s->ncases; i++)
        if (s->cases[i].nitems == 0)
            every_else = 1;
    if (every_else) {
        char d[48];
        snprintf(d, sizeof d, "int32_t qbec%d;", s->uid);
        add_decl(E, d);
        ex_line(E, "qbec%d = 0;", s->uid);
    }
    Var *v = s->sel_var;
    if (v != s->sel->var) /* a variable is compared in place */
        emit_select_copy(E, s);
    if (s->body)
        emit_block(E, s->body);
    int first = 1;
    for (int i = 0; i < s->ncases; i++) {
        CaseClause *c = &s->cases[i];
        if (flat && !first) {
            if (every) {
                if (every_else)
                    ex_line(E, "    qbec%d = -1;", s->uid);
            } else {
                if (!sel_end)
                    sel_end = ++E->nretry;
                ex_line(E, "    goto sel_end%d;", sel_end);
            }
            ex_line(E, "}");
        }
        if (c->nitems == 0) {
            if (every) {
                ex_line(E, "if (!qbec%d) {", s->uid);
            } else if (first || flat) {
                ex_line(E, "{");
            } else {
                ex_line(E, "} else {");
            }
        } else {
            StrBuf cb;
            sb_init(&cb);
            int fx = 0;
            int items_pure = 1;
            for (int j = 0; j < c->nitems; j++)
                items_pure = items_pure && expr_pure(c->items[j].c1) && (!c->items[j].c2 || expr_pure(c->items[j].c2));
            if (!items_pure && E->nkept)
                sb_puts(&cb, "(qbkv = 0, ");
            for (int j = 0; j < c->nitems; j++) {
                CaseItem *it = &c->items[j];
                if (j)
                    sb_puts(&cb, " || ");
                sb_putc(&cb, '(');
                emit_expr(&cb, it->c1);
                fx |= expr_fx(it->c1);
                if (it->c2) {
                    sb_puts(&cb, " && ");
                    emit_expr(&cb, it->c2);
                    fx |= expr_fx(it->c2);
                }
                sb_putc(&cb, ')');
            }
            if (!items_pure && E->nkept)
                sb_putc(&cb, ')');
            char *conds = sb_take(&cb);
            char *w = cond_wrap(conds, fx, c->line);
            int again = flat && (fx || E->full_checks) ? ++E->nretry : 0;
            if (again)
                emit_c_label(E, "retry", again);
            ex_line(E, "%sif (%s) {", first || flat ? "" : "} else ", w);
            if (again)
                ex_line(E, "    if (" RT("retried") "()) goto retry%d;", again);
            free(w);
            free(conds);
        }
        first = 0;
        E->indent++;
        emit_block(E, &c->body);
        E->indent--;
    }
    if (!first)
        ex_line(E, "}");
    if (sel_end)
        emit_c_label(E, "sel_end", sel_end);
}

/* The selector stored into its temporary */
static void emit_select_copy(Emitter *E, Stmt *s) {
    StrBuf b;
    sb_init(&b);
    Var *v = s->sel_var;
    int pure = v->type != QT_STRING && expr_pure(s->sel);
    if (pure)
        kept_begin(E, 1);
    else
        kept_clear(E);
    if (v->type == QT_STRING) {
        sb_printf(&b, RT("str_set") "(%s, ", v->cname);
        emit_expr(&b, s->sel);
        sb_puts(&b, ");");
    } else {
        sb_printf(&b, "%s = ", v->cname);
        /* a constant that does not fit wraps (SELECT CASE 5000000000&); the cast keeps
         * -Woverflow quiet, as for a constant store */
        if (qt_is_int(v->type) && ((s->sel->kind == EX_NUM && s->sel->is_int) ||
                                   (s->conv_value == CV_NONE && is_int_ct(s->sel) && !has_var(s->sel))))
            sb_printf(&b, "(%s)", qt_ctype(v->type));
        emit_conv(&b, s->conv_value, s->sel);
        sb_putc(&b, ';');
    }
    if (pure)
        kept_validate(E);
    char *t = sb_take(&b);
    ex_line(E, "%s", t);
    free(t);
    stmt_end_fx(E, s->line, v->type == QT_STRING ? FX_ALL : expr_fx(s->sel));
}

static void emit_label(Emitter *E, Label *l) {
    l->emitted = 1;
    E->indent--;
    ex_line(E, "LBL_%s:;", l->name);
    E->indent++;
}

/* RETURN: pop the return point and jump to its label, as libqb's generated
 * switch does (conformance/gosub_errors.bas): a point that belongs to
 * another function, or an empty stack, is error 3. RETURN label discards
 * the point and jumps to the label; on an empty stack it raises error 3 and
 * still jumps, leaving the stack empty (ADR-1087). */
static void emit_return(Emitter *E, Stmt *s) {
    ex_line(E, "{");
    E->indent++;
    ex_line(E, "uint32_t rp;");
    if (s->lab) {
        ex_line(E, "if (!" RT("gosub_pop") "(&rp)) " RT("error") "(3);");
        ex_line(E, "goto LBL_%s;", s->lab->name);
        E->indent--;
        ex_line(E, "}");
        return;
    } else {
        ex_line(E, "if (" RT("gosub_pop") "(&rp)) {");
        ex_line(E, "    switch (rp) {");
        for (int i = 0; i < E->prog->ngosubs; i++) {
            Stmt *g = E->prog->gosubs[i];
            if (g->proc == E->proc)
                ex_line(E, "    case %d: goto RET_%d;", g->uid, g->uid);
        }
        ex_line(E, "    default: break;");
        ex_line(E, "    }");
        ex_line(E, "}");
    }
    ex_line(E, RT("error") "(3);");
    E->indent--;
    ex_line(E, "}");
}

/* ON value GOTO/GOSUB: the selector is converted as qb64pe does (a float
 * through qbr_float_to_long, an integer by plain C conversion to int32); 1..n
 * jumps or calls, any other value falls through, and a negative one is error
 * 5 (conformance/on_goto.bas, on_gosub.bas). */
static void emit_on(Emitter *E, Stmt *s) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, "int32_t sel = ");
    if (qt_is_float(s->value->qt)) {
        emit_conv(&b, CV_QBR_F2L, s->value);
    } else {
        sb_puts(&b, "(int32_t)(");
        emit_expr(&b, s->value);
        sb_putc(&b, ')');
    }
    sb_putc(&b, ';');
    char *t = sb_take(&b);
    ex_line(E, "{");
    E->indent++;
    ex_line(E, "%s", t);
    free(t);
    int skip = s->mode && E->has_return;
    for (int i = 0; !s->mode && i < s->ntargets; i++) {
        if (s->targets[i]->lab->emitted) {
            emit_watchdog(E);
            break;
        }
    }
    for (int i = 0; i < s->ntargets; i++) {
        Stmt *g = s->targets[i];
        ex_line(E, "if (sel == %d) {", i + 1);
        E->indent++;
        if (s->mode)
            ex_line(E, RT("gosub_push") "(%d);", g->uid);
        ex_line(E, "goto LBL_%s;", g->lab->name);
        if (skip) {
            E->indent--;
            ex_line(E, "RET_%d:;", g->uid);
            E->indent++;
            ex_line(E, "goto on_end%d;", s->targets[0]->uid);
        }
        E->indent--;
        ex_line(E, "}");
    }
    ex_line(E, "if (sel < 0) " RT("error") "(5);");
    if (skip)
        ex_line(E, "on_end%d:;", s->targets[0]->uid);
    E->indent--;
    ex_line(E, "}");
}

/* An implicit array under $DYNAMIC is allocated by a DIM of 0 TO 10 in front
 * of the statement that first uses it (conformance/arr_implicit_dynamic). */
static void emit_implicit_dims(Emitter *E, Stmt *s) {
    for (int i = 0; i < s->nimplicit; i++) {
        Var *a = s->implicit[i];
        StrBuf b;
        sb_init(&b);
        sb_puts(&b, RT("arr_dim") "(");
        ex_array(&b, a);
        sb_puts(&b, ", 0, ");
        emit_bounds(&b, a->bounds, a->ndims);
        sb_puts(&b, ");");
        char *t = sb_take(&b);
        ex_line(E, "%s", t);
        free(t);
    }
}

static void emit_stmt_inner(Emitter *E, Stmt *s);

/* Statements that change no variable and no array but what they store to,
 * call nothing, and keep or clear the kept addresses themselves */
static int stmt_keeps(Stmt *s) {
    switch (s->kind) {
    case ST_ASSIGN: return assign_pure(s);
    case ST_DIM: /* clears after it, when it allocates anything */
    case ST_IF:
    case ST_FOR:
    case ST_DO:
    case ST_SELECT:
    case ST_LABEL:
    case ST_GOTO:
    case ST_EXIT:
    case ST_CONST:
    case ST_SHARED:
    case ST_TYPE: return 1;
    default: return 0;
    }
}

static void emit_stmt(Emitter *E, Stmt *s) {
    if (s->nimplicit || !stmt_keeps(s))
        kept_clear(E);
    emit_implicit_dims(E, s);
    if (!E->retry) {
        emit_stmt_inner(E, s);
        return;
    }
    /* RESUME (retry) runs the statement again from label retryN, written
     * in front of it only if one of its checks jumps there. A label is not
     * run again: qb64pe clears r after the evnt() at a label. */
    int saved_id = E->retry_id, saved_used = E->retry_used;
    StrBuf *outer = E->body;
    StrBuf inner;
    sb_init(&inner);
    E->body = &inner;
    E->retry_id = s->kind == ST_LABEL ? 0 : ++E->nretry;
    E->retry_used = 0;
    emit_stmt_inner(E, s);
    E->body = outer;
    if (E->retry_used)
        emit_c_label(E, "retry", E->retry_id);
    char *t = sb_take(&inner);
    sb_puts(outer, t);
    free(t);
    E->retry_id = saved_id;
    E->retry_used = saved_used;
}

/* element = value where the value calls a FUNCTION, which can REDIM the array: the subscripts, then the
 * value if no error is pending, then the address of the element as the array is now. qb64pe stores
 * through the address that it took first or last (conformance/elem_ref_num); a subscript that is
 * now outside the array is error 9 here and writes behind its memory there. */
static void emit_store_late(Emitter *E, Stmt *s, const char *v) {
    Expr *t = s->target;
    int mark = n_held;
    StrBuf b;
    ex_line(E, "{");
    E->indent++;
    sb_init(&b);
    hold_subs(&b, t);
    hold_line(E, &b);
    ex_line(E, "if (!" RT("new_error") ") {");
    E->indent++;
    ex_line(E, "%s qbv = %s;", t->qt == QT_STRING ? RT("str") " *" : qt_is_bit(t->qt) ? "int64_t" : qt_ctype(t->qt), v);
    sb_puts(&b, "if (");
    for (int d = 0; d < t->nargs; d++) {
        sb_printf(&b, "%s" RT("arr_has") "(%s, ", d ? " && " : "", t->args[d]->subtmp);
        ex_array(&b, t->var);
        sb_printf(&b, "->n[%d])", d);
    }
    sb_puts(&b, ") { int64_t qbi = ");
    emit_offset(&b, t);
    sb_puts(&b, "; ");
    if (qt_is_bit(t->qt)) {
        bit_elem_store(&b, t->var, "qbv");
    } else if (t->qt == QT_STRING) {
        sb_puts(&b, t->fixlen ? RT("fixstr_set") "(" : RT("str_set") "(");
        emit_element(&b, t->var, "qbi");
        if (t->fixlen)
            sb_printf(&b, ", %d", t->fixlen);
        sb_puts(&b, ", qbv);");
    } else {
        emit_element(&b, t->var, "qbi");
        sb_puts(&b, " = qbv;");
    }
    sb_puts(&b, " }");
    char *h = sb_take(&b);
    ex_line(E, "%s", h);
    free(h);
    E->indent--;
    ex_line(E, "}");
    E->indent--;
    ex_line(E, "}");
    hold_close(mark);
}

static void emit_stmt_inner(Emitter *E, Stmt *s) {
    switch (s->kind) {
    case ST_ON:
        emit_on(E, s);
        stmt_end(E, s->line);
        return;
    case ST_DIM:
        if (emit_dim(E, s)) {
            kept_clear(E);
            stmt_end(E, s->line);
        }
        return;
    case ST_CONST:
    case ST_SHARED:
    case ST_TYPE:
        return;
    case ST_PRINT:
        pin_strs = s->ufmt && stmt_calls(s);
        if (s->a)
            emit_file_print(E, s);
        else
            emit_print(E, s);
        pin_strs = 0;
        stmt_end(E, s->line);
        return;
    case ST_ASSIGN: {
        if (s->target->qt == QT_UDT && !s->target->udt->builtin && (has_effect(s->value) || has_effect(s->target))) {
            emit_udt_parts(E, s->target->udt, s->target, s->value);
            stmt_end_fx(E, s->line, FX_ALL);
            return;
        }
        kept_begin(E, assign_reads_kept(s));
        char *v = conv_str(s->conv_value, s->value);
        int afx = s->target->qt == QT_STRING || s->target->qt == QT_UDT
                      ? FX_ALL
                      : place_fx(s->target) | expr_fx(s->value);
        /* a constant that does not fit the target wraps (d~%% = 256 is 0); the
         * explicit cast keeps the C compiler's -Woverflow quiet about it (also
         * for a constant argument of a function such as FIX) */
        int wrap_const = qt_is_int(s->target->qt) &&
                         ((s->value->kind == EX_NUM && s->value->is_int) ||
                          (s->conv_value == CV_NONE && is_int_ct(s->value) && !has_var(s->value)));
        if (s->target->qt == QT_UDT || s->target->kind == EX_FIELD) {
            /* qb64pe stores a TYPE value or element even after a failed
             * subscript check, into element 0 (conformance/type_oob) */
            StrBuf tb;
            sb_init(&tb);
            emit_lvalue(&tb, s->target);
            char *t = sb_take(&tb);
            kept_validate(E);
            /* qb64pe's store is "element = value" (C++17: the value first) or
             * qbs_set(element, value) (g++: right to left): the value is
             * evaluated before the element's subscripts (conformance/eval_order_assign) */
            if (!addr_is_fixed(s->target) && !is_fixed(s->value) && (has_effect(s->value) || has_effect(s->target))) {
                /* a whole value here is a _MEM: those of the program's TYPEs are copied in parts, above */
                const char *vt = s->target->qt == QT_STRING ? RT("str") " *"
                               : s->target->qt == QT_UDT    ? s->target->udt->cname
                                                            : qt_ctype(s->target->qt);
                if (is_elem_str(s->value) && calls_func(s->target)) {
                    char *p = xmalloc(strlen(v) + sizeof RT("str_pin") + 2);
                    sprintf(p, RT("str_pin") "(%s)", v);
                    free(v);
                    v = p;
                }
                if (s->target->fixlen)
                    ex_line(E, "{ %s qbv = %s; " RT("fixstr_set") "(%s, %d, qbv); }", vt, v, t, s->target->fixlen);
                else if (s->target->qt == QT_STRING)
                    ex_line(E, "{ %s qbv = %s; " RT("str_set") "(%s, qbv); }", vt, v, t);
                else
                    ex_line(E, "{ %s qbv = %s; %s = qbv; }", vt, v, t);
            } else if (s->target->qt == QT_UDT)
                emit_udt_assign(E, s->target->udt, t, v);
            else if (s->target->fixlen)
                ex_line(E, RT("fixstr_set") "(%s, %d, %s);", t, s->target->fixlen, v);
            else if (s->target->qt == QT_STRING)
                ex_line(E, RT("str_set") "(%s, %s);", t, v);
            else if (qt_is_int(s->target->qt) && s->value->kind == EX_NUM && s->value->is_int)
                ex_line(E, "%s = (%s)%s;", t, qt_ctype(s->target->qt), v);
            else
                ex_line(E, "%s = %s;", t, v);
            free(t);
            free(v);
            stmt_end_fx(E, s->line, afx);
            return;
        }
        if (s->target->kind == EX_INDEX) {
            /* qb64pe: the offset first; the store only if no error is pending */
            kept_validate(E);
            if (calls_func(s->value) && !never_moves(s->target->var)) {
                emit_store_late(E, s, v);
                free(v);
                stmt_end_fx(E, s->line, afx);
                return;
            }
            StrBuf ob, tb;
            sb_init(&ob);
            emit_offset(&ob, s->target);
            char *off = sb_take(&ob);
            sb_init(&tb);
            emit_element(&tb, s->target->var, "qbi");
            char *t = sb_take(&tb);
            if (qt_is_bit(s->target->qt)) {
                StrBuf sb;
                sb_init(&sb);
                bit_elem_store(&sb, s->target->var, v);
                ex_line(E, "{ int64_t qbi = %s; if (!" RT("new_error") ") %s }", off, sb.s);
                sb_free(&sb);
            } else if (s->target->fixlen)
                ex_line(E, "{ int64_t qbi = %s; if (!" RT("new_error") ") " RT("fixstr_set") "(%s, %d, %s); }", off, t,
                        s->target->fixlen, v);
            else if (s->target->qt == QT_STRING)
                ex_line(E, "{ int64_t qbi = %s; if (!" RT("new_error") ") " RT("str_set") "(%s, %s); }", off, t, v);
            else if (wrap_const)
                ex_line(E, "{ int64_t qbi = %s; if (!" RT("new_error") ") %s = (%s)%s; }", off, t,
                        qt_ctype(s->target->qt), v);
            else
                ex_line(E, "{ int64_t qbi = %s; if (!" RT("new_error") ") %s = %s; }", off, t, v);
            free(off);
            free(t);
            free(v);
            stmt_end_fx(E, s->line, afx);
            return;
        }
        StrBuf tb;
        sb_init(&tb);
        ex_lvalue(&tb, s->target);
        char *t = sb_take(&tb);
        kept_validate(E);
        if (qt_is_bit(s->target->qt)) {
            char *bv = bit_value(s->target->qt, v);
            free(v);
            v = bv;
            wrap_const = 0;
        }
        if (s->target->fixlen)
            ex_line(E, RT("fixstr_set") "(%s, %d, %s);", s->target->var->cname, s->target->fixlen, v);
        else if (s->target->qt == QT_STRING)
            ex_line(E, RT("str_set") "(%s, %s);", t, v);
        else if (wrap_const)
            ex_line(E, "%s = (%s)%s;", t, qt_ctype(s->target->qt), v);
        else
            ex_line(E, "%s = %s;", t, v);
        if (assign_pure(s))
            kept_stored(E, s->target);
        free(t);
        free(v);
        stmt_end_fx(E, s->line, afx);
        return;
    }
    case ST_IF: {
        int deferred = 0, if_end = 0;
        for (int i = 0; i < s->nconds; i++) {
            kept_begin(E, !i && expr_pure(s->conds[i]));
            char *c = i ? elseif_cond_str(s->conds[i]) : cond_str(s->conds[i], s->line);
            kept_validate(E);
            ex_line(E, "%sif (%s) {", i ? "} else " : "", c);
            free(c);
            E->indent++;
            if (!i)
                emit_cond_retry(E, expr_fx(s->conds[0]), E->retry_id);
            if (i)
                deferred |= expr_fx(s->conds[i]) & FX_ERR;
            if (deferred) {
                char *l = loc_args(s->cond_lines[i]);
                /* RESUME (retry): an ELSEIF's S_n is at the end of the block
                 * before it, so the IF ends (conformance/elseif_err_retry) */
                if (E->retry) {
                    if (!if_end)
                        if_end = ++E->nretry;
                    ex_line(E, "if (" RT("new_error") ") { %s" RT("check") "(%s); if (" RT("retried") "()) goto if_end%d; }",
                            E->nkept ? "qbkv = 0; " : "", l, if_end);
                } else {
                    emit_error_check(E, l, "");
                }
                free(l);
            }
            emit_block(E, &s->blocks[i]);
            E->indent--;
        }
        if (s->else_block) {
            ex_line(E, "} else {");
            E->indent++;
            emit_block(E, s->else_block);
            E->indent--;
        }
        ex_line(E, "}");
        if (if_end)
            emit_c_label(E, "if_end", if_end);
        return;
    }
    case ST_FOR:
        emit_for(E, s);
        return;
    case ST_DO:
        emit_do(E, s);
        return;
    case ST_SELECT:
        emit_select(E, s);
        return;
    case ST_CALL: {
        StrBuf b;
        sb_init(&b);
        ProcCall pc;
        proc_call_open(&b, &pc, s->proc, s->args, s->nargs, s->arg_ref, NULL);
        sb_printf(&b, "%s(", s->proc->cname);
        emit_proc_args(&b, s->proc, s->args, s->nargs, s->arg_conv, s->arg_ref, pc.fix);
        sb_putc(&b, ')');
        proc_call_close(&b, &pc, s->nargs);
        sb_putc(&b, ';');
        char *t = sb_take(&b);
        ex_line(E, "%s", t);
        free(t);
        stmt_end(E, s->line);
        return;
    }
    case ST_LABEL:
        if (s->lab->used || s->lab->handler)
            emit_label(E, s->lab);
        /* a line number is ERL's source: qb64pe writes last_line=N; after LABEL_N (conformance/erl) */
        if (isdigit((unsigned char)s->lab->name[0]))
            ex_line(E, RT("last_line") " = %s.0;", s->lab->name);
        /* qb64pe handles a pending error at every label (evnt() after LABEL_N), after
         * last_line is set: one an ELSEIF left pending, RETURN label's (ADR-1087) or ON GOTO's */
        if (s->lab->err_target || E->full_checks) {
            char *l = loc_args(s->line);
            emit_error_check(E, l, "");
            free(l);
        }
        return;
    case ST_GOTO:
        if (s->lab->emitted)
            emit_watchdog(E);
        ex_line(E, "goto LBL_%s;", s->lab->name);
        return;
    case ST_GOSUB:
        ex_line(E, RT("gosub_push") "(%d);", s->uid);
        ex_line(E, "goto LBL_%s;", s->lab->name);
        if (E->has_return) {
            E->indent--;
            ex_line(E, "RET_%d:;", s->uid);
            E->indent++;
        }
        return;
    case ST_RETURN:
        emit_return(E, s);
        stmt_end(E, s->line);
        return;
    case ST_EXIT:
        if (s->exit_kind == EXIT_CONTINUE)
            ex_line(E, "goto loop_cont%d;", s->target_loop->uid);
        else if (s->exit_kind == EXIT_DO || s->exit_kind == EXIT_FOR)
            ex_line(E, "goto loop_exit%d;", s->target_loop->uid);
        else
            ex_line(E, "goto proc_exit;");
        return;
    case ST_ONERROR:
        if (s->mode == 1)
            ex_line(E, RT("on_error_newhandler") "(%d);", s->lab->handler);
        else if (s->mode == 2)
            ex_line(E, RT("on_error_lasthandler") "();");
        else
            ex_line(E, RT("on_error_goto") "(%d);", s->lab ? s->lab->handler : 0);
        return;
    case ST_RESUME:
        if (s->resume_next)
            ex_line(E, "if (" RT("resume") "()) return;");
        else if (s->resume_retry)
            ex_line(E, "if (" RT("resume_retry") "()) return;");
        else
            ex_line(E, "if (" RT("resume") "()) goto LBL_%s;", s->lab->name);
        stmt_end(E, s->line);
        return;
    case ST_END:
        if (s->value) {
            StrBuf b;
            sb_init(&b);
            ex_as(&b, s->value, 'L');
            char *t = sb_take(&b);
            ex_line(E, RT("end") "(%s);", t);
            free(t);
        } else {
            ex_line(E, RT("end") "(0);");
        }
        return;
    case ST_SYSTEM:
        if (s->value) {
            StrBuf b;
            sb_init(&b);
            ex_as(&b, s->value, 'L');
            char *t = sb_take(&b);
            ex_line(E, RT("system") "(%s);", t);
            free(t);
        } else {
            ex_line(E, RT("system") "(0);");
        }
        return;
    case ST_STOP:
        /* the value is checked and not evaluated (qb64pe.bas, STOP) */
        ex_line(E, RT("system") "(0);");
        return;
    case ST_EXT:
        if (s->def->emit) {
            int over = n_overrides, mark = n_held;
            pin_strs = stmt_calls(s);
            if (!s->own_order)
                hold_stmt(E, s);
            s->def->emit(E, s);
            pin_strs = 0;
            n_overrides = over;
            hold_close(mark);
        } else {
            StrBuf b;
            sb_init(&b);
            int seq = seq_open_rt_args(&b, s->args, s->nargs);
            ex_rt_call(&b, s->def->rt, s->args, s->nargs, s->def->args, s->mode);
            seq_close(&b, seq);
            sb_putc(&b, ';');
            char *t = sb_take(&b);
            ex_line(E, "%s", t);
            free(t);
        }
        stmt_end(E, s->line);
        return;
    }
}

static void emit_block(Emitter *E, Block *b) {
    for (int i = 0; i < b->n; i++)
        emit_stmt(E, b->v[i]);
}

/* ---- procedures and the program ------------------------------------------------ */

static void proc_signature(StrBuf *b, Proc *pr) {
    /* external linkage: a SUB that nothing calls is legal QB and must not warn */
    sb_printf(b, "%s %s(", pr->is_func ? c_type(pr->ret) : "void", pr->cname);
    if (!pr->nparams)
        sb_puts(b, "void");
    for (int i = 0; i < pr->nparams; i++) {
        Param *pa = &pr->params[i];
        if (i)
            sb_puts(b, ", ");
        if (pa->is_array)
            sb_printf(b, RT("array") " *%s", pa->var->cname);
        else if (pa->type == QT_STRING)
            sb_printf(b, RT("str") " *%s", pa->var->cname);
        else if (pa->type == QT_UDT)
            sb_printf(b, "%s *%s", pa->udt->cname, pa->var->cname);
        else
            sb_printf(b, "%s *%s", qt_ctype(pa->type), pa->var->cname);
    }
    sb_putc(b, ')');
}

/* A DECLARE LIBRARY procedure: a call to the runtime's shim, with no
 * error-pending check (qb64pe calls the C function directly). */
static void emit_lib_proc(StrBuf *out, Proc *pr) {
    StrBuf sig;
    sb_init(&sig);
    proc_signature(&sig, pr);
    sb_printf(out, "\n%s {\n    %s" RT("lib_") "%s(", sig.s, pr->is_func ? "return " : "", pr->lib_rt);
    sb_free(&sig);
    for (int i = 0; i < pr->nparams; i++)
        sb_printf(out, "%s%s%s", i ? ", " : "", pr->params[i].byval ? "*" : "", pr->params[i].var->cname);
    sb_printf(out, ");\n}\n");
}

static void emit_proc(StrBuf *out, Program *prog, Proc *pr) {
    if (pr->lib) {
        emit_lib_proc(out, pr);
        return;
    }
    StrBuf body, decls;
    sb_init(&body);
    sb_init(&decls);
    Emitter E;
    memset(&E, 0, sizeof E);
    E.body = &body;
    E.decls = &decls;
    E.indent = 1;
    E.proc = pr;
    E.prog = prog;
    E.has_return = pr->has_return;
    E.full_checks = block_defers_error(&pr->body);
    E.retry = prog->has_retry;
    cur_E = &E;
    kept_setup(&E, &pr->body);
    emit_block(&E, &pr->body);
    cur_E = NULL;
    free(E.kept);

    StrBuf sig;
    sb_init(&sig);
    proc_signature(&sig, pr);
    sb_printf(out, "\n%s {\n", sig.s);
    sb_free(&sig);
    sb_printf(out, "    size_t qbm = " RT("tmp_mark") "();\n");
    if (pr->uses_mem_lock)
        sb_printf(out, "    " RT("mem_lock") " *sf_mem_lock = " RT("mem_lock_new") "(QBRT_MEM_LOCK_SUBFUNC);\n");
    for (int i = 0; i < pr->nparams; i++)
        sb_printf(out, "    (void)%s;\n", pr->params[i].var->cname);
    if (pr->is_func) {
        if (pr->ret == QT_STRING) {
            sb_printf(out, "    " RT("str") " *RES = " RT("str_new_var") "();\n");
            if (pr->retfix)
                sb_printf(out, "    " RT("str_nul") "(RES, %d);\n", pr->retfix);
        } else
            sb_printf(out, "    %s RES = 0;\n", qt_ctype(pr->ret));
    }
    for (Var *v = pr->locals; v; v = v->next) {
        if (v->kind != VK_LOCAL)
            continue;
        if (v->persist) {
            /* STATIC: C static storage, set up on the first call */
            if (v->ndims) {
                char *setup = array_setup(v);
                sb_printf(out, "    static " RT("array") " %s;\n    static int %s_ready;\n", v->cname, v->cname);
                sb_printf(out, "    if (!%s_ready) {\n        %s\n        %s_ready = 1;\n    }\n", v->cname, setup,
                          v->cname);
                free(setup);
                continue;
            }
            if (v->type == QT_UDT) {
                sb_printf(out, "    static %s %s;\n    static int %s_ready;\n", v->udt->cname, v->cname, v->cname);
                sb_printf(out, "    if (!%s_ready) {\n        %s_init(&%s);\n        %s_ready = 1;\n    }\n",
                          v->cname, v->udt->cname, v->cname, v->cname);
            } else if (v->fixlen) {
                sb_printf(out, "    static char %s[%d];\n    static int %s_ready;\n", v->cname, v->fixlen, v->cname);
                sb_printf(out, "    if (!%s_ready) {\n        " RT("fixstr_init") "(%s, %d);\n        %s_ready = 1;\n    }\n",
                          v->cname, v->cname, v->fixlen, v->cname);
            } else if (v->type == QT_STRING) {
                sb_printf(out, "    static " RT("str") " *%s;\n    if (!%s)\n        %s = " RT("str_new_var") "();\n",
                          v->cname, v->cname, v->cname);
            } else {
                sb_printf(out, "    static %s %s = 0;\n", qt_ctype(v->type), v->cname);
            }
            sb_printf(out, "    (void)%s;\n", v->cname);
            continue;
        }
        if (v->ndims) {
            char *setup = array_setup(v);
            sb_printf(out, "    " RT("array") " %s;\n    %s\n", v->cname, setup);
            free(setup);
            continue;
        }
        if (v->type == QT_UDT)
            sb_printf(out, "    %s %s;\n    %s_init(&%s);\n", v->udt->cname, v->cname, v->udt->cname, v->cname);
        else if (v->fixlen)
            sb_printf(out, "    char %s[%d];\n    " RT("fixstr_init") "(%s, %d);\n", v->cname, v->fixlen, v->cname,
                      v->fixlen);
        else if (v->type == QT_STRING)
            sb_printf(out, "    " RT("str") " *%s = " RT("str_new_var") "();\n", v->cname);
        else
            sb_printf(out, "    %s %s = 0;\n", qt_ctype(v->type), v->cname);
        /* a QB local may be written and never read */
        sb_printf(out, "    (void)%s;\n", v->cname);
    }
    if (decls.s)
        sb_puts(out, decls.s);
    /* qb64pe starts every SUB and FUNCTION with "if (is_error_pending())
     * goto exit_subfunc;" (err_pending_call): the body is skipped and a
     * FUNCTION returns its zero result */
    sb_printf(out, "    if (" RT("new_error") ") goto proc_exit;\n");
    if (body.s)
        sb_puts(out, body.s);
    sb_printf(out, "proc_exit:\n");
    sb_printf(out, "    " RT("tmp_free_to") "(qbm);\n");
    if (pr->uses_mem_lock)
        sb_printf(out, "    " RT("mem_lock_free") "(sf_mem_lock);\n");
    for (Var *v = pr->locals; v; v = v->next)
        if (v->kind != VK_LOCAL || v->persist)
            continue;
        else if (v->varptr && !v->ndims && (v->type != QT_STRING || v->fixlen))
            sb_printf(out, "    " RT("varptr_drop") "(%s%s);\n", v->fixlen ? "" : "&", v->cname);
        else if (v->ndims)
            sb_printf(out, "    " RT("arr_free") "(&%s);\n", v->cname);
        else if (v->type == QT_STRING && !v->fixlen)
            sb_printf(out, "    " RT("str_free") "(%s);\n", v->cname);
        else if (v->type == QT_UDT)
            sb_printf(out, "    %s_free(&%s);\n", v->udt->cname, v->cname);
    if (pr->is_func && pr->retfix)
        sb_printf(out, "    return " RT("str_ret_fit") "(RES, %d);\n", pr->retfix);
    else if (pr->is_func)
        sb_printf(out, "    return %s;\n", pr->ret == QT_STRING ? RT("str_ret") "(RES)" : "RES");
    sb_printf(out, "}\n");
    sb_free(&body);
    sb_free(&decls);
}

/* A module variable or CONST at file scope: as a program written as one file
 * has it (GV_ONE), or a split program's declaration in its header
 * (GV_EXTERN) and definition in its module part (GV_DEFINE). */
enum { GV_ONE, GV_EXTERN, GV_DEFINE };

static void emit_global(StrBuf *out, Var *v, int how) {
    const char *ext = how == GV_EXTERN ? "extern " : "";
    if (v->ndims)
        sb_printf(out, "%s" RT("array") " %s;\n", how == GV_ONE ? "static " : ext, v->cname);
    else if (v->fixlen)
        sb_printf(out, "%schar %s[%d];\n", ext, v->cname, v->fixlen);
    else if (v->kind == VK_CONST && v->type == QT_SINGLE)
        sb_printf(out, "%sdouble %s;\n", ext, v->cname); /* sema.c const_ctype */
    else
        sb_printf(out, "%s%s%s%s;\n", ext, ctype_of(v->type, v->udt), v->type == QT_STRING ? "" : " ", v->cname);
}

/* The bytes of an $EMBED file or the DATA stream as an initializer list:
 * each number followed by a comma, sep before every 24th. */
static void emit_byte_list(StrBuf *out, const unsigned char *p, size_t n, const char *sep) {
    for (size_t k = 0; k < n; k++) {
        char num[8];
        int len = 0;
        unsigned v = p[k];
        if (!(k % 24))
            sb_puts(out, sep);
        if (v >= 100)
            num[len++] = (char)('0' + v / 100);
        if (v >= 10)
            num[len++] = (char)('0' + v / 10 % 10);
        num[len++] = (char)('0' + v % 10);
        num[len++] = ',';
        num[len] = 0;
        sb_puts(out, num);
    }
}

static EmitFile *add_file(EmitOutput *o, const char *suffix) {
    o->files = xrealloc(o->files, (size_t)(o->n + 1) * sizeof *o->files);
    EmitFile *f = &o->files[o->n++];
    f->suffix = suffix ? xstrdup(suffix) : NULL;
    sb_init(&f->text);
    return f;
}

/* The layout of the output (docs/adr/1309-split-programs.md). A program whose
 * SUBs and FUNCTIONs come to no more than split_size bytes of C (or any
 * program, when stem is NULL or split_size is 0) is one file. A larger one is
 * split: STEM.h declares the TYPEs, module variables, $EMBED and DATA bytes
 * and procedures; STEM.0.c holds their definitions and the module-level code;
 * STEM.1.c, STEM.2.c, ... hold the procedures, in source order, each part up
 * to split_size bytes (a larger procedure is a part by itself). Each part is
 * a translation unit of its own; the output file itself includes every part,
 * so it is also the whole program as one translation unit. */
void emit_program(EmitOutput *o, Program *prog, SemaResult *sr, const char *src_name, const char *stem,
                  size_t split_size) {
    (void)sr;
    memset(o, 0, sizeof *o);
    for (Proc *pr = prog->procs; pr; pr = pr->next) {
        StrBuf b;
        sb_init(&b);
        sb_printf(&b, "%s_%s", pr->is_func ? "F" : "S", pr->name);
        pr->cname = sb_take(&b);
    }

    StrBuf body, decls;
    sb_init(&body);
    sb_init(&decls);
    Emitter E;
    memset(&E, 0, sizeof E);
    E.body = &body;
    E.decls = &decls;
    E.indent = 1;
    E.prog = prog;
    E.has_return = prog->main_has_return;
    E.full_checks = block_defers_error(&prog->main);
    E.retry = prog->has_retry;
    cur_E = &E;
    emit_block(&E, &prog->main);
    cur_E = NULL;

    int nprocs = 0;
    for (Proc *pr = prog->procs; pr; pr = pr->next)
        nprocs++;
    StrBuf *procs = xcalloc(nprocs ? (size_t)nprocs : 1, sizeof *procs);
    size_t total = 0;
    int i = 0;
    for (Proc *pr = prog->procs; pr; pr = pr->next, i++) {
        sb_init(&procs[i]);
        emit_proc(&procs[i], prog, pr);
        total += procs[i].len;
    }
    int split = stem && split_size && total > split_size;

    StrBuf head, mod;
    sb_init(&head);
    sb_init(&mod);
    StrBuf *out = split ? &mod : &head; /* the definitions */
    StrBuf *hdr = &head;                /* the declarations */
    const char *incl = "#include <math.h>\n#include <stddef.h>\n#include <stdint.h>\n#include <string.h>\n\n"
                       "#include \"" QBOOSTER_RT_HEADER "\"\n\n";
    sb_printf(hdr, "/* Generated by " QBOOSTER_TOOL_NAME " from %s. Do not edit. */\n", src_name);
    if (split) {
        sb_puts(hdr, "#ifndef QB_PROGRAM_H\n#define QB_PROGRAM_H\n");
        sb_printf(out, "/* Generated by " QBOOSTER_TOOL_NAME " from %s. Do not edit. */\n#include \"%s.h\"\n\n",
                  src_name, stem);
    }
    sb_puts(hdr, incl);
    emit_udts(hdr, out, prog);
    for (int k = 0; k < embed_count(); k++) {
        const Embed *em = embed_at(k);
        if (!em->used)
            continue;
        if (split)
            sb_printf(hdr, "extern const unsigned char qb_embed_%d[];\n", k);
        sb_printf(out, "%sconst unsigned char qb_embed_%d[] = {", split ? "" : "static ", k);
        emit_byte_list(out, em->data, em->len, "\n");
        sb_printf(out, "%s0};\n\n", em->len ? "\n" : "");
    }
    for (Var *v = prog->globals; v; v = v->next) {
        if (split)
            emit_global(hdr, v, GV_EXTERN);
        emit_global(out, v, split ? GV_DEFINE : GV_ONE);
    }
    if (prog->uses_data) {
        size_t n = prog->ndata ? prog->ndata : 1;
        if (split)
            sb_printf(hdr, "extern const uint8_t qb_data[%zu];\nextern const int64_t qb_data_size;\n"
                           "extern int64_t qb_data_off;\n", n);
        /* external linkage, so a program that only uses part of it draws no unused warning */
        sb_printf(out, "const uint8_t qb_data[%zu] = {", n);
        emit_byte_list(out, (const unsigned char *)prog->data, prog->ndata, "\n    ");
        if (!prog->ndata)
            sb_printf(out, "0");
        sb_printf(out, "\n};\nconst int64_t qb_data_size = %zu;\nint64_t qb_data_off;\n", prog->ndata);
    }
    if (split)
        sb_puts(out, "\n");
    if (decls.s)
        sb_puts(out, decls.s);
    for (Proc *pr = prog->procs; pr; pr = pr->next) {
        StrBuf sig;
        sb_init(&sig);
        proc_signature(&sig, pr);
        sb_printf(hdr, "%s;\n", sig.s);
        sb_free(&sig);
    }
    if (split)
        sb_puts(hdr, "\n#endif\n");
    sb_printf(out, "static void qb_main(void);\n");
    if (!split)
        for (i = 0; i < nprocs; i++)
            sb_puts(out, procs[i].s ? procs[i].s : "");

    sb_printf(out, "\nstatic void qb_main(void) {\n    size_t qbm = " RT("tmp_mark") "();\n");
    if (prog->nhandlers) {
        sb_printf(out, "    if (" RT("err_dispatch") ") {\n        int h = " RT("err_dispatch") ";\n        " RT(
                         "err_dispatch") " = 0;\n        switch (h) {\n");
        for (Label *l = prog->labels; l; l = l->next)
            if (l->handler)
                sb_printf(out, "        case %d: goto LBL_%s;\n", l->handler, l->name);
        sb_printf(out, "        default: break;\n        }\n    }\n");
    }
    if (body.s)
        sb_puts(out, body.s);
    sb_printf(out, "    (void)qbm;\n    " RT("end") "(0);\n}\n");

    sb_printf(out, "\nvoid " RT("program") "(void) {\n    size_t qbm = " RT("tmp_mark") "();\n    (void)qbm;\n");
    if (qbasic_sound)
        sb_puts(out, "    " RT("qbasic_sound") " = 1;\n");
    if (prog->windowed || prog->screen_hide)
        sb_printf(out, "    " RT("gfx_startup") "(%d, %d, %d);\n", prog->windowed, prog->screen_hide, prog->console_only);
    if (prog->resize)
        sb_printf(out, "    " RT("resize") "(%d);\n", prog->resize);
    if (prog->asserts)
        sb_printf(out, "    " RT("asserts") " = 1;\n");
    for (Var *v = prog->globals; v; v = v->next)
        if (v->type == QT_STRING && !v->fixlen && !v->ndims)
            sb_printf(out, "    %s = " RT("str_new_var") "();\n", v->cname);
        else if (v->type == QT_UDT && !v->ndims)
            sb_printf(out, "    %s_init(&%s);\n", v->udt->cname, v->cname);
    for (Var *v = prog->globals; v; v = v->next) {
        if (v->kind != VK_CONST)
            continue;
        if (v->cv && v->type != QT_STRING) {
            char *lit = const_literal(v);
            sb_printf(out, "    %s = %s;\n", v->cname, lit);
            free(lit);
            continue;
        }
        char *val = expr_str(v->init);
        if (v->type == QT_STRING) {
            sb_printf(out, "    " RT("str_set") "(%s, %s);\n", v->cname, val);
        } else {
            Conv c = CV_NONE;
            if (qt_is_int(v->type) && qt_is_float(v->init->qt))
                c = qt_bits(v->type) <= 16 ? CV_QBR_F2L : CV_QBR;
            char *cv = conv_str(c, v->init);
            sb_printf(out, "    %s = %s;\n", v->cname, cv);
            free(cv);
        }
        free(val);
        sb_printf(out, "    " RT("tmp_free_to") "(qbm);\n");
    }
    for (Var *v = prog->globals; v; v = v->next) {
        if (!v->ndims)
            continue;
        char *setup = array_setup(v);
        sb_printf(out, "    %s\n", setup);
        free(setup);
    }
    sb_printf(out, "    " RT("set_error_entry") "(qb_main);\n    qb_main();\n}\n");
    sb_free(&body);
    sb_free(&decls);

    if (!split) {
        EmitFile *f = add_file(o, NULL);
        f->text = head;
    } else {
        add_file(o, NULL);
        add_file(o, ".h")->text = head;
        add_file(o, ".0.c")->text = mod;
        int nparts = 0;
        size_t cur = 0;
        EmitFile *part = NULL;
        for (i = 0; i < nprocs; i++) {
            if (!part || (cur && cur + procs[i].len > split_size)) {
                char suffix[32];
                snprintf(suffix, sizeof suffix, ".%d.c", ++nparts);
                part = add_file(o, suffix);
                sb_printf(&part->text,
                          "/* Generated by " QBOOSTER_TOOL_NAME " from %s. Do not edit. */\n#include \"%s.h\"\n",
                          src_name, stem);
                cur = 0;
            }
            sb_puts(&part->text, procs[i].s ? procs[i].s : "");
            cur += procs[i].len;
        }
        StrBuf *all = &o->files[0].text; /* add_file moves the files */
        sb_printf(all,
                  "/* Generated by " QBOOSTER_TOOL_NAME " from %s. Do not edit. */\n"
                  "/* The program in %d parts. Each is a translation unit of its own: compile them\n"
                  " * separately and link the objects, or compile this file, which is all of them. */\n",
                  src_name, nparts + 1);
        for (i = 0; i <= nparts; i++)
            sb_printf(all, "#include \"%s.%d.c\"\n", stem, i);
    }
    for (i = 0; i < nprocs; i++)
        sb_free(&procs[i]);
    free(procs);
}
