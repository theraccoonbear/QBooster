/* Semantic pass: symbols, expression types, conversions.
 *
 * The typing rules reproduce the C++ that qb64pe 4.5.0 generates
 * (operatorusage() and the operator loop of evaluate() in
 * source/qb64pe.bas, checked against its output in conformance/):
 *
 *  + - *     no conversion. QB type: the widest float operand, else
 *            _INTEGER64 (_UNSIGNED _INTEGER64 when the wider operand is
 *            64-bit and both are unsigned: "the markup"). The arithmetic
 *            itself happens in C types, unsigned ones included, with C's
 *            usual conversions (INTEGER * INTEGER is a C int multiply,
 *            _UNSIGNED LONG + LONG a C unsigned add; ADR-0014).
 *  /         if the left operand is an integer and the right is too, the
 *            right is cast to long double. QB type: widest float.
 *  ^         qbrt_pow2(long double, long double). QB type: SINGLE, or
 *            DOUBLE if an operand is DOUBLE or LONG, _FLOAT if _FLOAT or
 *            _INTEGER64.
 *  \ MOD AND OR XOR EQV IMP NOT
 *            float operands rounded with qbr(); QB type: the markup.
 *  = <> < > <= >=
 *            when both sides are floats, both are cast to the narrower
 *            of SINGLE/DOUBLE; result -1/0 as LONG. Signed and unsigned
 *            integers compare as C compares them (conformance/
 *            int_mixed_compare.bas).
 *  unary -   a float keeps its type; an integer gets the markup.
 *  _OFFSET   see type_offset_op().
 *
 * Scopes (conformance/sub_scope.bas, sub_byref.bas, const_types.bas):
 * module variables are visible in SUBs and FUNCTIONs only when DIM SHARED, or
 * after a SHARED statement in the procedure (sema_shared);
 * names a SUB or FUNCTION uses without declaring them are its own locals;
 * CONSTs of the module are visible everywhere, a SUB's CONSTs only in it.
 * An integer CONST is _INTEGER64 (_UNSIGNED _INTEGER64 when its value is
 * unsigned) and a float CONST DOUBLE unless it has a type suffix, or is a whole
 * float, which is _INTEGER64 (const_float_whole), or its 19-digit text has an
 * exponent, which is _FLOAT (const_float_exp).
 * Parameters are passed by reference when the argument is a
 * variable of the parameter's type written without parentheses; any other
 * argument is converted to the parameter's type as a store would be and
 * passed as a copy.
 *
 * TYPEs and STATIC (docs/adr/0017-types-and-static.md): a TYPE is resolved
 * where its TYPE statement stands; its elements are typed like variables;
 * TYPE values are passed by reference only. STATIC, and every local of a
 * SUB ... STATIC, marks a local as kept across calls (Var.persist). */
#include "sema.h"
#include "builtin_consts.h"
#include "ext.h"
#include "names.h"
#include "util.h"

#include <ctype.h>
#include <inttypes.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct Sema {
    Program *prog;
    Proc *proc; /* SUB/FUNCTION being checked, NULL at module level */
    Var *gtail;
    Var *ltail;
    int uid;
    Stmt *cur; /* the statement being checked (its $DYNAMIC and OPTION BASE state) */
};

static void type_expr(Sema *s, Expr *e);

/* ---- symbols ----------------------------------------------------------------- */

/* The type a lookup compares: the QType, plus the length of a _DEFINE ... AS STRING * n name
 * (QT_DEFFIX + n), which is not the name$ variable; a parameter declared AS STRING * n is the STRING one. */
static QType var_key(const Var *v) {
    return v->deffix && !v->as_decl ? deft_fix(v->deffix) : v->type;
}

/* t may be the pseudo type of a _DEFINE ... AS STRING * n name: such a variable holds n bytes
 * (a parameter keeps a string and only LEN says n). */
static Var *new_var(Sema *s, const char *name, QType t, VarKind kind) {
    Var *v = xcalloc(1, sizeof *v);
    v->name = xstrdup(name);
    v->deffix = deft_fixlen(t);
    v->fixlen = kind == VK_PARAM ? 0 : v->deffix;
    t = deft_type(t);
    v->type = t;
    v->kind = kind;
    StrBuf b;
    sb_init(&b);
    if (kind == VK_CONST && s->proc)
        sb_printf(&b, "K_%s_%s_%c", s->proc->name, name, qt_code(t));
    else
        sb_printf(&b, "%c_%s_%c", kind == VK_GLOBAL ? 'V' : kind == VK_CONST ? 'K' : kind == VK_PARAM ? 'P' : 'L',
                  name, qt_code(t));
    if (qt_is_bit(t))
        sb_printf(&b, "%d", qt_bit_width(t));
    if (v->deffix)
        sb_printf(&b, "_F%d", v->deffix);
    v->cname = sb_take(&b);
    /* proc-local CONSTs are file-scope in C, so they go on the global list */
    if (s->proc && kind != VK_GLOBAL && kind != VK_CONST) {
        v->owner = s->proc;
        if (s->ltail)
            s->ltail->next = v;
        else
            s->proc->locals = v;
        s->ltail = v;
    } else {
        v->owner = kind == VK_CONST ? s->proc : NULL;
        if (s->gtail)
            s->gtail->next = v;
        else
            s->prog->globals = v;
        s->gtail = v;
    }
    return v;
}

/* the index of v among the current procedure's SHARED variables, or -1 */
static int share_index(Sema *s, Var *v) {
    if (s->proc)
        for (int i = 0; i < s->proc->nshares; i++)
            if (s->proc->shares[i] == v)
                return i;
    return -1;
}

static int visible_global(Sema *s, Var *v) {
    if (v->kind == VK_CONST)
        return v->owner == NULL || v->owner == s->proc;
    return v->kind == VK_GLOBAL && (!s->proc || v->shared || share_index(s, v) >= 0);
}

/* Declared AS where the name is used: a SHARED statement decides that for its
 * procedure, whatever the module's DIM said (qb64pe swaps the variable's
 * mayhave and musthave for the procedure; source/qb64pe.bas, 'SHARED (SUB)'). */
static int as_visible(Sema *s, Var *v) {
    int k = share_index(s, v);
    return k >= 0 ? s->proc->share_as[k] : v->as_decl;
}

static Var *find_const(Sema *s, const char *name) {
    if (s->proc)
        for (Var *v = s->prog->globals; v; v = v->next)
            if (v->kind == VK_CONST && v->owner == s->proc && !strcmp(v->name, name))
                return v;
    for (Var *v = s->prog->globals; v; v = v->next)
        if (v->kind == VK_CONST && !v->owner && !strcmp(v->name, name))
            return v;
    return NULL;
}

/* A variable (arrays: an array) declared AS in a visible scope (locals first).
 * Arrays and scalars have separate names. */
static Var *find_as_of(Sema *s, const char *name, int arrays) {
    if (s->proc)
        for (Var *v = s->proc->locals; v; v = v->next)
            if (v->as_decl && !v->ndims == !arrays && !strcmp(v->name, name))
                return v;
    for (Var *v = s->prog->globals; v; v = v->next)
        if (v->kind == VK_GLOBAL && as_visible(s, v) && !v->ndims == !arrays && visible_global(s, v) &&
            !strcmp(v->name, name))
            return v;
    return NULL;
}

static Var *find_typed_of(Sema *s, const char *name, QType t, int arrays) {
    if (s->proc)
        for (Var *v = s->proc->locals; v; v = v->next)
            if (var_key(v) == t && !v->ndims == !arrays && !strcmp(v->name, name))
                return v;
    for (Var *v = s->prog->globals; v; v = v->next)
        if (v->kind == VK_GLOBAL && var_key(v) == t && !v->ndims == !arrays && visible_global(s, v) &&
            !strcmp(v->name, name))
            return v;
    return NULL;
}

static Var *find_as(Sema *s, const char *name) {
    return find_as_of(s, name, 0);
}

static Var *find_typed(Sema *s, const char *name, QType t) {
    return find_typed_of(s, name, t, 0);
}

static Proc *find_proc(Sema *s, const char *name) {
    for (Proc *p = s->prog->procs; p; p = p->next)
        if (!strcmp(p->name, name))
            return p;
    return NULL;
}

/* The type of an unsuffixed name that was not declared AS: the one DEFxxx or _DEFINE
 * gave it where it is written (the parser's deft), else SINGLE. */
static QType def_type(QType deft) {
    return deft != QT_NONE ? deft : QT_SINGLE;
}

static QType name_type(Sema *s, const char *name, const char *suffix, QType deft, int line) {
    (void)line;
    /* A suffix of another type than the AS type names another variable: findid matches a
     * suffix against the AS type's own (as_and_suffix_param, as_and_suffix_local) */
    if (suffix[0])
        return qt_from_suffix(suffix);
    Var *a = find_as(s, name);
    return a ? a->type : def_type(deft);
}

static ConstVal *const_fold(Expr *v, QType sfx);

/* One of the constants qb64pe defines in every program (builtin_consts.c), or NULL. It becomes a
 * CONST of the module scope when first used, once for each type its suffixes give it: the
 * value converts as in `CONST c% = ...`, and a string one takes no numeric suffix and a numeric
 * one no `$` ("Type mismatch", conformance/errors/builtin_const_string_suffix). */
static Var *builtin_const(Sema *s, const char *name, const char *suffix, int line) {
    const BuiltinConst *bc = bconst_lookup(name);
    if (!bc)
        return NULL;
    int is_str = bc->kind != BC_INT;
    QType t = suffix[0] ? qt_from_suffix(suffix) : is_str ? QT_STRING : QT_INT64;
    if ((t == QT_STRING) != is_str)
        fatal_at(line, "Type mismatch");
    for (Var *v = s->prog->globals; v; v = v->next)
        if (v->kind == VK_CONST && !v->owner && v->type == t && !strcmp(v->name, name))
            return v;
    Expr *lit = xcalloc(1, sizeof *lit);
    lit->line = line;
    if (is_str) {
        lit->kind = EX_STR;
        lit->len = bc->kind == BC_CHAR ? 1 : bc->len;
        lit->text = xmalloc(lit->len + 1);
        if (bc->kind == BC_CHAR)
            lit->text[0] = (char)bc->value;
        else
            memcpy(lit->text, bc->text, lit->len);
        lit->text[lit->len] = 0;
    } else {
        lit->kind = EX_NUM;
        lit->is_int = 1;
        lit->ival = bc->value;
        lit->lit_type = QT_INT64;
    }
    type_expr(s, lit);
    Proc *outer = s->proc;
    s->proc = NULL;
    Var *c = new_var(s, name, t, VK_CONST);
    s->proc = outer;
    c->init = lit;
    c->cv = const_fold(lit, suffix[0] ? t : QT_NONE);
    return c;
}

/* A declared or already used variable (or CONST), or NULL. */
static Var *lookup_var(Sema *s, const char *name, const char *suffix, QType deft, int line) {
    Var *c = find_const(s, name);
    /* a parameter shadows a module CONST (conformance/shadow_param) */
    if (c && !c->owner && s->proc)
        for (Var *v = s->proc->locals; v; v = v->next)
            if (v->kind == VK_PARAM && !strcmp(v->name, name))
                c = NULL;
    if (c && (!suffix[0] || qt_from_suffix(suffix) == c->type))
        return c;
    Var *v = find_typed(s, name, name_type(s, name, suffix, deft, line));
    return v ? v : builtin_const(s, name, suffix, line);
}

/* qb64pe 4.5.0: msg ("Invalid variable name", "Invalid array name" for an implicit
 * array, "Invalid name" in a CONST or parameter list) for a name that starts with one
 * underscore (any spelling, with or without a suffix), which includes _FILLBACKGROUND,
 * _KEEPBACKGROUND and _ONLYBACKGROUND outside _PRINTMODE; a name that starts with
 * two underscores is an ordinary variable (conformance/errors/gfx_background_*,
 * underscore_name_*, conformance/underscore_names). */
static void need_plain_name(const char *name, int line, const char *msg) {
    if (name[0] == '_' && name[1] != '_')
        fatal_at(line, "%s", msg);
}

/* qb64pe 4.5.0 also rejects a numeric builtin function's name with another suffix
 * (ERR%, SIN#: the function is a reserved name that only $ may follow), and ENVIRON,
 * INPUT and STRING, which are statements or a type as well, bare, AS a type or with any
 * suffix but $: "Name already in use (NAME)", wherever the variable is declared or first used
 * (conformance/errors/builtin_stem_*, conformance/builtin_stems; #287). */
static void need_not_builtin_stem(const char *name, const char *suffix, int line) {
    static const char *const stems[] = {"ENVIRON", "INPUT", "STRING"};
    if (!strcmp(suffix, "$"))
        return;
    int hit = suffix[0] && bi_lookup(name);
    for (size_t i = 0; !hit && i < sizeof stems / sizeof stems[0]; i++)
        hit = !strcmp(name, stems[i]);
    if (hit)
        fatal_at(line, "Name already in use (%s)", name);
}

/* An undefined name that starts with _GL is one of qb64pe's OpenGL bindings or
 * _GLRENDER, excluded by ADR-1317 (conformance/errors/gl_*). */
static void reject_gl(const char *name, const char *suffix, int line) {
    if (!strncmp(name, "_GL", 3))
        fatal_at(line, "%s%s is not supported: OpenGL (_GL) is excluded (ADR-1317)", name, suffix);
}

/* A function name is never an implicit variable or array (#272). qb64pe 4.5.0 reads the
 * name of a function without $ with a numeric suffix as the function and reports "Name
 * already in use (NAME)", and with a $ as a variable (TAB$ and PEEK$ are string arrays);
 * a function whose name ends in $ is one only with it (conformance/errors/fn_suffix_*,
 * conformance/fn_names_dollar). The functions qb64pe defines (subs_functions.bas) that
 * qbooster does not implement are rejected (conformance/errors/unsupported_fn_*). */
static void reject_function_name(const char *name, const char *suffix, int line) {
    static const char *const fns[] = {
        "FILEATTR", "FRE", "INP", "LPOS", "PEEK", "PEN", "SADD",
        "SETMEM", "STICK", "STRIG", "VARPTR", "VARSEG",
        "IOCTL$", NULL};
    int dollar = !strcmp(suffix, "$");
    size_t n = strlen(name);
    for (int i = 0; fns[i]; i++) {
        int str = fns[i][strlen(fns[i]) - 1] == '$';
        if (strncmp(fns[i], name, n) || strlen(fns[i]) != n + (size_t)str || str != dollar)
            continue;
        if (suffix[0] && !dollar)
            fatal_at(line, "Name already in use (%s)", name);
        fatal_at(line, "the function %s is not supported", fns[i]);
    }
    if (suffix[0] && !dollar && bi_lookup(name))
        fatal_at(line, "Name already in use (%s)", name);
}

static const Builtin *builtin_named(const char *text, const char *suffix) {
    char full[96];
    snprintf(full, sizeof full, "%s%s", text, suffix);
    return bi_lookup(full);
}

/* qb64pe 4.5.0 rejects a DIM, REDIM, STATIC, CONST or parameter that is spelled like a
 * builtin function, or like its stem as need_not_builtin_stem says: "Name already in use
 * (NAME)", the name without its suffix, or for any name that starts with one underscore
 * underscore_msg ("Invalid variable name" in DIM, REDIM and STATIC, "Invalid name" in a
 * CONST or parameter list) (conformance/errors/builtin_name_*, underscore_name_*; #274, #287). */
static void need_not_builtin(const char *name, const char *suffix, int line, const char *underscore_msg) {
    need_plain_name(name, line, underscore_msg);
    need_not_builtin_stem(name, suffix, line);
    if (builtin_named(name, suffix))
        fatal_at(line, "Name already in use (%s)", name);
}

/* A builtin function's name written where a variable is stored to: qb64pe 4.5.0 reports
 * the reference of one that needs arguments, else bare_msg, which depends on the statement
 * (conformance/errors/builtin_name_*; #274). */
static void need_not_builtin_target(const char *name, const char *suffix, int line, const char *bare_msg) {
    const Builtin *b = builtin_named(name, suffix);
    if (!b || !bare_msg)
        return;
    const char *ref = bi_reference(b->name);
    if (ref)
        fatal_at(line, "Incorrect number of arguments - Reference: %s", ref);
    fatal_at(line, "%s", bare_msg);
}

/* qb64pe 4.5.0's message for "NAME = value" where NAME is a builtin function: MID$, ASC and
 * _MEMGET start their statements (DATE$ = and TIME$ = are statements, bi_math.c; with LET
 * they get the general message) */
static const char *assign_builtin_msg(const Expr *t) {
    static const char *const msgs[][2] = {
        {"MID$", "Expected ( after MID$"},
        {"ASC", "Expected ( after ASC"},
        {"_MEMGET", "Expected _MEMGET mem-reference, offset, variable"},
    };
    char full[96];
    snprintf(full, sizeof full, "%s%s", t->text, t->suffix);
    for (size_t i = 0; i < sizeof msgs / sizeof msgs[0]; i++)
        if (!strcmp(full, msgs[i][0]))
            fatal_at(t->line, "%s", msgs[i][1]);
    return "Expected variable =, look for conflict with a CONST name";
}

static Var *implicit_var(Sema *s, const char *name, const char *suffix, QType deft, int line) {
    reject_gl(name, suffix, line);
    need_plain_name(name, line, "Invalid variable name");
    reject_function_name(name, suffix, line);
    need_not_builtin_stem(name, suffix, line);
    if (s->prog->option_explicit)
        fatal_at(line, "variable '%s%s' is not declared (OPTION _EXPLICIT)", name, suffix);
    QType t = name_type(s, name, suffix, deft, line);
    Var *v = new_var(s, name, t, s->proc ? VK_LOCAL : VK_GLOBAL);
    v->persist = s->proc && s->proc->all_static;
    return v;
}

/* qb64pe puts a SINGLE CONST into the C code as the text of its _FLOAT value, a double
 * literal, so it is a double in C, not rounded to float (conformance/const_float_exp.bas). */
static CType const_ctype(const Var *v) {
    return v->kind == VK_CONST && v->type == QT_SINGLE ? CT_DOUBLE : qt_value_ctype(v->type);
}

static void set_from_var(Expr *e, Var *v) {
    e->var = v;
    e->qt = v->type;
    e->ct = const_ctype(v);
    e->udt = v->udt;
    e->fixlen = v->fixlen;
}

/* ---- TYPEs (docs/adr/0017-types-and-static.md) --------------------------------- */

static void sema_type(Sema *s, Udt *u);

/* A TYPE is known wherever the program is, whatever its place in the source, also one written in
 * a SUB or FUNCTION: qb64pe reads every TYPE before it translates (type_in_sub) */
static Udt *need_udt(Sema *s, const char *name, int line) {
    for (Udt *u = s->prog->udts; u; u = u->next)
        if (!strcmp(u->name, name)) {
            if (u->resolving)
                fatal_at(line, "TYPE %s is used before its definition", name);
            if (!u->resolved)
                sema_type(s, u);
            return u;
        }
    fatal_at(line, "TYPE %s is not defined", name);
}

/* The value of a constant integer expression (literals and CONSTs combined
 * by + - * \ and negation); 0 if it is not one. */
static int const_int(Expr *e, int64_t *out) {
    int64_t a, b;
    switch (e->kind) {
    case EX_NUM:
        if (!e->is_int)
            return 0;
        *out = e->ival;
        return 1;
    case EX_VAR:
        return e->var && e->var->kind == VK_CONST && e->var->init && const_int(e->var->init, out);
    case EX_UNARY:
        if (e->op != OP_NEG || !const_int(e->a, &a))
            return 0;
        *out = -a;
        return 1;
    case EX_BINARY:
        if (!const_int(e->a, &a) || !const_int(e->b, &b))
            return 0;
        switch (e->op) {
        case OP_ADD: *out = a + b; return 1;
        case OP_SUB: *out = a - b; return 1;
        case OP_MUL: *out = a * b; return 1;
        case OP_IDIV:
            if (!b)
                return 0;
            *out = a / b;
            return 1;
        default: return 0;
        }
    default:
        return 0;
    }
}

/* n of STRING * n written as a literal (fixlen) or a CONST (name). A CONST of a float value is rounded
 * to even, as qb64pe does; its errors read as in qb64pe.bas. ctx: 0 DIM, 1 parameter, 2 TYPE element. */
static int fix_resolve(Sema *s, const char *name, int fixlen, int line, int ctx) {
    if (!name)
        return fixlen;
    Var *c = find_const(s, name);
    if (!c)
        c = builtin_const(s, name, "", line);
    if (!c || !c->init)
        fatal_at(line, ctx ? "Invalid number/constant after STRING * type" : "Number/Constant expected after *");
    const ConstVal *v = c->cv;
    if (!v || v->cls == CK_STR)
        fatal_at(line, "Expected STRING * numeric-constant");
    long double n = v->cls == CK_FLT ? nearbyintl(v->f) : v->cls == CK_UINT ? (long double)v->u : (long double)v->i;
    if (n <= 0 || n >= 1000000000)
        fatal_at(line, "STRING * out-of-range constant");
    return (int)n;
}

static int fixlen_of(Sema *s, DimDecl *d, int ctx) {
    return fix_resolve(s, d->fixname, d->fixlen, d->line, ctx);
}

/* the n of a parameter declared AS STRING * n (its CONST read once) */
static int param_fix(Sema *s, Param *pa) {
    if (pa->fixname) {
        pa->deffix = fix_resolve(s, pa->fixname, 0, pa->line, 1);
        pa->fixname = NULL;
    }
    return pa->deffix;
}

int64_t sx_udt_bytes(const Udt *u) {
    int64_t size = 0;
    for (int i = 0; i < u->nfields; i++) {
        const Field *f = &u->fields[i];
        int64_t one = f->type == QT_UDT ? sx_udt_bytes(f->udt) : f->fixlen ? f->fixlen : qt_bits(f->type) / 8;
        size += one * f->count;
    }
    return size;
}

static void sema_type(Sema *s, Udt *u) {
    u->resolving = 1;
    StrBuf b;
    sb_init(&b);
    sb_printf(&b, "U_%s", u->name);
    u->cname = sb_take(&b);
    u->fields = xcalloc((size_t)u->ndecls, sizeof *u->fields);
    for (int i = 0; i < u->ndecls; i++) {
        DimDecl *d = &u->decls[i];
        Field *f = &u->fields[i];
        for (int j = 0; j < i; j++)
            if (!strcmp(u->fields[j].name, d->name))
                fatal_at(d->line, "TYPE %s has two elements named '%s'", u->name, d->name);
        f->name = d->name;
        f->type = d->as_type;
        if (f->type == QT_UDT) {
            if (!strcmp(d->udt_name, u->name))
                fatal_at(d->line, "TYPE %s cannot contain itself", u->name);
            f->udt = need_udt(s, d->udt_name, d->line);
            if (f->udt->has_strings)
                u->has_strings = 1;
        } else if (f->type == QT_STRING) {
            f->fixlen = fixlen_of(s, d, 2);
            if (!f->fixlen)
                u->has_strings = 1;
        }
        if (d->ndims > AST_MAX_DIMS)
            fatal_at(d->line, "element '%s' has more than %d dimensions", d->name, AST_MAX_DIMS);
        f->ndims = d->ndims;
        f->count = 1;
        for (int k = 0; k < d->ndims; k++) {
            int64_t lo = 0, hi = 0;
            for (int j = 0; j < 2; j++) {
                Expr *x = d->bounds[2 * k + j];
                if (!x)
                    continue;
                type_expr(s, x);
                sx_need_num(x, "an array bound");
                if (!const_int(x, j ? &hi : &lo))
                    fatal_at(d->line, "the bounds of element '%s' must be constant integers", d->name);
            }
            if (hi < lo || hi - lo >= 0x7fffffff / f->count)
                fatal_at(d->line, "element '%s' has bounds %" PRId64 " TO %" PRId64, d->name, lo, hi);
            f->lb[k] = lo;
            f->n[k] = hi - lo + 1;
            f->count *= f->n[k];
        }
        sb_printf(&b, "F_%s", d->name);
        f->cname = sb_take(&b);
    }
    u->nfields = u->ndecls;
    u->resolving = 0;
    u->resolved = 1;
}

static Field *find_field(Udt *u, const char *name) {
    for (int i = 0; i < u->nfields; i++)
        if (!strcmp(u->fields[i].name, name))
            return &u->fields[i];
    return NULL;
}

/* base.element: types the base and finds the element */
static Field *field_of(Sema *s, Expr *e) {
    type_expr(s, e->a);
    /* qb64pe: "Invalid . after element" after an element that is not a TYPE, "Invalid expression"
     * after an array element or a FUNCTION result that is not one, "Element not defined" for a
     * missing element (errors/type_element, type_dot_*) */
    if (e->a->qt != QT_UDT)
        fatal_at(e->line, e->a->kind == EX_FIELD ? "Invalid . after element" : "Invalid expression");
    Udt *u = e->a->udt;
    Field *f = find_field(u, e->text);
    if (!f)
        fatal_at(e->line, "Element not defined");
    if (e->suffix[0] && (f->type == QT_UDT || qt_from_suffix(e->suffix) != f->type))
        fatal_at(e->line, "element '%s' of TYPE %s is %s; '%s%s' has a different type", f->name, u->name,
                 f->type == QT_UDT ? f->udt->name : qt_name(f->type), e->text, e->suffix);
    e->field = f;
    e->qt = f->type;
    e->ct = qt_value_ctype(f->type);
    e->udt = f->udt;
    e->fixlen = f->fixlen;
    return f;
}

static void type_field(Sema *s, Expr *e) {
    Field *f = field_of(s, e);
    if (!f->ndims) {
        if (e->has_args)
            fatal_at(e->line, "element '%s' is not an array", f->name);
        return;
    }
    if (!e->has_args)
        fatal_at(e->line, "element '%s' is an array: it needs subscripts", f->name);
    if (e->nargs == 0)
        fatal_at(e->line, "Expected array index");
    if (e->nargs != f->ndims)
        fatal_at(e->line, "element '%s' has %d dimension%s, got %d subscript%s", f->name, f->ndims,
                 f->ndims == 1 ? "" : "s", e->nargs, e->nargs == 1 ? "" : "s");
    for (int i = 0; i < e->nargs; i++) {
        if (!e->args[i])
            fatal_at(e->line, "subscript %d of '%s' is missing", i + 1, f->name);
        type_expr(s, e->args[i]);
        sx_need_num(e->args[i], "an array subscript");
    }
}

Field *sx_field(Sema *s, Expr *e) {
    return field_of(s, e);
}

Field *sx_field_array(Sema *s, Expr *e, const char *what) {
    Field *f = field_of(s, e);
    if (!f->ndims || e->has_args)
        fatal_at(e->line, "%s needs an array; element '%s' is not one", what, f->name);
    return f;
}

/* REDIM [_PRESERVE] of an array element of a TYPE: its storage is fixed, so the
 * bounds must be constant and the element's own (qb64pe source/qb64pe.bas,
 * 'REDIM', redimMemberHandled and ParseUDTArrayBounds). */
static void redim_member(Sema *s, DimDecl *d) {
    Expr *e = d->member;
    Field *f = field_of(s, e);
    if (!f->ndims)
        fatal_at(d->line, "Expected array-name");
    int same = d->ndims == f->ndims;
    for (int k = 0; k < d->ndims; k++) {
        int64_t b[2] = {0, 0};
        for (int j = 0; j < 2; j++) {
            Expr *x = d->bounds[2 * k + j];
            if (!x)
                continue;
            type_expr(s, x);
            sx_need_num(x, "an array bound");
            if (!const_int(x, &b[j]))
                fatal_at(d->line, "TYPE member array bounds must be constant");
        }
        if (b[1] < b[0])
            fatal_at(d->line, "Invalid array bounds");
        same = same && b[0] == f->lb[k] && b[1] - b[0] + 1 == f->n[k];
    }
    if (!same)
        fatal_at(d->line, "Cannot change the number of elements an array has!");
}

/* a variable, array element or element that can be passed by reference */
static int is_lvalue(Expr *e) {
    return (e->kind == EX_VAR && e->var && e->var->kind != VK_CONST) || e->kind == EX_INDEX ||
           e->kind == EX_FIELD;
}

static const char *type_desc(QType t, Udt *u) {
    static char buf[2][96];
    static int k;
    if (t != QT_UDT)
        return qt_name(t);
    k ^= 1;
    snprintf(buf[k], sizeof buf[k], "TYPE %s", u ? u->name : "?");
    return buf[k];
}

static void declare(Sema *s, DimDecl *d, int shared, int persist) {
    if (shared && s->proc)
        fatal_at(d->line, "DIM SHARED is only allowed at module level");
    need_not_builtin(d->name, d->suffix, d->line, "Invalid variable name");
    if (find_const(s, d->name))
        fatal_at(d->line, "name '%s' is already a CONST", d->name);
    if (d->as_type == QT_UDT)
        d->udt = need_udt(s, d->udt_name, d->line);
    QType t = d->as_type != QT_NONE ? d->as_type : d->suffix[0] ? qt_from_suffix(d->suffix) : def_type(d->deft);
    if (d->as_type != QT_NONE) {
        Var *a = find_as(s, d->name);
        if (a && (a->owner == s->proc || !s->proc))
            fatal_at(d->line, "name '%s' is already defined", d->name);
    }
    Var *v = find_typed(s, d->name, t);
    if (v && (v->owner == s->proc || !s->proc))
        fatal_at(d->line, "name '%s%s' is already defined", d->name, d->suffix);
    int fixlen = fixlen_of(s, d, 0);
    v = new_var(s, d->name, t, s->proc ? VK_LOCAL : VK_GLOBAL);
    v->shared = shared;
    v->as_decl = d->as_type != QT_NONE;
    v->udt = d->udt;
    v->persist = persist;
    v->fixlen = fixlen ? fixlen : v->deffix;
}

/* SHARED in a SUB or FUNCTION (qb64pe source/qb64pe.bas, 'SHARED (SUB)'): each name
 * is the module variable of that name and type (its suffix, its AS type, else
 * SINGLE), an array with () (conformance/shared_stmt). A missing array is an error; a
 * missing variable is made at module level, unless OPTION _EXPLICIT is on. The name is
 * the module's from this statement to the end of the procedure, but a local the
 * procedure used before keeps the name (shared_stmt_forms). */
static void sema_shared(Sema *s, Stmt *st) {
    for (int i = 0; i < st->ndecls; i++) {
        DimDecl *d = &st->decls[i];
        int arr = d->ndims != 0;
        need_not_builtin(d->name, d->as_type != QT_NONE ? "" : d->suffix, d->line, "Invalid variable name");
        if (d->as_type == QT_UDT)
            d->udt = need_udt(s, d->udt_name, d->line);
        QType t = d->as_type != QT_NONE ? d->as_type : d->suffix[0] ? qt_from_suffix(d->suffix) : def_type(d->deft);
        int fixlen = fixlen_of(s, d, 0);
        Var *v = NULL;
        for (Var *g = s->prog->globals; g && !v; g = g->next)
            if (g->kind == VK_GLOBAL && !g->ndims == !arr && var_key(g) == t && !strcmp(g->name, d->name) &&
                (t != QT_UDT || g->udt == d->udt) && (d->as_type == QT_NONE || g->fixlen == fixlen))
                v = g;
        if (!v) {
            if (arr)
                fatal_at(d->line, "Array '%s' not defined", d->name);
            if (s->prog->option_explicit)
                fatal_at(d->line, "Variable '%s' (%s) not defined", d->name, type_desc(deft_type(t), d->udt));
            v = new_var(s, d->name, t, VK_GLOBAL);
            v->as_decl = d->as_type != QT_NONE;
            v->udt = d->udt;
            v->fixlen = fixlen ? fixlen : v->deffix;
        }
        Proc *pr = s->proc;
        int k = share_index(s, v);
        if (k < 0) {
            k = pr->nshares++;
            pr->shares = xrealloc(pr->shares, (size_t)pr->nshares * sizeof *pr->shares);
            pr->share_as = xrealloc(pr->share_as, (size_t)pr->nshares);
        }
        pr->shares[k] = v;
        pr->share_as[k] = d->as_type != QT_NONE;
    }
}

/* ---- arrays (docs/adr/0011-arrays.md) ------------------------------------------ */

#define MAX_ARRAY_DIMS 8 /* QBRT_ARR_MAXDIMS */

/* The type an array name refers to: its suffix, else the type of an array
 * of that name declared AS, else SINGLE. */
static QType array_type(Sema *s, const char *name, const char *suffix, QType deft, int line) {
    (void)line;
    if (suffix[0])
        return qt_from_suffix(suffix);
    Var *a = find_as_of(s, name, 1);
    return a ? a->type : def_type(deft);
}

static Var *find_array(Sema *s, const char *name, const char *suffix, QType deft, int line) {
    return find_typed_of(s, name, array_type(s, name, suffix, deft, line), 1);
}

static Var *new_array(Sema *s, const char *name, QType t, VarKind kind, int ndims) {
    Var *v = new_var(s, name, t, kind);
    v->ndims = ndims;
    StrBuf b;
    sb_init(&b);
    sb_printf(&b, "A%s", v->cname); /* AV_, AL_, AP_: apart from the scalars */
    free(v->cname);
    v->cname = sb_take(&b);
    return v;
}

/* Literals and CONSTs combined by operators: the bounds of a static array. */
static int const_expr(Expr *e) {
    switch (e->kind) {
    case EX_NUM: return 1;
    case EX_VAR: return e->var && e->var->kind == VK_CONST;
    case EX_UNARY: return const_expr(e->a);
    case EX_BINARY: return const_expr(e->a) && const_expr(e->b);
    default: return 0;
    }
}

/* DIM or REDIM of an array. REDIM of a visible array of the same type
 * reallocates it; otherwise both declare an array in the current scope.
 * Under $DYNAMIC a DIM is dynamic whatever its bounds. */
static void declare_array(Sema *s, DimDecl *d, int shared, int redim, int persist, int dyn) {
    if (shared && s->proc)
        fatal_at(d->line, "%s SHARED is only allowed at module level", redim ? "REDIM" : "DIM");
    need_not_builtin(d->name, d->suffix, d->line, "Invalid variable name");
    if (d->ndims > MAX_ARRAY_DIMS)
        fatal_at(d->line, "array '%s' has more than %d dimensions", d->name, MAX_ARRAY_DIMS);
    int fixlen = fixlen_of(s, d, 0);
    int open = d->ndims < 0; /* STATIC name(): a REDIM or the first subscript says how many dimensions */
    int is_const = !redim && !dyn && !open;
    for (int i = 0; i < 2 * d->ndims; i++) {
        Expr *b = d->bounds[i];
        if (!b)
            continue;
        type_expr(s, b);
        sx_need_num(b, "an array bound");
        is_const = is_const && const_expr(b);
    }
    if (d->as_type == QT_UDT)
        d->udt = need_udt(s, d->udt_name, d->line);
    QType t = d->as_type != QT_NONE ? d->as_type : array_type(s, d->name, d->suffix, d->deft, d->line);
    if (qt_bit_width(t) > 63)
        fatal_at(d->line, "Cannot create a _BIT array of size > 63 bits");
    Var *a = find_as_of(s, d->name, 1);
    if (d->as_type != QT_NONE && a && (a->type != t || a->udt != d->udt) && (a->owner == s->proc || !s->proc))
        fatal_at(d->line, "array '%s' was declared AS %s", d->name, type_desc(a->type, a->udt));
    if (t == QT_UDT && !d->udt)
        d->udt = a->udt;
    Var *v = find_typed_of(s, d->name, t, 1);
    /* qb64pe: "Name already in use" for a second name(), "Array already listed as STATIC" for name(bounds) */
    Var *named = v && v->opened_in ? v : d->as_type != QT_NONE ? a : NULL;
    if (s->cur->static_decl && s->proc && named && named->opened_in == s->proc)
        fatal_at(d->line, "array '%s%s' is already defined", d->name, d->suffix);
    /* a second DIM of a dynamic array allocates it again, or raises error 10
     * at run time if it is allocated (conformance/arr_dup) */
    int same_scope = v && (v->owner == s->proc || !s->proc);
    /* STATIC name() is the SHARED array of that name and type if there is one (conformance/static_array_shared) */
    int is_shared = v && open && !same_scope;
    int opened = v && !s->cur->static_decl && ((same_scope && v->open) || (s->proc && v->opened_in == s->proc));
    if (persist && !redim && !is_const && !open && !opened)
        fatal_at(d->line, "a STATIC array with bounds that are not constant is not supported yet ('%s')", d->name);
    if (is_shared) {
        v->opened_in = s->proc;
        d->var = v;
        return;
    }
    if (v && (redim || opened || (same_scope && !v->is_static && !is_const && !open))) {
        if (d->as_type != QT_NONE && v->fixlen != fixlen) {
            if (v->fixlen)
                fatal_at(d->line, "array '%s' was declared AS STRING * %d", d->name, v->fixlen);
            fatal_at(d->line, "array '%s' was declared AS STRING", d->name);
        }
        if (v->ndims < 0)
            v->ndims = d->ndims;
        if (v->ndims != d->ndims)
            fatal_at(d->line, "%s %s with %d dimension%s; it has %d", redim ? "REDIM" : "DIM", d->name, d->ndims,
                     d->ndims == 1 ? "" : "s", v->ndims);
        if (shared)
            v->shared = 1;
        d->var = v;
        return;
    }
    if (same_scope)
        fatal_at(d->line, "array '%s%s' is already defined", d->name, d->suffix);
    v = new_array(s, d->name, t, s->proc ? VK_LOCAL : VK_GLOBAL, d->ndims);
    v->shared = shared;
    v->as_decl = d->as_type != QT_NONE;
    v->udt = d->udt;
    v->persist = persist;
    v->fixlen = fixlen ? fixlen : v->deffix;
    v->is_static = is_const;
    v->open = open;
    if (is_const)
        v->bounds = d->bounds;
    d->var = v;
}

static Expr *int_literal(Sema *s, int line, int64_t v) {
    Expr *e = xcalloc(1, sizeof *e);
    e->kind = EX_NUM;
    e->line = line;
    e->is_int = 1;
    e->ival = v;
    e->lit_type = QT_INTEGER;
    type_expr(s, e);
    return e;
}

/* An array used without a DIM (not under OPTION _EXPLICIT). At module level
 * it has bounds OPTION BASE to 10 in every dimension and is static, or under
 * $DYNAMIC dynamic and allocated just before the statement that first uses
 * it; in a SUB or FUNCTION it is a local array that is not allocated
 * (conformance/arr_implicit, arr_implicit_dynamic, arr_implicit_sub). */
static Var *implicit_array(Sema *s, const char *name, const char *suffix, QType deft, int ndims, int line) {
    reject_gl(name, suffix, line);
    need_plain_name(name, line, "Invalid array name");
    reject_function_name(name, suffix, line);
    need_not_builtin_stem(name, suffix, line);
    if (s->prog->option_explicit)
        return NULL;
    if (ndims > MAX_ARRAY_DIMS)
        fatal_at(line, "array '%s' has more than %d dimensions", name, MAX_ARRAY_DIMS);
    Var *v = new_array(s, name, array_type(s, name, suffix, deft, line), s->proc ? VK_LOCAL : VK_GLOBAL, ndims);
    if (s->proc)
        return v;
    int base = s->cur ? s->cur->base : 0;
    v->bounds = xcalloc((size_t)ndims * 2, sizeof *v->bounds);
    for (int d = 0; d < ndims; d++) {
        v->bounds[2 * d] = base ? int_literal(s, line, base) : NULL;
        v->bounds[2 * d + 1] = int_literal(s, line, 10);
    }
    if (s->cur && s->cur->dyn) {
        s->cur->implicit = xrealloc(s->cur->implicit, (size_t)(s->cur->nimplicit + 1) * sizeof *s->cur->implicit);
        s->cur->implicit[s->cur->nimplicit++] = v;
    } else {
        v->is_static = 1;
    }
    return v;
}

/* name(subscripts): an element of the array v. name() is the element at
 * offset 0, the first in memory, with no check, as qb64pe's arrayreference
 * gives it for an empty index list (conformance/arr_empty_subscripts_*,
 * arr_whole_assign_*). */
static void type_index(Sema *s, Expr *e, Var *v) {
    if (e->nargs == 0) {
        e->kind = EX_INDEX;
        set_from_var(e, v);
        return;
    }
    if (v->ndims < 0)
        v->ndims = e->nargs;
    if (e->nargs != v->ndims)
        fatal_at(e->line, "array '%s' has %d dimension%s, got %d subscript%s", v->name, v->ndims,
                 v->ndims == 1 ? "" : "s", e->nargs, e->nargs == 1 ? "" : "s");
    for (int i = 0; i < e->nargs; i++) {
        if (!e->args[i])
            fatal_at(e->line, "subscript %d of '%s' is missing", i + 1, v->name);
        type_expr(s, e->args[i]);
        sx_need_num(e->args[i], "an array subscript");
    }
    e->kind = EX_INDEX;
    set_from_var(e, v);
    /* an element of a _BIT array is read with getbits() or getubits(): an int64 or a uint64 */
    if (qt_is_bit(v->type))
        e->ct = qt_is_unsigned(v->type) ? CT_ULLONG : CT_LLONG;
}

Var *sx_array(Sema *s, Expr *e, const char *what) {
    if (e->kind != EX_VAR)
        fatal_at(e->line, "%s needs an array name", what);
    Var *v = find_array(s, e->text, e->suffix, e->deft, e->line);
    if (!v)
        fatal_at(e->line, "array '%s%s' is not declared", e->text, e->suffix);
    set_from_var(e, v);
    return v;
}

/* LBOUND/UBOUND of a name that is no array yet: the implicit one-dimensional array. */
Var *sx_array_implicit(Sema *s, Expr *e, const char *what) {
    if (e->kind != EX_VAR)
        fatal_at(e->line, "%s needs an array name", what);
    if (!find_array(s, e->text, e->suffix, e->deft, e->line))
        implicit_array(s, e->text, e->suffix, e->deft, 1, e->line);
    return sx_array(s, e, what);
}

/* ---- expressions ------------------------------------------------------------- */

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

void sx_need_num(Expr *e, const char *what) {
    if (e->qt == QT_STRING || e->qt == QT_UDT)
        fatal_at(e->line, "type mismatch: %s needs a number, got %s", what,
                 e->qt == QT_UDT ? "a TYPE value" : "a string");
}

void sx_need_str(Expr *e, const char *what) {
    if (e->qt != QT_STRING)
        fatal_at(e->line, "type mismatch: %s needs a string, got %s", what,
                 e->qt == QT_UDT ? "a TYPE value" : "a number");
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
    case OP_ANDALSO: return "_ANDALSO"; case OP_ORELSE: return "_ORELSE";
    case OP_NOT: return "NOT"; case OP_NEG: return "-"; case OP_NEGATE: return "_NEGATE";
    case OP_ROOT: return "ROOT";
    default: return "?";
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

/* QB type of an integer operation (qb64pe's "markup"): _INTEGER64, or
 * _UNSIGNED _INTEGER64 when the wider operand has 64 bits and both are
 * unsigned. A float operand rounded with qbr() counts as _INTEGER64. */
static QType int_markup(QType a, Conv ca, QType b, Conv cb) {
    if (ca == CV_QBR) a = QT_INT64;
    if (cb == CV_QBR) b = QT_INT64;
    int bits = qt_bits(a) > qt_bits(b) ? qt_bits(a) : qt_bits(b);
    return bits == 64 && qt_is_unsigned(a) && qt_is_unsigned(b) ? QT_UINT64 : QT_INT64;
}

/* qb64pe's "offset protection": when an operand is an _OFFSET, float
 * operands are rounded with qbr() (except for * with a float, / and ^,
 * which compute in long double and round the result) and the result is an
 * _OFFSET, unsigned unless a signed _OFFSET took part. Comparisons keep
 * their -1/0 LONG result. Returns 1 if it applied. */
static int type_offset_op(Expr *e, int is_rel) {
    Expr *a = e->a, *b = e->b;
    if (!qt_is_offset(a->qt) && !qt_is_offset(b->qt))
        return 0;
    if (e->op == OP_POW)
        fatal_at(e->line, "operator '^' cannot be used with an _OFFSET");
    int fa = qt_is_float(a->qt), fb = qt_is_float(b->qt);
    if (e->op == OP_DIV || (e->op == OP_MUL && (fa || fb))) {
        if (!fa) e->conv_a = CV_LDOUBLE;
        if (!fb) e->conv_b = CV_LDOUBLE;
        e->round_result = 1;
    } else {
        e->conv_a = to_int(a);
        e->conv_b = to_int(b);
    }
    if (is_rel) {
        e->qt = QT_LONG;
        e->ct = CT_INT;
        return 1;
    }
    int is_signed = a->qt == QT_OFFSET || b->qt == QT_OFFSET;
    e->qt = is_signed ? QT_OFFSET : QT_UOFFSET;
    e->ct = e->round_result ? CT_LLONG : ct_max(conv_ct(e->conv_a, a->ct), conv_ct(e->conv_b, b->ct));
    return 1;
}

/* qb64pe writes \ and MOD as C++ / and %, and x86's divide instruction traps
 * on a zero divisor and on the most negative value by -1; qbx.cpp's
 * division_by_zero_handler turns the SIGFPE into the critical error 11
 * (conformance/idiv_zero_*, mod_zero_*, idiv_ovf_*, mod_ovf_*). A divisor
 * that g++ folds (integer literals and CONSTs combined by + - * \ and
 * negation) never traps unless it is 0: by -1, g++ writes \ as a negation
 * that wraps and MOD as 0 (int_div_minus1). Every other divisor, a float
 * one rounded by qbr() included, goes through the runtime's check. */
static DivForm div_form(Expr *e) {
    int64_t v;
    if (!ct_is_int(e->ct))
        return DIV_PLAIN;
    if (e->conv_b != CV_NONE || !const_int(e->b, &v))
        return DIV_CHECKED;
    /* a constant the C type of the divisor does not hold: let the check decide */
    if ((e->b->ct == CT_INT && v != (int32_t)v) || (e->b->ct == CT_UINT && v != (int64_t)(uint32_t)v))
        return DIV_CHECKED;
    if (v == 0)
        return DIV_CHECKED;
    if (v == -1 && (e->ct == CT_INT || e->ct == CT_LLONG))
        return DIV_MINUS1;
    return DIV_PLAIN;
}

static void type_binary_typed(Expr *e) {
    Expr *a = e->a, *b = e->b;
    int is_rel = e->op >= OP_EQ && e->op <= OP_GE;
    if (a->qt == QT_UDT || b->qt == QT_UDT)
        fatal_at(e->line, "type mismatch: '%s' is not defined for TYPE values", op_name(e->op));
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
    int short_circuit = e->op == OP_ANDALSO || e->op == OP_ORELSE;
    if (type_offset_op(e, is_rel)) {
        if (short_circuit)
            e->ct = CT_INT;
        return;
    }
    switch (e->op) {
    case OP_ADD:
    case OP_SUB:
    case OP_MUL:
        e->qt = (qt_is_float(a->qt) || qt_is_float(b->qt)) ? widest_float(a->qt, b->qt)
                                                            : int_markup(a->qt, CV_NONE, b->qt, CV_NONE);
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
    case OP_ROOT:
        e->qt = QT_FLOAT;
        e->ct = CT_LDOUBLE;
        return;
    case OP_IDIV:
    case OP_MOD:
    case OP_AND:
    case OP_OR:
    case OP_XOR:
    case OP_EQV:
    case OP_IMP:
    case OP_ANDALSO:
    case OP_ORELSE:
        e->conv_a = to_int(a);
        e->conv_b = to_int(b);
        e->qt = int_markup(a->qt, e->conv_a, b->qt, e->conv_b);
        /* qb64pe writes -(a && b): a C int, typed as the markup (both _UNSIGNED
         * _INTEGER64 operands give one, so true prints as 18446744073709551615) */
        e->ct = short_circuit ? CT_INT : ct_max(conv_ct(e->conv_a, a->ct), conv_ct(e->conv_b, b->ct));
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

/* Conversion when storing a value into a variable of type t (qb64pe:
 * qbr_float_to_long for targets up to 16 bits, qbr_double_to_long up to
 * 31, qbr from 32 bits up). */
static Conv store_conv(QType t, Expr *v, int line) {
    if (t == QT_UDT || v->qt == QT_UDT) {
        if (t != v->qt)
            fatal_at(line, "type mismatch: assigning %s to %s", v->qt == QT_UDT ? "a TYPE value" : "a value",
                     t == QT_UDT ? "a TYPE variable" : qt_name(t));
        return CV_NONE;
    }
    if (t == QT_STRING) {
        if (v->qt != QT_STRING)
            fatal_at(line, "type mismatch: assigning a number to a string");
        return CV_NONE;
    }
    if (v->qt == QT_STRING)
        fatal_at(line, "type mismatch: assigning a string to a number");
    if (qt_is_int(t) && qt_is_float(v->qt)) {
        if (qt_is_bit(t))
            return CV_QBR;
        int bits = qt_bits(t);
        if (bits <= 16) return CV_QBR_F2L;
        if (bits < 32) return CV_QBR_D2L;
        return CV_QBR;
    }
    return CV_NONE;
}

static void type_args_for_proc(Sema *s, Proc *pr, Expr **args, int nargs, Conv **convs, int **refs, int line) {
    if (nargs != pr->nparams)
        fatal_at(line, "%s %s takes %d argument%s, got %d", pr->is_func ? "FUNCTION" : "SUB", pr->name,
                 pr->nparams, pr->nparams == 1 ? "" : "s", nargs);
    *convs = xcalloc((size_t)(nargs ? nargs : 1), sizeof **convs);
    *refs = xcalloc((size_t)(nargs ? nargs : 1), sizeof **refs);
    for (int i = 0; i < nargs; i++) {
        Expr *a = args[i];
        if (!a)
            fatal_at(line, "argument %d of %s is missing", i + 1, pr->name);
        QType pt = pr->params[i].type;
        if (pr->params[i].is_array) {
            Var *v = a->kind == EX_CALL && a->nargs == 0 ? find_array(s, a->text, a->suffix, a->deft, a->line) : NULL;
            if (!v && a->kind == EX_CALL && a->nargs == 0)
                v = implicit_array(s, a->text, a->suffix, a->deft, 1, a->line);
            if (!v)
                fatal_at(a->line, "argument %d of %s must be an array, written name()", i + 1, pr->name);
            if (v->type != pt || v->udt != pr->params[i].udt || v->fixlen != param_fix(s, &pr->params[i]))
                fatal_at(a->line, "Incorrect array type passed to sub");
            v->passed = 1;
            set_from_var(a, v);
            (*refs)[i] = 1;
            continue;
        }
        type_expr(s, a);
        if (pt == QT_UDT || a->qt == QT_UDT) {
            /* a TYPE is passed by reference only (qb64pe rejects one in parentheses) */
            if (a->qt != pt || a->udt != pr->params[i].udt || !is_lvalue(a))
                fatal_at(a->line, "type mismatch: argument %d of %s needs %s", i + 1, pr->name,
                         type_desc(pt, pr->params[i].udt));
            if (a->paren)
                fatal_at(a->line, "argument %d of %s: a TYPE argument cannot be in parentheses", i + 1, pr->name);
            (*refs)[i] = 1;
            continue;
        }
        if (is_lvalue(a) && !a->paren && a->qt == pt)
            (*refs)[i] = 1;
        else
            (*convs)[i] = store_conv(pt, a, a->line);
    }
}

static void call_proc(Sema *s, Expr *e, Proc *pr) {
    if (!pr->is_func)
        fatal_at(e->line, "SUB %s used as a function", pr->name);
    if (e->suffix[0] && qt_from_suffix(e->suffix) != pr->ret)
        fatal_at(e->line, "FUNCTION %s returns %s; '%s%s' has a different type", pr->name, qt_name(pr->ret),
                 e->text, e->suffix);
    e->kind = EX_CALL;
    e->proc = pr;
    type_args_for_proc(s, pr, e->args, e->nargs, &e->arg_conv, &e->arg_ref, e->line);
    e->qt = pr->ret;
    e->ct = qt_value_ctype(pr->ret);
}

int sx_args(Sema *s, Expr ***pargs, int *pn, const char *kinds, const char *what, int line) {
    int n = *pn, max = kinds_max(kinds), min = kinds_min(kinds);
    if (n > max)
        fatal_at(line, "%s takes at most %d argument%s, got %d", what, max, max == 1 ? "" : "s", n);
    if (n < min)
        fatal_at(line, "%s takes at least %d argument%s, got %d", what, min, min == 1 ? "" : "s", n);
    int skip = max - n, passed = 0, bit = 0, ai = 0;
    Expr **out = xcalloc((size_t)(max ? max : 1), sizeof *out);
    for (int k = 0; k < max; k++) {
        int opt = islower((unsigned char)kinds[k]);
        Expr *a = NULL;
        if (opt && skip > 0)
            skip--;
        else
            a = (*pargs)[ai++];
        if (a) {
            type_expr(s, a);
            if (toupper((unsigned char)kinds[k]) == 'S') {
                if (a->qt != QT_STRING)
                    fatal_at(a->line, "type mismatch: argument %d of %s needs a string", k + 1, what);
            } else if (a->qt == QT_STRING || a->qt == QT_UDT) {
                fatal_at(a->line, "type mismatch: argument %d of %s needs a number", k + 1, what);
            }
        } else if (!opt) {
            fatal_at(line, "argument %d of %s is missing", k + 1, what);
        }
        if (opt) {
            if (a)
                passed |= 1 << bit;
            bit++;
        }
        out[k] = a;
    }
    *pargs = out;
    *pn = max;
    return passed;
}

static void call_builtin(Sema *s, Expr *e, const Builtin *b) {
    e->kind = EX_CALL;
    e->bi = b;
    if (b->type) {
        b->type(s, e);
        return;
    }
    e->passed = sx_args(s, &e->args, &e->nargs, b->args, b->name, e->line);
    e->qt = b->ret;
    e->ct = b->ct ? b->ct : qt_value_ctype(b->ret);
}

static void type_name(Sema *s, Expr *e) {
    if (e->var) { /* preset (SELECT CASE selectors) */
        set_from_var(e, e->var);
        return;
    }
    Var *v = lookup_var(s, e->text, e->suffix, e->deft, e->line);
    if (!v) {
        Proc *pr = find_proc(s, e->text);
        if (pr && pr->is_func) {
            call_proc(s, e, pr);
            return;
        }
        const Builtin *b = builtin_named(e->text, e->suffix);
        if (b) {
            if (!b->bare)
                fatal_at(e->line, "%s needs arguments", b->name);
            call_builtin(s, e, b);
            return;
        }
        v = implicit_var(s, e->text, e->suffix, e->deft, e->line);
    }
    set_from_var(e, v);
}

static void type_call(Sema *s, Expr *e) {
    Var *arr = find_array(s, e->text, e->suffix, e->deft, e->line);
    if (arr) {
        type_index(s, e, arr);
        return;
    }
    Proc *pr = find_proc(s, e->text);
    if (pr) {
        call_proc(s, e, pr);
        return;
    }
    const Builtin *b = builtin_named(e->text, e->suffix);
    if (b) {
        call_builtin(s, e, b);
        return;
    }
    if (e->nargs > 0) {
        Var *v = implicit_array(s, e->text, e->suffix, e->deft, e->nargs, e->line);
        if (v) {
            type_index(s, e, v);
            return;
        }
    }
    fatal_at(e->line, "unknown function or array '%s%s'", e->text, e->suffix);
}

static void type_expr(Sema *s, Expr *e) {
    switch (e->kind) {
    case EX_NUM:
        if (e->wide)
            fatal_at(e->line, "integer literal %s%s is out of range (not supported yet)", e->wide == 2 ? "-" : "",
                     e->littext);
        e->qt = e->lit_type;
        /* qb64pe writes ll/ull after a literal of a 64-bit type and nothing
         * after the others, so a 32-bit one above INT_MAX is a C long, and so
         * is -2147483648&, the negation of the long 2147483648 (int_literal_boundary) */
        if (e->is_int && qt_bits(e->lit_type) == 64)
            e->ct = qt_is_unsigned(e->lit_type) ? CT_ULLONG : CT_LLONG;
        else if (e->is_int)
            e->ct = e->ival >= -INT32_MAX && e->ival <= INT32_MAX ? CT_INT : CT_LLONG;
        else
            e->ct = e->lit_type == QT_FLOAT ? CT_LDOUBLE : CT_DOUBLE;
        return;
    case EX_STR:
        e->qt = QT_STRING;
        e->ct = CT_STR;
        return;
    case EX_VAR:
        type_name(s, e);
        return;
    case EX_UNARY:
        type_expr(s, e->a);
        sx_need_num(e->a, op_name(e->op));
        /* the result type is qb64pe's markup of the operand alone */
        if (qt_is_offset(e->a->qt)) {
            e->qt = e->a->qt;
            e->ct = e->op == OP_NEGATE ? CT_INT : e->a->ct;
        } else if (e->op == OP_NEG) {
            e->qt = qt_is_float(e->a->qt) ? e->a->qt : int_markup(e->a->qt, CV_NONE, e->a->qt, CV_NONE);
            e->ct = e->a->ct;
        } else {
            e->conv_a = to_int(e->a);
            e->qt = int_markup(e->a->qt, e->conv_a, e->a->qt, e->conv_a);
            /* _NEGATE is -(!a), a C int */
            e->ct = e->op == OP_NEGATE ? CT_INT : conv_ct(e->conv_a, e->a->ct);
        }
        return;
    case EX_BINARY:
        type_expr(s, e->a);
        type_expr(s, e->b);
        type_binary_typed(e);
        if (e->op == OP_IDIV || e->op == OP_MOD)
            e->div_form = div_form(e);
        return;
    case EX_CALL:
        type_call(s, e);
        return;
    case EX_INDEX:
        return;
    case EX_FIELD:
        type_field(s, e);
        return;
    }
}

void sx_expr(Sema *s, Expr *e) {
    type_expr(s, e);
}

int sx_in_proc(Sema *s) {
    return s->proc != NULL;
}

/* A variable that is assigned to: a FUNCTION's own name inside it is its
 * result variable. */
void sx_target(Sema *s, Expr *t) {
    sx_target_as(s, t, "Expected variable");
}

void sx_target_as(Sema *s, Expr *t, const char *bare_msg) {
    if (t->kind == EX_CALL) {
        Var *v = find_array(s, t->text, t->suffix, t->deft, t->line);
        if (!v && t->nargs > 0)
            v = implicit_array(s, t->text, t->suffix, t->deft, t->nargs, t->line);
        if (!v)
            fatal_at(t->line, "array '%s%s' is not declared", t->text, t->suffix);
        type_index(s, t, v);
        return;
    }
    if (t->kind == EX_FIELD) {
        type_field(s, t);
        return;
    }
    if (t->kind != EX_VAR)
        fatal_at(t->line, "expected a variable");
    Proc *pr = s->proc;
    if (pr && pr->is_func && !strcmp(t->text, pr->name) &&
        (!t->suffix[0] || qt_from_suffix(t->suffix) == pr->ret)) {
        t->var = pr->result;
    } else {
        Var *v = lookup_var(s, t->text, t->suffix, t->deft, t->line);
        if (v && v->kind == VK_CONST)
            fatal_at(t->line, "cannot assign to CONST '%s'", t->text);
        if (!v) {
            need_not_builtin_target(t->text, t->suffix, t->line, bare_msg);
            Proc *other = find_proc(s, t->text);
            if (other)
                fatal_at(t->line, "cannot assign to %s %s outside it", other->is_func ? "FUNCTION" : "SUB",
                         other->name);
            v = implicit_var(s, t->text, t->suffix, t->deft, t->line);
        }
        t->var = v;
    }
    set_from_var(t, t->var);
}

void sx_ref(Sema *s, Expr *t, const char *msg) {
    if (t->kind == EX_VAR) {
        Var *v = lookup_var(s, t->text, t->suffix, t->deft, t->line);
        if (v && v->kind == VK_CONST)
            fatal_at(t->line, "%s", msg);
    } else if (t->kind == EX_CALL) {
        if (!find_array(s, t->text, t->suffix, t->deft, t->line) && (find_proc(s, t->text) || builtin_named(t->text, t->suffix)))
            fatal_at(t->line, "%s", msg);
    } else if (t->kind != EX_FIELD) {
        fatal_at(t->line, "%s", msg);
    }
    sx_target_as(s, t, msg);
}

/* ---- labels ------------------------------------------------------------------- */

static Label *find_label(Label *l, const char *name);

/* The DATA offset a RESTORE label stands for. A RESTORE label has no scope:
 * the current SUB's labels, then the module's, then any SUB's. */
size_t sx_data_label(Sema *s, const char *name, int line) {
    Label *l = NULL;
    if (s->proc)
        l = find_label(s->proc->labels, name);
    if (!l)
        l = find_label(s->prog->labels, name);
    for (Proc *p = s->prog->procs; !l && p; p = p->next)
        l = find_label(p->labels, name);
    if (!l)
        fatal_at(line, "label '%s' is not defined", name);
    return l->data_pos;
}

void sx_uses_data(Sema *s) {
    s->prog->uses_data = 1;
}

static Label **label_list(Sema *s) {
    return s->proc ? &s->proc->labels : &s->prog->labels;
}

static Label *find_label(Label *l, const char *name) {
    for (; l; l = l->next)
        if (!strcmp(l->name, name))
            return l;
    return NULL;
}

static void collect_labels(Sema *s, Block *b);

static void collect_stmt_labels(Sema *s, Stmt *st) {
    switch (st->kind) {
    case ST_LABEL: {
        Label **list = label_list(s);
        if (find_label(*list, st->label))
            fatal_at(st->line, "duplicate label '%s'", st->label);
        Label *l = xcalloc(1, sizeof *l);
        l->name = st->label;
        l->line = st->line;
        l->data_pos = (size_t)st->mode;
        l->next = *list;
        *list = l;
        st->lab = l;
        return;
    }
    case ST_IF:
        for (int i = 0; i < st->nconds; i++)
            collect_labels(s, &st->blocks[i]);
        if (st->else_block)
            collect_labels(s, st->else_block);
        return;
    case ST_FOR:
    case ST_DO:
        collect_labels(s, st->body);
        return;
    case ST_SELECT:
        if (st->body)
            collect_labels(s, st->body);
        for (int i = 0; i < st->ncases; i++)
            collect_labels(s, &st->cases[i].body);
        return;
    default:
        return;
    }
}

static void collect_labels(Sema *s, Block *b) {
    for (int i = 0; i < b->n; i++)
        collect_stmt_labels(s, b->v[i]);
}

static Label *use_label(Label *list, const char *name, int line, const char *where) {
    Label *l = find_label(list, name);
    if (!l)
        fatal_at(line, "label '%s' is not defined%s", name, where);
    l->used = 1;
    return l;
}

/* ---- statements ----------------------------------------------------------------- */

static void sema_block(Sema *s, Block *b);

/* ---- CONST folding, for redefinitions ---------------------------------------------
 * qb64pe's CONST prepass accepts a second CONST of a name in the same scope when the new
 * value equals the stored one (a warning only; the first definition stays), and otherwise
 * reports "Name already in use". The value is stored in the one slot of the new constant's
 * kind, and the comparison reads the same slot of the old constant (0 or empty if the old
 * one used another slot). A float is rounded to 19 digits and, if whole and below 1E19, held
 * as an integer (const_fold; conformance/const_redef*.bas, errors/const_redef_*.bas). */

typedef struct {
    int cls;
    int64_t i;
    long double f;
    int tiny; /* f is 0 because a literal underflowed this host's long double: its sign, else 0 */
    const char *s;
    size_t len;
} CEval;

/* A float literal with a nonzero digit in its mantissa. */
static int has_nonzero_digit(const char *t) {
    for (; *t && *t != 'E' && *t != 'e' && *t != 'D' && *t != 'd'; t++)
        if (*t >= '1' && *t <= '9')
            return 1;
    return 0;
}

static int has_root(const Expr *e);
static int64_t cqbr(long double f);
static int ceval_in_root; /* evaluating an operand of ROOT */

static int ceval(Expr *e, CEval *r) {
    CEval a, b;
    int ok;
    r->tiny = 0;
    switch (e->kind) {
    case EX_NUM:
        if (e->is_int) {
            /* qb64pe's const_eval negates in Unary, which makes any integer an _INTEGER64:
             * CONST c = -1~% is -1 (literal_narrow_suffix) */
            r->cls = qt_is_unsigned(e->qt) && !e->negated ? CK_UINT : CK_INT;
            r->i = e->ival;
        } else {
            r->cls = CK_FLT;
            r->f = strtold(e->ctext, NULL);
            /* x87 holds 1E-400 as a nonzero value that reads back as -0 or 0 as a double; a host
             * whose long double is a double underflows it to zero, so the fold remembers the sign
             * and that the value was not zero (const_float_range) */
            if (r->f == 0 && has_nonzero_digit(e->ctext))
                r->tiny = e->ctext[0] == '-' ? -1 : 1;
        }
        return 1;
    case EX_STR:
        r->cls = CK_STR;
        r->s = e->text;
        r->len = e->len;
        return 1;
    case EX_VAR: {
        ConstVal *c = e->var && e->var->kind == VK_CONST ? e->var->cv : NULL;
        if (!c)
            return 0;
        r->cls = c->cls;
        r->i = c->cls == CK_UINT ? (int64_t)c->u : c->i;
        r->f = c->f;
        r->tiny = c->cls == CK_FLT ? c->tiny : 0;
        r->s = c->s;
        r->len = c->len;
        return 1;
    }
    case EX_UNARY:
        if (!ceval(e->a, &a) || a.cls == CK_STR)
            return 0;
        if (e->op == OP_NEG) {
            *r = a;
            if (a.cls == CK_FLT) {
                r->f = -a.f;
                r->tiny = -a.tiny;
            } else {
                r->cls = CK_INT;
                r->i = (int64_t)(0 - (uint64_t)a.i);
            }
            return 1;
        }
        if (e->op == OP_NOT && a.cls != CK_FLT) {
            *r = a;
            r->i = ~a.i;
            return 1;
        }
        return 0;
    case EX_BINARY:
        ceval_in_root += e->op == OP_ROOT;
        ok = ceval(e->a, &a) && ceval(e->b, &b);
        ceval_in_root -= e->op == OP_ROOT;
        if (!ok)
            return 0;
        if (a.cls == CK_STR || b.cls == CK_STR) {
            if (e->op != OP_ADD || a.cls != b.cls)
                return 0;
            char *t = xmalloc(a.len + b.len + 1);
            memcpy(t, a.s, a.len);
            memcpy(t + a.len, b.s, b.len);
            t[a.len + b.len] = 0;
            r->cls = CK_STR;
            r->s = t;
            r->len = a.len + b.len;
            return 1;
        }
        if (e->op == OP_ROOT) {
            /* qb64pe const_eval, Exponent: on the _FLOAT values, which for an integer literal
             * is its _INTEGER64 value (elementGetNumericValue: floating = integral) */
            long double x = a.cls == CK_FLT ? a.f : (long double)a.i;
            long double y = b.cls == CK_FLT ? b.f : (long double)b.i;
            long double sig = 1, ex;
            if (x < 0 && y >= 1) {
                sig = -1;
                x = -x;
            }
            ex = 1.0L / y;
            if (ex != floorl(ex) && y < 1) {
                sig = x > 0 ? 1 : x < 0 ? -1 : 0;
                x = fabsl(x);
            }
            r->cls = CK_FLT;
            r->f = sig * powl(x, ex);
            return 1;
        }
        if (e->op == OP_POW && (ceval_in_root || has_root(e))) {
            /* folded only beside ROOT, which must fold: const_eval's ^ is on the _FLOAT values
             * when either is a float, else on the integers, stored back as an _INTEGER64 */
            if (a.cls == CK_FLT || b.cls == CK_FLT) {
                long double x = a.cls == CK_FLT ? a.f : (long double)a.i;
                long double y = b.cls == CK_FLT ? b.f : (long double)b.i;
                if (x < 0 && y != floorl(y))
                    return 0;
                r->cls = CK_FLT;
                r->f = powl(x, y);
                return 1;
            }
            long double x = a.cls == CK_UINT ? (long double)(uint64_t)a.i : (long double)a.i;
            long double y = b.cls == CK_UINT ? (long double)(uint64_t)b.i : (long double)b.i;
            r->cls = a.cls == CK_UINT || b.cls == CK_UINT ? CK_UINT : CK_INT;
            r->i = cqbr(powl(x, y));
            return 1;
        }
        if (a.cls == CK_FLT || b.cls == CK_FLT || e->op == OP_DIV) {
            if (e->op != OP_ADD && e->op != OP_SUB && e->op != OP_MUL && e->op != OP_DIV)
                return 0;
            long double x = a.cls == CK_FLT ? a.f : a.cls == CK_UINT ? (long double)(uint64_t)a.i : (long double)a.i;
            long double y = b.cls == CK_FLT ? b.f : b.cls == CK_UINT ? (long double)(uint64_t)b.i : (long double)b.i;
            if (e->op == OP_DIV && y == 0)
                return 0;
            r->cls = CK_FLT;
            r->f = e->op == OP_ADD ? x + y : e->op == OP_SUB ? x - y : e->op == OP_MUL ? x * y : x / y;
            return 1;
        }
        r->cls = a.cls == CK_UINT && b.cls == CK_UINT ? CK_UINT : CK_INT;
        switch (e->op) {
        case OP_ADD: r->i = (int64_t)((uint64_t)a.i + (uint64_t)b.i); return 1;
        case OP_SUB: r->i = (int64_t)((uint64_t)a.i - (uint64_t)b.i); return 1;
        case OP_MUL: r->i = (int64_t)((uint64_t)a.i * (uint64_t)b.i); return 1;
        case OP_IDIV:
        case OP_MOD:
            if (!b.i || (a.i == INT64_MIN && b.i == -1) || r->cls == CK_UINT)
                return 0;
            r->i = e->op == OP_IDIV ? a.i / b.i : a.i % b.i;
            return 1;
        case OP_AND: r->i = a.i & b.i; return 1;
        case OP_OR: r->i = a.i | b.i; return 1;
        case OP_XOR: r->i = a.i ^ b.i; return 1;
        default: return 0;
        }
    default:
        return 0;
    }
}

/* qb64pe hands the value of a CONST expression on as text, _TOSTR$ of a _FLOAT (libqb
 * qbs__tostr: "%.19LG"), and reads the type and value back from that text. */
static long double round19(long double f) {
    char buf[64];
    if (!isfinite(f))
        return f;
    snprintf(buf, sizeof buf, "%.19Lg", f);
    return strtold(buf, NULL);
}

/* libqb's qbr (x87 FISTP, ties to even) as the _FLOAT to _INTEGER64 store of the prepass does it:
 * from 2^63 up the result is taken from f - 2^63 with the top bit set; out of range it is
 * INT64_MIN (runtime/core/qbrt.h qbrt_qbr). */
static int64_t cqbr(long double f) {
    int big = 0;
    if (f > 9223372036854775807.0L) {
        big = 1;
        f -= 9223372036854775808.0L;
    }
    int64_t i;
    if (isnan(f) || f >= 9223372036854775808.0L || f < -9223372036854775808.0L)
        i = INT64_MIN;
    else {
        i = (int64_t)f;
        long double d = f - (long double)i;
        if (d > 0.5L || (d == 0.5L && (i & 1)))
            i++;
        else if (d < -0.5L || (d == -0.5L && (i & 1)))
            i--;
    }
    return big ? (int64_t)((uint64_t)i | 0x8000000000000000u) : i;
}

/* The slots qb64pe's prepass stores for a constant of the given suffix type (QT_NONE: none);
 * NULL if the expression is not one ceval folds. A float is rounded to 19 significant digits;
 * if the text then has no '.' or exponent (whole, below 1E19) it reads back as an integer with
 * the saturation of VAL (a literal such as 9.3E18 is INT64_MAX). */
static ConstVal *const_fold(Expr *v, QType sfx) {
    CEval r;
    if (!ceval(v, &r))
        return NULL;
    /* an infinite ROOT result (4 ROOT 0) is the text INF, which reads back as 0 (const_root) */
    if (r.cls == CK_FLT && isinf(r.f) && has_root(v))
        r.f = 0;
    if (r.cls == CK_FLT) {
        r.f = round19(r.f);
        int whole = !r.tiny && isfinite(r.f) && r.f > -1e19L && r.f < 1e19L &&
                    (r.f >= 9223372036854775808.0L || r.f < -9223372036854775808.0L ||
                     (long double)(int64_t)r.f == r.f);
        if (whole) {
            r.i = r.f >= 9223372036854775808.0L ? INT64_MAX : r.f < -9223372036854775808.0L ? INT64_MIN : (int64_t)r.f;
            r.f = (long double)r.i;
            r.cls = CK_INT;
        }
    }
    int cls;
    if (sfx == QT_NONE) {
        cls = r.cls;
    } else if (sfx == QT_STRING) {
        cls = CK_STR;
    } else {
        cls = qt_is_float(sfx) ? CK_FLT : qt_is_unsigned(sfx) ? CK_UINT : CK_INT;
    }
    if ((cls == CK_STR) != (r.cls == CK_STR))
        return NULL;
    ConstVal *c = xcalloc(1, sizeof *c);
    c->cls = cls;
    if (cls == CK_STR) {
        c->s = (char *)r.s;
        c->len = r.len;
        return c;
    }
    /* qb64pe's prepass converts an unsigned value to float through _INTEGER64
     * (constval## = constval&&): CONST a# = 18446744073709551615~&& is -1 (const_big_unsigned) */
    long double f = r.cls == CK_FLT ? r.f : (long double)r.i;
    int64_t i = r.i;
    if (r.cls == CK_FLT)
        i = cqbr(f);
    if (cls == CK_FLT) {
        c->f = f;
        c->tiny = r.cls == CK_FLT ? r.tiny : 0;
    }
    else if (cls == CK_UINT)
        c->u = (uint64_t)i;
    else
        c->i = i;
    return c;
}

/* Whether the text qb64pe holds a folded float CONST as ("%.19LG", const_fold) has an
 * exponent or is INF; an underflowed value is one x87 holds with an exponent (1E-400). */
static int float_text_has_exp(const ConstVal *c) {
    char buf[64];
    if (c->tiny || !isfinite(c->f))
        return 1;
    snprintf(buf, sizeof buf, "%.19LG", c->f);
    return strchr(buf, 'E') != NULL;
}

static int const_equal(const ConstVal *old, const ConstVal *nw) {
    switch (nw->cls) {
    case CK_STR: return old->cls == CK_STR && old->len == nw->len && !memcmp(old->s, nw->s, nw->len);
    case CK_FLT: return old->f == nw->f;
    case CK_UINT: return old->u == nw->u;
    default: return old->i == nw->i;
    }
}

static int has_root(const Expr *e) {
    if (!e)
        return 0;
    if (e->kind == EX_BINARY)
        return e->op == OP_ROOT || has_root(e->a) || has_root(e->b);
    return e->kind == EX_UNARY && has_root(e->a);
}

/* An operator qb64pe's CONST evaluator (const_eval.bas) does not know, or NULL */
static const char *const_unknown_op(Expr *e) {
    if (!e)
        return NULL;
    if ((e->kind == EX_UNARY || e->kind == EX_BINARY) &&
        (e->op == OP_ANDALSO || e->op == OP_ORELSE || e->op == OP_NEGATE))
        return op_name(e->op);
    const char *r = NULL;
    if (e->kind == EX_UNARY || e->kind == EX_BINARY) {
        r = const_unknown_op(e->a);
        if (!r && e->kind == EX_BINARY)
            r = const_unknown_op(e->b);
    } else if (e->kind == EX_CALL) {
        for (int i = 0; i < e->nargs && !r; i++)
            r = const_unknown_op(e->args[i]);
    }
    return r;
}

static void sema_const(Sema *s, Stmt *st) {
    for (int i = 0; i < st->ndecls; i++) {
        DimDecl *d = &st->decls[i];
        Expr *v = st->args[i];
        need_not_builtin(d->name, d->suffix, d->line, "Invalid name");
        const char *bad = const_unknown_op(v);
        if (bad)
            fatal_at(d->line, "%s cannot be used in a CONST", bad);
        type_expr(s, v);
        Var *old = find_const(s, d->name);
        if (old && (old->owner == s->proc)) {
            ConstVal *nw = const_fold(v, d->suffix[0] ? qt_from_suffix(d->suffix) : QT_NONE);
            if (!old->cv || !nw)
                fatal_at(d->line, "CONST '%s' is already defined (its value or the new one is not a constant expression qbooster can fold)", d->name);
            if (!const_equal(old->cv, nw))
                fatal_at(d->line, "CONST '%s' is already defined with a different value", d->name);
            st->arg_conv = xrealloc(st->arg_conv, (size_t)(i + 1) * sizeof *st->arg_conv);
            st->arg_conv[i] = CV_NONE;
            continue;
        }
        QType t;
        if (d->suffix[0])
            t = qt_from_suffix(d->suffix);
        else if (v->qt == QT_STRING)
            t = QT_STRING;
        else if (qt_is_int(v->qt) && ((v->kind == EX_NUM && v->negated) || (v->kind == EX_UNARY && v->op == OP_NEG)))
            t = QT_INT64; /* ceval: a negated integer is _INTEGER64 */
        else
            t = qt_is_int(v->qt) ? (qt_is_unsigned(v->qt) ? QT_UINT64 : QT_INT64) : QT_DOUBLE;
        ConstVal *cv = const_fold(v, d->suffix[0] ? t : QT_NONE);
        if (!cv && has_root(v))
            fatal_at(d->line, "ROOT needs operands qbooster can fold: numbers and CONSTs");
        if (!d->suffix[0] && cv && cv->cls == CK_INT && t == QT_DOUBLE) {
            /* a whole float reads back from qb64pe's text as an integer: _INTEGER64
             * (conformance/const_float_whole.bas) */
            Expr *lit = xcalloc(1, sizeof *lit);
            lit->kind = EX_NUM;
            lit->line = v->line;
            lit->is_int = 1;
            lit->ival = cv->i;
            lit->lit_type = QT_INT64;
            type_expr(s, lit);
            v = st->args[i] = lit;
            t = QT_INT64;
        } else if (!d->suffix[0] && cv && cv->cls == CK_FLT && t == QT_DOUBLE && float_text_has_exp(cv)) {
            /* qb64pe's _TOSTR$ of a _FLOAT writes its exponent as F ("1F-05"), which reads
             * back as a _FLOAT (conformance/const_float_exp.bas) */
            t = QT_FLOAT;
        }
        Var *c = new_var(s, d->name, t, VK_CONST);
        c->init = v;
        c->cv = cv;
        st->arg_conv = xrealloc(st->arg_conv, (size_t)(i + 1) * sizeof *st->arg_conv);
        st->arg_conv[i] = store_conv(t, v, d->line);
    }
}

static Expr *sel_ref(Stmt *st) {
    Expr *e = xcalloc(1, sizeof *e);
    e->kind = EX_VAR;
    e->line = st->line;
    e->var = st->sel_var;
    e->text = st->sel_var->name;
    return e;
}

static Expr *case_cmp(Sema *s, Stmt *st, Op op, Expr *value, int line) {
    Expr *e = xcalloc(1, sizeof *e);
    e->kind = EX_BINARY;
    e->line = line;
    e->op = op;
    e->a = sel_ref(st);
    e->b = value;
    type_expr(s, e->a);
    type_expr(s, value);
    type_binary_typed(e);
    QType t = st->sel_var->type;
    if (qt_is_float(t)) {
        /* qb64pe casts each CASE value to the selector's type */
        e->conv_a = CV_NONE;
        e->conv_b = t == QT_SINGLE ? CV_FLOAT : t == QT_DOUBLE ? CV_DOUBLE : CV_LDOUBLE;
    }
    return e;
}

static void sema_select(Sema *s, Stmt *st) {
    type_expr(s, st->sel);
    if (st->sel->qt == QT_UDT)
        fatal_at(st->line, "type mismatch: SELECT CASE of a TYPE value");
    QType t = st->sel->qt;
    /* qb64pe compares a variable in place, so a CASE expression's FUNCTION or an EVERYCASE body
     * that changes it changes the later tests (select_case_live, everycase), and copies anything
     * else into an int32, uint32, int64 or uint64 temporary, so 40000% and an _UNSIGNED INTEGER
     * element compare as 32-bit values (literal_narrow_suffix) */
    int in_place = st->sel->kind == EX_VAR && st->sel->var && st->sel->var->kind != VK_CONST;
    if (in_place) {
        st->sel_var = st->sel->var;
    } else {
        if (qt_is_int(t) && !qt_is_offset(t) && qt_bits(t) <= 32)
            t = qt_is_unsigned(t) ? QT_ULONG : QT_LONG;
        char name[32];
        snprintf(name, sizeof name, "$SEL%d", ++s->uid);
        Var *v = new_var(s, name, t, s->proc ? VK_LOCAL : VK_GLOBAL);
        snprintf(name, sizeof name, "SEL%d", s->uid);
        v->cname = xstrdup(name);
        st->sel_var = v;
        st->conv_value = store_conv(t, st->sel, st->line);
    }
    for (int i = 0; i < st->ncases; i++) {
        CaseClause *c = &st->cases[i];
        for (int j = 0; j < c->nitems; j++) {
            CaseItem *it = &c->items[j];
            if (it->kind == 0) {
                it->c1 = case_cmp(s, st, OP_EQ, it->a, c->line);
            } else if (it->kind == 1) {
                it->c1 = case_cmp(s, st, OP_GE, it->a, c->line);
                it->c2 = case_cmp(s, st, OP_LE, it->b, c->line);
            } else {
                it->c1 = case_cmp(s, st, it->op, it->a, c->line);
            }
        }
        sema_block(s, &c->body);
    }
}

/* Keywords of statements that are not implemented yet. */
static int unsupported_keyword(const char *w) {
    static const char *const words[] = {
        "INPUT", "DATA", "READ", "RESTORE", "SCREEN", "CLS", "LOCATE", "COLOR",
        "BEEP", "SOUND", "PLAY", "SWAP", "WRITE", "GET",
        "SEEK", "NAME", "CHAIN", "RUN", "LINE", "PSET", "CIRCLE", "PAINT",
        "DRAW", "VIEW", "WINDOW", "PALETTE", "LPRINT", "DEF", "ON",
        NULL};
    for (int i = 0; words[i]; i++)
        if (!strcmp(words[i], w))
            return 1;
    return 0;
}

static void sema_stmt_inner(Sema *s, Stmt *st);

static void sema_stmt(Sema *s, Stmt *st) {
    Stmt *prev = s->cur;
    s->cur = st;
    sema_stmt_inner(s, st);
    s->cur = prev;
}

static void sema_stmt_inner(Sema *s, Stmt *st) {
    st->in_proc = s->proc != NULL;
    switch (st->kind) {
    case ST_DIM: {
        /* STATIC, and every DIM of a SUB ... STATIC, keeps its variables across calls */
        int persist = st->static_decl || (s->proc && s->proc->all_static);
        for (int i = 0; i < st->ndecls; i++) {
            if (st->decls[i].member)
                redim_member(s, &st->decls[i]);
            else if (st->decls[i].ndims)
                declare_array(s, &st->decls[i], st->shared, st->mode, persist, st->dyn);
            else
                declare(s, &st->decls[i], st->shared, persist);
        }
        return;
    }
    case ST_TYPE:
        if (!st->udt->resolved)
            sema_type(s, st->udt);
        return;
    case ST_SHARED:
        sema_shared(s, st);
        return;
    case ST_CONST:
        sema_const(s, st);
        return;
    case ST_PRINT:
        if (st->a) {
            type_expr(s, st->a);
            sx_need_num(st->a, "PRINT #");
        }
        if (st->ufmt) {
            type_expr(s, st->ufmt);
            if (st->ufmt->qt != QT_STRING)
                fatal_at(st->line, "the PRINT USING format must be a string");
        }
        for (int i = 0; i < st->nitems; i++)
            if (st->items[i].e) {
                type_expr(s, st->items[i].e);
                if (st->items[i].e->qt == QT_UDT)
                    fatal_at(st->line, "type mismatch: PRINT of a TYPE value");
                /* qb64pe prints an item that is a TAB or SPC call outside the format */
                if (st->ufmt && i >= st->ufirst && st->items[i].e->kind == EX_CALL && st->items[i].e->bi &&
                    (!strcmp(st->items[i].e->bi->name, "TAB") || !strcmp(st->items[i].e->bi->name, "SPC")))
                    fatal_at(st->line, "%s in PRINT USING is not supported yet", st->items[i].e->bi->name);
            }
        return;
    case ST_ASSIGN:
        sx_target_as(s, st->target, st->target->kind == EX_VAR ? assign_builtin_msg(st->target) : NULL);
        type_expr(s, st->value);
        if ((st->target->qt == QT_UDT || st->value->qt == QT_UDT) &&
            (st->target->qt != st->value->qt || st->target->udt != st->value->udt))
            fatal_at(st->line, "type mismatch: assigning %s to %s", type_desc(st->value->qt, st->value->udt),
                     type_desc(st->target->qt, st->target->udt));
        st->conv_value = store_conv(st->target->qt, st->value, st->line);
        return;
    case ST_IF:
        for (int i = 0; i < st->nconds; i++) {
            type_expr(s, st->conds[i]);
            sx_need_num(st->conds[i], "IF");
            sema_block(s, &st->blocks[i]);
        }
        if (st->else_block)
            sema_block(s, st->else_block);
        return;
    case ST_FOR:
        sx_target_as(s, st->var, "Unsupported variable used in FOR statement");
        if (qt_is_bit(st->var->qt))
            fatal_at(st->line, "Unsupported variable used in FOR statement");
        if (st->var->kind == EX_INDEX || st->var->kind == EX_FIELD)
            fatal_at(st->line, "a FOR counter cannot be an array element or a TYPE element");
        if (st->var->qt == QT_STRING || st->var->qt == QT_UDT)
            fatal_at(st->line, "FOR needs a numeric variable");
        if (st->var->var->kind == VK_RESULT)
            fatal_at(st->line, "a FUNCTION's result cannot be a FOR counter");
        type_expr(s, st->start);
        type_expr(s, st->limit);
        sx_need_num(st->start, "FOR");
        sx_need_num(st->limit, "FOR");
        if (st->step) {
            type_expr(s, st->step);
            sx_need_num(st->step, "STEP");
        }
        sema_block(s, st->body);
        return;
    case ST_DO:
        if (st->cond) {
            type_expr(s, st->cond);
            sx_need_num(st->cond, st->until ? "UNTIL" : "WHILE");
        }
        sema_block(s, st->body);
        return;
    case ST_SELECT:
        sema_select(s, st);
        return;
    case ST_CALL: {
        Proc *pr = find_proc(s, st->name);
        if (!pr) {
            reject_gl(st->name, "", st->line);
            if (unsupported_keyword(st->name))
                fatal_at(st->line, "unsupported statement '%s'", st->name);
            fatal_at(st->line, "SUB '%s' is not defined", st->name);
        }
        if (pr->is_func)
            fatal_at(st->line, "FUNCTION %s called as a SUB", pr->name);
        st->proc = pr;
        type_args_for_proc(s, pr, st->args, st->nargs, &st->arg_conv, &st->arg_ref, st->line);
        return;
    }
    case ST_LABEL:
        return;
    case ST_GOTO:
        st->lab = use_label(*label_list(s), st->label, st->line, s->proc ? " in this SUB or FUNCTION" : "");
        return;
    case ST_GOSUB:
        st->lab = use_label(*label_list(s), st->label, st->line, s->proc ? " in this SUB or FUNCTION" : "");
        st->proc = s->proc;
        st->uid = ++s->prog->ngosubs;
        s->prog->gosubs = xrealloc(s->prog->gosubs, (size_t)s->prog->ngosubs * sizeof *s->prog->gosubs);
        s->prog->gosubs[s->prog->ngosubs - 1] = st;
        return;
    case ST_ON:
        type_expr(s, st->value);
        sx_need_num(st->value, "ON");
        for (int i = 0; i < st->ntargets; i++)
            sema_stmt(s, st->targets[i]);
        return;
    case ST_RETURN:
        if (st->label) {
            if (s->proc)
                fatal_at(st->line, "RETURN with a label is not allowed inside a SUB or FUNCTION");
            st->lab = use_label(s->prog->labels, st->label, st->line, "");
            st->lab->err_target = 1;
        } else if (s->proc) {
            s->proc->has_return = 1;
        } else {
            s->prog->main_has_return = 1;
        }
        st->proc = s->proc;
        return;
    case ST_EXIT:
        return;
    case ST_ONERROR:
        if (st->label[0]) {
            Label *l = use_label(s->prog->labels, st->label, st->line, " at module level");
            if (!l->handler)
                l->handler = ++s->prog->nhandlers;
            st->lab = l;
        }
        return;
    case ST_RESUME:
        if (s->proc)
            fatal_at(st->line, "RESUME is only supported at module level (in the error handler)");
        if (!st->resume_next && !st->resume_retry)
            st->lab = use_label(s->prog->labels, st->label, st->line, "");
        return;
    case ST_END:
        if (st->value) {
            type_expr(s, st->value);
            sx_need_num(st->value, "END");
        }
        return;
    case ST_SYSTEM:
        if (st->value) {
            type_expr(s, st->value);
            sx_need_num(st->value, "SYSTEM");
        }
        return;
    case ST_STOP:
        if (st->value) {
            type_expr(s, st->value);
            sx_need_num(st->value, "STOP");
        }
        return;
    case ST_EXT:
        if (st->def->sema) {
            st->def->sema(s, st);
        } else {
            st->mode = sx_args(s, &st->args, &st->nargs, st->def->args, st->def->kw, st->line);
        }
        return;
    }
}

static void sema_block(Sema *s, Block *b) {
    for (int i = 0; i < b->n; i++)
        sema_stmt(s, b->v[i]);
}

static void sema_proc(Sema *s, Proc *pr) {
    s->proc = pr;
    s->ltail = NULL;
    for (int i = 0; i < pr->nparams; i++) {
        Param *pa = &pr->params[i];
        int as = pa->suffix[1] == 1;
        need_not_builtin(pa->name, as ? "" : pa->suffix, pa->line, "Invalid name");
        /* qb64pe (source/qb64pe.bas, 'conflict with variable?'): two names of one scope
         * clash when both are AS-declared or both have the same type; a suffix, a
         * DEFtype or SINGLE gives the type of the rest. Arrays and scalars are apart. */
        for (int j = 0; j < i; j++) {
            Param *pb = &pr->params[j];
            if (!strcmp(pb->name, pa->name) && !pb->is_array == !pa->is_array &&
                ((pb->suffix[1] == 1 && as) || (pb->type == pa->type && pb->udt == pa->udt)))
                fatal_at(pa->line, "Name already in use (%s)", pa->name);
        }
        /* qb64pe accepts one, but the C++ it generates for it does not compile */
        if (qt_is_bit(pa->type))
            fatal_at(pa->line, "a _BIT parameter is not supported ('%s')", pa->name);
        Var *v = pa->is_array ? new_array(s, pa->name, pa->type, VK_PARAM, -1) : new_var(s, pa->name, pa->type, VK_PARAM);
        v->deffix = param_fix(s, pa);
        if (pa->is_array)
            v->fixlen = pa->deffix;
        v->as_decl = as;
        v->udt = pa->udt;
        pa->var = v;
    }
    if (pr->is_func) {
        Var *r = xcalloc(1, sizeof *r);
        r->name = pr->name;
        r->type = pr->ret;
        r->deffix = pr->retfix;
        r->kind = VK_RESULT;
        r->owner = pr;
        r->cname = xstrdup("RES");
        pr->result = r;
    }
    sema_block(s, &pr->body);
    s->proc = NULL;
}

/* _MEM is a TYPE the runtime defines (qbrt_mem; docs/adr/1015-mem.md): its
 * elements are the members of libqb's mem_block that a program may read. */
static void install_mem_udt(Program *prog) {
    static const struct {
        const char *name, *cname;
        QType type;
    } elements[] = {{"OFFSET", "offset", QT_OFFSET},
                    {"SIZE", "size", QT_OFFSET},
                    {"TYPE", "type", QT_OFFSET},
                    {"ELEMENTSIZE", "elementsize", QT_OFFSET},
                    {"IMAGE", "image", QT_LONG},
                    {"SOUND", "sound", QT_LONG}};
    int n = (int)(sizeof elements / sizeof *elements);
    Udt *u = xcalloc(1, sizeof *u);
    u->name = xstrdup("_MEM");
    u->cname = xstrdup(QBOOSTER_RT_PREFIX "mem");
    u->fields = xcalloc((size_t)n, sizeof *u->fields);
    for (int i = 0; i < n; i++) {
        Field *f = &u->fields[i];
        f->name = xstrdup(elements[i].name);
        f->cname = xstrdup(elements[i].cname);
        f->type = elements[i].type;
        f->count = 1;
    }
    u->nfields = n;
    u->resolved = 1;
    u->builtin = 1;
    u->next = prog->udts;
    prog->udts = u;
}

Udt *sx_mem_udt(Sema *s) {
    return need_udt(s, "_MEM", 0);
}

void sx_use_mem_lock(Sema *s) {
    if (s->proc)
        s->proc->uses_mem_lock = 1;
}

SemaResult sema_program(Program *prog) {
    Sema s;
    memset(&s, 0, sizeof s);
    s.prog = prog;
    if (!prog->console_only)
        prog->windowed = 1; /* a window and no console (conformance/win_noconsole*.bas) */
    install_mem_udt(prog);
    for (Proc *p = prog->procs; p; p = p->next) {
        for (Proc *q = p->next; q; q = q->next)
            if (!strcmp(p->name, q->name))
                fatal_at(q->line, "%s is already defined", q->name);
        for (int i = 0; i < p->nparams; i++) {
            Param *pa = &p->params[i];
            if (pa->type == QT_NONE)
                pa->type = QT_SINGLE;
            if (pa->type == QT_UDT) {
                for (Udt *u = prog->udts; u; u = u->next)
                    if (!strcmp(u->name, pa->udt_name))
                        pa->udt = u;
                if (!pa->udt)
                    fatal_at(pa->line, "TYPE %s is not defined", pa->udt_name);
            }
        }
    }
    collect_labels(&s, &prog->main);
    /* every label up front: RESTORE may name a label of another scope */
    for (Proc *p = prog->procs; p; p = p->next) {
        s.proc = p;
        collect_labels(&s, &p->body);
    }
    s.proc = NULL;
    sema_block(&s, &prog->main);
    for (Proc *p = prog->procs; p; p = p->next)
        sema_proc(&s, p);
    SemaResult r;
    r.vars = prog->globals;
    return r;
}
