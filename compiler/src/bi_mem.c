/* _MEM and its statements and functions (runtime/core/qbrt_mem.c,
 * docs/adr/1015-mem.md): _MEM(variable), _MEM(array), _MEM(array element),
 * _MEM(offset, bytes), _MEMNEW, _MEMIMAGE, _MEMEXISTS, _MEMGET (function and
 * statement), _MEMPUT, _MEMFILL, _MEMCOPY and _MEMFREE, each also of a whole
 * numeric array element of a TYPE (a.grid); the _OFFSET function.
 *
 * The TYPE _MEM itself is predefined by sema (install_mem_udt). */
#include "ext.h"
#include "names.h"

#include <inttypes.h>
#include <stdlib.h>
#include <string.h>

static void emit_stmt_text(Emitter *E, StrBuf *b) {
    char *t = sb_take(b);
    ex_line(E, "%s", t);
    free(t);
}

static int is_mem(Expr *e) {
    return e->qt == QT_UDT && e->udt && e->udt->builtin;
}

static int is_lvalue(Expr *e) {
    return (e->kind == EX_VAR && e->var && e->var->kind != VK_CONST) || e->kind == EX_INDEX || e->kind == EX_FIELD;
}

/* a _MEM variable, array element or element: the block an argument names */
static void need_mem(Sema *s, Expr *e, const char *what) {
    if (!e)
        fatal_at(0, "%s needs a _MEM variable", what);
    sx_expr(s, e);
    if (!is_mem(e) || !is_lvalue(e))
        fatal_at(e->line, "%s needs a _MEM variable", what);
}

static void mem_ref(StrBuf *b, Expr *e) {
    sb_puts(b, "&(");
    ex_expr(b, e);
    sb_putc(b, ')');
}

/* A numeric type that _MEMGET, _MEMPUT and _MEMFILL move as raw bytes. */
static void need_plain(QType t, int line, const char *what) {
    if (t == QT_FLOAT)
        fatal_at(line, "%s with _FLOAT is not supported (qb64pe's _FLOAT is 32 bytes wide)", what);
    if (t == QT_NONE || t == QT_STRING || t == QT_UDT)
        fatal_at(line, "%s needs a numeric type", what);
}

/* The TYPE code of a variable or element (the TYPE field of _MEM): the size
 * in bytes plus 128 integer, 256 float, 1024 unsigned, 8192 _OFFSET; 512 for
 * a fixed-length string (conformance/pending/mem_fields); 32768 for a TYPE. */
static int type_code(QType t) {
    if (t == QT_UDT)
        return 32768;
    int bytes = qt_bits(t) / 8;
    if (t == QT_OFFSET || t == QT_UOFFSET)
        return 8192 + 128 + bytes + (t == QT_UOFFSET ? 1024 : 0);
    if (qt_is_float(t))
        return 256 + bytes;
    return 128 + bytes + (qt_is_unsigned(t) ? 1024 : 0);
}

static const char *get_suffix(QType t) {
    switch (t) {
    case QT_BYTE: return "i8";
    case QT_UBYTE: return "u8";
    case QT_INTEGER: return "i16";
    case QT_UINTEGER: return "u16";
    case QT_LONG: return "i32";
    case QT_ULONG: return "u32";
    case QT_INT64:
    case QT_OFFSET: return "i64";
    case QT_UINT64:
    case QT_UOFFSET: return "u64";
    case QT_SINGLE: return "f32";
    default: return "f64";
    }
}

/* value converted to the C type of t the way qb64pe stores it: a float given
 * to an integer type is rounded with qbr() first, then narrowed by C */
static void value_as(StrBuf *b, Expr *v, QType t) {
    sb_printf(b, "(%s)(", qt_ctype(t));
    ex_as(b, v, t == QT_SINGLE ? 'R' : t == QT_DOUBLE ? 'D' : 'Q');
    sb_putc(b, ')');
}

/* Types an operand that may be a whole array element of a TYPE written without
 * subscripts (a.grid): 1 for one, which must hold numbers that are not _FLOAT
 * (C lays those out as qb64pe does: count values of the type, back to back),
 * else 0 after typing it as an expression (qb64pe source/qb64pe.bas,
 * udt_allow_bare_array). */
static int sx_whole_member(Sema *s, Expr *e, const char *what) {
    if (e->kind != EX_FIELD || e->has_args) {
        sx_expr(s, e);
        return 0;
    }
    Field *f = sx_field(s, e);
    if (!f->ndims)
        return 0;
    if (f->type == QT_STRING && !f->fixlen)
        fatal_at(e->line, "%s cannot reference variable-length strings", what);
    if (f->type == QT_STRING || f->type == QT_UDT)
        fatal_at(e->line, "%s of a whole array element of %s is not supported yet (#385)", what,
                 f->type == QT_UDT ? "a TYPE" : "STRING * n");
    if (f->type == QT_FLOAT)
        fatal_at(e->line, "%s with _FLOAT is not supported (qb64pe's _FLOAT is 32 bytes wide)", what);
    return 1;
}

/* &lvalue, (int64_t)size: the bytes of a variable, array element, element or
 * whole array element of a TYPE. sizeof names a whole element through its TYPE,
 * so that no subscript check stands in an unevaluated operand. */
static void bytes_of(StrBuf *b, Expr *e) {
    StrBuf lv;
    sb_init(&lv);
    ex_lvalue(&lv, e);
    if (e->kind == EX_FIELD && e->field->ndims && !e->has_args)
        sb_printf(b, "&%s, (int64_t)sizeof(((%s *)0)->%s)", lv.s, e->a->udt->cname, e->field->cname);
    else
        sb_printf(b, "&%s, (int64_t)sizeof(%s)", lv.s, lv.s);
    sb_free(&lv);
}

/* bytes_of and the width of the numbers in them: 1 for STRING * n, 0 for a
 * TYPE value (qbrt_memget_to) */
static void bytes_and_width(StrBuf *b, Expr *e) {
    int qt = e->qt, fixlen = e->fixlen;
    if (e->kind == EX_FIELD && e->field->ndims && !e->has_args) {
        qt = e->field->type;
        fixlen = e->field->fixlen;
    }
    bytes_of(b, e);
    sb_printf(b, ", %d", qt == QT_UDT ? 0 : fixlen ? 1 : qt_bits(qt) / 8);
}

/* The packed layout check (docs/adr/1385-type-layout-check.md). qb64pe packs a
 * TYPE: each element right after the one before. qbooster's C struct pads, but
 * when every element starts at a multiple of its alignment (its size for a
 * number, 1 for STRING * n, the largest of its own for a TYPE) and the TYPE ends
 * at a multiple of its alignment, no C ABI pads it, as no ABI aligns a number
 * beyond its size. Returns the TYPE's alignment and its packed size in *size;
 * rejects a TYPE that does not qualify, naming the element, and marks those
 * that do so that the emitter asserts their size. */
static int64_t layout_align(Udt *u, int64_t *size, int line, const char *what) {
    int64_t off = 0, align = 1;
    for (int i = 0; i < u->nfields; i++) {
        Field *f = &u->fields[i];
        int64_t one = 1, a = 1;
        if (f->type == QT_UDT) {
            a = layout_align(f->udt, &one, line, what);
        } else if (f->type == QT_STRING && !f->fixlen) {
            fatal_at(line, "%s of TYPE %s is not supported: element '%s' is a variable-length STRING", what, u->name,
                     f->name);
        } else if (f->type == QT_FLOAT) {
            fatal_at(line, "%s of TYPE %s is not supported: element '%s' is a _FLOAT (32 bytes in qb64pe)", what,
                     u->name, f->name);
        } else {
            one = f->fixlen ? f->fixlen : qt_bits(f->type) / 8;
            a = f->fixlen ? 1 : one;
        }
        if (off % a)
            fatal_at(line,
                     "%s of TYPE %s is not supported: element '%s' starts at byte %" PRId64
                     " of qb64pe's packed layout, not a multiple of %" PRId64 ", so the C layout differs",
                     what, u->name, f->name, off, a);
        off += one * f->count;
        if (a > align)
            align = a;
    }
    if (off % align)
        fatal_at(line,
                 "%s of TYPE %s is not supported: it is %" PRId64 " bytes in qb64pe's packed layout, not a multiple of %" PRId64
                 ", so the C layout differs",
                 what, u->name, off, align);
    u->layout = 1;
    *size = off;
    return align;
}

static void need_layout(Udt *u, int line, const char *what) {
    int64_t size;
    layout_align(u, &size, line, what);
}

/* ---- _MEM(...) ---------------------------------------------------------------- */

/* MEM_FROM: an element of a TYPE value, the variable or array holding it from
 * the element on, locked by the scope even in an array (qb64pe: sf_mem_lock) */
enum { MEM_VAR, MEM_ARRAY, MEM_ELEMENT, MEM_AT, MEM_MEMBER, MEM_IN_PROC = 16, MEM_FROM = 32 };

static void type_mem(Sema *s, Expr *e) {
    if (e->nargs < 1 || e->nargs > 2 || !e->args[0] || (e->nargs == 2 && !e->args[1]))
        fatal_at(e->line, "_MEM takes a variable or an array, or an offset and a size");
    Expr *a = e->args[0];
    e->qt = QT_UDT;
    e->udt = sx_mem_udt(s);
    e->ct = qt_value_ctype(QT_UDT);
    if (e->nargs == 2) {
        sx_expr(s, a);
        sx_need_num(a, "_MEM");
        if (!qt_is_offset(a->qt))
            fatal_at(e->line, "_MEM(offset, size) needs an _OFFSET value first");
        sx_expr(s, e->args[1]);
        sx_need_num(e->args[1], "_MEM");
        e->passed = MEM_AT;
        return;
    }
    Var *v;
    if (a->kind == EX_CALL && a->nargs == 0) {
        a->kind = EX_VAR;
        v = sx_array(s, a, "_MEM");
        e->passed = MEM_ARRAY;
    } else if (sx_whole_member(s, a, "_MEM")) {
        /* the element's own block, locked by the scope (qb64pe: sf_mem_lock) */
        e->passed = MEM_MEMBER;
        sx_use_mem_lock(s);
        if (sx_in_proc(s))
            e->passed |= MEM_IN_PROC;
        return;
    } else {
        Expr *root = a;
        while (root->kind == EX_FIELD)
            root = root->a;
        if (root->kind == EX_INDEX) {
            e->passed = MEM_ELEMENT;
        } else if (root->kind == EX_VAR && root->var && root->var->kind != VK_CONST && !root->var->ndims) {
            e->passed = MEM_VAR;
        } else {
            fatal_at(e->line, "_MEM needs a variable, an array or an array element");
        }
        if (root != a)
            e->passed |= MEM_FROM;
        v = root->var;
    }
    if (qt_is_bit(v->type))
        fatal_at(e->line, "Variable/element cannot be _BIT aligned");
    if (v->type == QT_UDT && v->udt->builtin)
        fatal_at(e->line, "_MEM of a _MEM value is not supported (the layout of _MEM differs from qb64pe's)");
    if (v->type == QT_UDT)
        need_layout(v->udt, e->line, "_MEM");
    if (v->type == QT_STRING && !v->fixlen)
        fatal_at(e->line, "_MEM cannot reference variable-length strings");
    if (v->type == QT_STRING && e->passed != MEM_VAR)
        fatal_at(e->line, "_MEM of an array of STRING * n is not supported yet");
    if (v->type == QT_FLOAT)
        fatal_at(e->line, "_MEM of a _FLOAT is not supported (qb64pe's _FLOAT is 32 bytes wide)");
    if ((e->passed & ~MEM_FROM) == MEM_VAR || (e->passed & MEM_FROM)) {
        sx_use_mem_lock(s);
        if (sx_in_proc(s))
            e->passed |= MEM_IN_PROC;
    }
}

static void mem_block(StrBuf *b, Expr *a, int mode, const char *lock);

/* The byte offset of an element of a TYPE value in the variable or array
 * holding it: the array element's offset, then offsetof and the subscripts of
 * each element on the way. */
static void field_offset(StrBuf *b, Expr *e) {
    if (e->kind == EX_INDEX) {
        sb_puts(b, "(");
        ex_arr_offset(b, e);
        sb_printf(b, ") * (int64_t)sizeof(%s)", e->udt->cname);
        return;
    }
    if (e->kind != EX_FIELD) {
        sb_puts(b, "(int64_t)0");
        return;
    }
    field_offset(b, e->a);
    sb_printf(b, " + (int64_t)offsetof(%s, %s)", e->a->udt->cname, e->field->cname);
    if (e->field->ndims && e->has_args) {
        sb_puts(b, " + (");
        ex_field_index(b, e);
        sb_printf(b, ") * (int64_t)sizeof(((%s *)0)->%s[0])", e->a->udt->cname, e->field->cname);
    }
}

static void emit_mem_call(StrBuf *b, Expr *e);

/* qb64pe's call has the offset of an array element, or of a plain element of one, in it twice, for the
 * block's address and for its size, so the subscripts are evaluated twice; once when the element of
 * the TYPE is itself an array (conformance/elem_ref_order) */
static void emit_mem(StrBuf *b, Expr *e) {
    Expr *a = e->args[0];
    int elem = (e->passed & ~MEM_IN_PROC) != MEM_AT;
    int once = a->kind == EX_FIELD && a->field->ndims && a->a->kind != EX_VAR;
    ExMark m = {0, 0, 0};
    if (elem)
        m = ex_hold_in(b, (const ExHold[]){{a, 1, once ? 1 : 2}}, 1);
    emit_mem_call(b, e);
    if (elem)
        ex_hold_in_end(b, m);
}

static void emit_mem_call(StrBuf *b, Expr *e) {
    Expr *a = e->args[0];
    int mode = e->passed & ~MEM_IN_PROC;
    if (mode == MEM_AT) {
        sb_puts(b, RT("mem_at") "(");
        ex_as(b, a, 'Q');
        sb_puts(b, ", ");
        ex_as(b, e->args[1], 'Q');
        sb_putc(b, ')');
        return;
    }
    const char *lock = (e->passed & MEM_IN_PROC) ? "sf_mem_lock" : RT("mem_main_lock") "()";
    if (mode == MEM_MEMBER) {
        sb_puts(b, RT("mem_of") "(");
        bytes_of(b, a);
        /* TYPE: the element's code plus 65536, an array (qb64pe Type2MemTypeValue) */
        sb_printf(b, ", %d, %d, %s)", 65536 + type_code(a->field->type), qt_bits(a->field->type) / 8, lock);
        return;
    }
    if (mode & MEM_FROM) {
        Expr *root = a;
        while (root->kind == EX_FIELD)
            root = root->a;
        StrBuf off;
        sb_init(&off);
        field_offset(&off, a);
        sb_puts(b, RT("mem_from") "(");
        if (root->kind == EX_INDEX) {
            ex_array(b, root->var);
            sb_puts(b, "->data, " RT("arr_bytes") "(");
            ex_array(b, root->var);
            sb_puts(b, ")");
        } else {
            StrBuf lv;
            sb_init(&lv);
            ex_lvalue(&lv, root);
            sb_printf(b, "&%s, (int64_t)sizeof(%s)", lv.s, lv.s);
            sb_free(&lv);
        }
        sb_printf(b, ", %s, %s, %d, ", off.s, off.s, root->kind == EX_INDEX ? 98304 : 32768);
        if (a->qt == QT_UDT)
            sb_printf(b, "(int64_t)sizeof(%s), %s)", a->udt->cname, lock);
        else
            sb_printf(b, "1, %s)", lock);
        sb_free(&off);
        return;
    }
    mem_block(b, a, mode, lock);
}

/* _MEM of a variable, an array or an array element (a) */
static void mem_block(StrBuf *b, Expr *a, int mode, const char *lock) {
    Var *v = a->var;
    if (mode == MEM_VAR) {
        if (v->type == QT_STRING) {
            sb_printf(b, RT("mem_of") "(%s, %d, 512, %d, %s)", v->cname, v->fixlen, v->fixlen, lock);
        } else {
            StrBuf lv;
            sb_init(&lv);
            ex_lvalue(&lv, a);
            sb_printf(b, RT("mem_of") "(&%s, (int64_t)sizeof(%s), %d, (int64_t)sizeof(%s), %s)", lv.s, lv.s,
                      type_code(v->type), lv.s, lock);
            sb_free(&lv);
        }
        return;
    }
    int code = v->type == QT_STRING ? 512 : type_code(v->type);
    sb_puts(b, RT("arr_mem") "(");
    ex_array(b, v);
    sb_puts(b, ", ");
    if (mode == MEM_ELEMENT) {
        ex_arr_offset(b, a);
        sb_puts(b, ", ");
        ex_arr_offset(b, a);
    } else {
        sb_puts(b, "0, 0");
    }
    sb_printf(b, ", %d)", code);
}

/* ---- _MEMNEW, _MEMIMAGE, _MEMEXISTS, _MEMGET --------------------------------- */

static void type_memnew(Sema *s, Expr *e) {
    e->passed = sx_args(s, &e->args, &e->nargs, "Q", "_MEMNEW", e->line);
    e->qt = QT_UDT;
    e->udt = sx_mem_udt(s);
    e->ct = qt_value_ctype(QT_UDT);
}

static void emit_memnew(StrBuf *b, Expr *e) {
    sb_puts(b, RT("memnew") "(");
    ex_as(b, e->args[0], 'Q');
    sb_putc(b, ')');
}

static void type_memimage(Sema *s, Expr *e) {
    e->passed = sx_args(s, &e->args, &e->nargs, "l", "_MEMIMAGE", e->line);
    e->qt = QT_UDT;
    e->udt = sx_mem_udt(s);
    e->ct = qt_value_ctype(QT_UDT);
}

static void emit_memimage(StrBuf *b, Expr *e) {
    sb_puts(b, RT("memimage") "(");
    if (e->args[0])
        ex_as(b, e->args[0], 'L');
    else
        sb_putc(b, '0');
    sb_printf(b, ", %d)", e->passed);
}

static void type_memexists(Sema *s, Expr *e) {
    if (e->nargs != 1)
        fatal_at(e->line, "_MEMEXISTS takes one _MEM variable");
    need_mem(s, e->args[0], "_MEMEXISTS");
    e->qt = QT_LONG;
    e->ct = CT_INT;
}

static void emit_memexists(StrBuf *b, Expr *e) {
    sb_puts(b, RT("memexists") "(");
    mem_ref(b, e->args[0]);
    sb_putc(b, ')');
}

static void type_memget(Sema *s, Expr *e) {
    if (e->nargs != 2)
        fatal_at(e->line, "_MEMGET needs a block, an offset and a type");
    need_mem(s, e->args[0], "_MEMGET");
    sx_expr(s, e->args[1]);
    sx_need_num(e->args[1], "_MEMGET");
    need_plain(e->as_type, e->line, "_MEMGET");
    e->qt = e->as_type;
    e->ct = qt_value_ctype(e->qt);
}

static void emit_memget(StrBuf *b, Expr *e) {
    ExMark m = ex_hold_in(b, (const ExHold[]){{e->args[1], 0, 1}, {e->args[0], 1, 1}}, 2);
    sb_printf(b, RT("memget_%s") "(", get_suffix(e->qt));
    mem_ref(b, e->args[0]);
    sb_puts(b, ", ");
    ex_as(b, e->args[1], 'Q');
    sb_putc(b, ')');
    ex_hold_in_end(b, m);
}

/* _OFFSET(variable): its address, an _UNSIGNED _OFFSET (qb64pe source/qb64pe.bas,
 * '_OFFSET' special case: (uptrszint) of the reference). Numbers, and TYPE values
 * whose C layout is qb64pe's (docs/adr/1385-type-layout-check.md); not strings. */
static void type_offset_of(Sema *s, Expr *e) {
    if (e->nargs != 1 || !e->args[0])
        fatal_at(e->line, "_OFFSET expects the name of a variable/array");
    Expr *a = e->args[0];
    if (!sx_whole_member(s, a, "_OFFSET")) {
        if (!is_lvalue(a))
            fatal_at(e->line, "_OFFSET expects the name of a variable/array");
        if (a->qt == QT_STRING || (a->qt == QT_UDT && a->udt->builtin))
            fatal_at(e->line, "_OFFSET of a %s is not supported yet", a->qt == QT_UDT ? "_MEM value" : "string");
        if (a->qt == QT_UDT)
            need_layout(a->udt, e->line, "_OFFSET");
    }
    e->qt = QT_UOFFSET;
    e->ct = qt_value_ctype(QT_UOFFSET);
}

static void emit_offset_of(StrBuf *b, Expr *e) {
    sb_printf(b, "((%s)(uintptr_t)&", qt_ctype(QT_UOFFSET));
    ex_lvalue(b, e->args[0]);
    sb_putc(b, ')');
}

const Builtin mem_funcs[] = {
    {"_OFFSET", "offset", "", QT_UOFFSET, 0, type_offset_of, emit_offset_of, 0},
    {"_MEM", "mem", "", QT_UDT, 0, type_mem, emit_mem, 0},
    {"_MEMNEW", "memnew", "", QT_UDT, 0, type_memnew, emit_memnew, 0},
    {"_MEMIMAGE", "memimage", "", QT_UDT, 1, type_memimage, emit_memimage, 0},
    {"_MEMEXISTS", "memexists", "", QT_LONG, 0, type_memexists, emit_memexists, 0},
    {"_MEMGET", "memget", "", QT_NONE, 0, type_memget, emit_memget, 0},
    {0},
};

/* ---- statements --------------------------------------------------------------- */

/* name block, offset, ...: n comma-separated expressions */
static void parse_n(Parser *p, Stmt *s, int n) {
    for (int i = 0; i < n; i++) {
        if (i)
            px_expect(p, TK_COMMA, "','");
        px_add_arg(s, px_expr(p));
    }
}

static Stmt *parse_memget(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    parse_n(p, s, 3);
    px_expect_end(p);
    return s;
}

static Stmt *parse_memput(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    parse_n(p, s, 3);
    if (px_accept_kw(p, "AS"))
        s->as_type = px_as_type(p);
    px_expect_end(p);
    return s;
}

static Stmt *parse_memfill(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    parse_n(p, s, 4);
    s->as_type = px_accept_kw(p, "AS") ? px_as_type(p) : QT_NONE;
    px_expect_end(p);
    return s;
}

static Stmt *parse_memcopy(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    parse_n(p, s, 3);
    px_expect_kw(p, "TO");
    px_add_arg(s, px_expr(p));
    px_expect(p, TK_COMMA, "','");
    px_add_arg(s, px_expr(p));
    px_expect_end(p);
    return s;
}

static Stmt *parse_memfree(Parser *p, const StmtDef *d, int line) {
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    parse_n(p, s, 1);
    px_expect_end(p);
    return s;
}

/* a variable whose bytes _MEMGET, _MEMPUT and _MEMFILL move: a whole array
 * element of a TYPE moves all its values */
static void need_plain_var(Sema *s, Expr *v, const char *what) {
    if (sx_whole_member(s, v, what))
        return;
    if (!is_lvalue(v) || v->qt == QT_UDT)
        fatal_at(v->line, "%s needs a variable", what);
    need_plain(v->qt, v->line, what);
}

static void sema_offset(Sema *s, Expr *e, const char *what) {
    sx_expr(s, e);
    sx_need_num(e, what);
}

static void sema_memget(Sema *s, Stmt *st) {
    st->own_order = 1;
    need_mem(s, st->args[0], "_MEMGET");
    sema_offset(s, st->args[1], "_MEMGET");
    need_plain_var(s, st->args[2], "_MEMGET");
}

static void emit_memget_stmt(Emitter *E, Stmt *st) {
    StrBuf b;
    ex_hold(E, (const ExHold[]){{st->args[1], 0, 1}, {st->args[0], 1, 6}, {st->args[2], 1, 1}}, 3, 0);
    sb_init(&b);
    sb_puts(&b, RT("memget_to") "(");
    mem_ref(&b, st->args[0]);
    sb_puts(&b, ", ");
    ex_as(&b, st->args[1], 'Q');
    sb_puts(&b, ", ");
    bytes_and_width(&b, st->args[2]);
    sb_puts(&b, ");");
    emit_stmt_text(E, &b);
}

static void sema_memput(Sema *s, Stmt *st) {
    st->own_order = 1;
    need_mem(s, st->args[0], "_MEMPUT");
    sema_offset(s, st->args[1], "_MEMPUT");
    if (st->as_type != QT_NONE) {
        sema_offset(s, st->args[2], "_MEMPUT");
        need_plain(st->as_type, st->line, "_MEMPUT");
    } else {
        need_plain_var(s, st->args[2], "_MEMPUT");
    }
}

static void emit_memput(Emitter *E, Stmt *st) {
    StrBuf b;
    ex_hold(E, (const ExHold[]){{st->args[1], 0, 1}, {st->args[0], 1, 6}, {st->args[2], st->as_type == QT_NONE, 1}}, 3, 0);
    sb_init(&b);
    sb_puts(&b, RT("memput_from") "(");
    mem_ref(&b, st->args[0]);
    sb_puts(&b, ", ");
    ex_as(&b, st->args[1], 'Q');
    sb_puts(&b, ", ");
    if (st->as_type != QT_NONE) {
        sb_printf(&b, "&(%s){", qt_ctype(st->as_type));
        value_as(&b, st->args[2], st->as_type);
        sb_printf(&b, "}, (int64_t)sizeof(%s), (int32_t)sizeof(%s));", qt_ctype(st->as_type), qt_ctype(st->as_type));
    } else {
        bytes_and_width(&b, st->args[2]);
        sb_puts(&b, ");");
    }
    emit_stmt_text(E, &b);
}

static void sema_memfill(Sema *s, Stmt *st) {
    st->own_order = 1;
    need_mem(s, st->args[0], "_MEMFILL");
    sema_offset(s, st->args[1], "_MEMFILL");
    sema_offset(s, st->args[2], "_MEMFILL");
    if (st->as_type == QT_NONE) {
        /* no AS: the bytes of a variable are the pattern */
        need_plain_var(s, st->args[3], "_MEMFILL");
        return;
    }
    sema_offset(s, st->args[3], "_MEMFILL");
    need_plain(st->as_type, st->line, "_MEMFILL");
}

static void emit_memfill(Emitter *E, Stmt *st) {
    StrBuf b;
    ex_hold(E, (const ExHold[]){{st->args[3], st->as_type == QT_NONE, 1}, {st->args[2], 0, 1}, {st->args[1], 0, 1}, {st->args[0], 1, 1}}, 4, 0);
    sb_init(&b);
    sb_puts(&b, RT("memfill") "(");
    mem_ref(&b, st->args[0]);
    sb_puts(&b, ", ");
    ex_as(&b, st->args[1], 'Q');
    sb_puts(&b, ", ");
    ex_as(&b, st->args[2], 'Q');
    if (st->as_type == QT_NONE) {
        sb_puts(&b, ", ");
        bytes_and_width(&b, st->args[3]);
        sb_puts(&b, ");");
    } else {
        sb_printf(&b, ", &(%s){", qt_ctype(st->as_type));
        value_as(&b, st->args[3], st->as_type);
        sb_printf(&b, "}, (int64_t)sizeof(%s), (int32_t)sizeof(%s));", qt_ctype(st->as_type), qt_ctype(st->as_type));
    }
    emit_stmt_text(E, &b);
}

static void sema_memcopy(Sema *s, Stmt *st) {
    st->own_order = 1;
    need_mem(s, st->args[0], "_MEMCOPY");
    sema_offset(s, st->args[1], "_MEMCOPY");
    sema_offset(s, st->args[2], "_MEMCOPY");
    need_mem(s, st->args[3], "_MEMCOPY");
    sema_offset(s, st->args[4], "_MEMCOPY");
}

static void emit_memcopy(Emitter *E, Stmt *st) {
    StrBuf b;
    ex_hold(E, (const ExHold[]){{st->args[4], 0, 1}, {st->args[3], 1, 1}, {st->args[2], 0, 1}, {st->args[1], 0, 1}, {st->args[0], 1, 1}}, 5, 0);
    sb_init(&b);
    sb_puts(&b, RT("memcopy") "(");
    mem_ref(&b, st->args[0]);
    sb_puts(&b, ", ");
    ex_as(&b, st->args[1], 'Q');
    sb_puts(&b, ", ");
    ex_as(&b, st->args[2], 'Q');
    sb_puts(&b, ", ");
    mem_ref(&b, st->args[3]);
    sb_puts(&b, ", ");
    ex_as(&b, st->args[4], 'Q');
    sb_puts(&b, ");");
    emit_stmt_text(E, &b);
}

static void sema_memfree(Sema *s, Stmt *st) {
    need_mem(s, st->args[0], "_MEMFREE");
}

static void emit_memfree(Emitter *E, Stmt *st) {
    StrBuf b;
    sb_init(&b);
    sb_puts(&b, RT("memfree") "(");
    mem_ref(&b, st->args[0]);
    sb_puts(&b, ");");
    emit_stmt_text(E, &b);
}

const StmtDef mem_stmts[] = {
    {"_MEMGET", NULL, NULL, NULL, parse_memget, sema_memget, emit_memget_stmt},
    {"_MEMPUT", NULL, NULL, NULL, parse_memput, sema_memput, emit_memput},
    {"_MEMFILL", NULL, NULL, NULL, parse_memfill, sema_memfill, emit_memfill},
    {"_MEMCOPY", NULL, NULL, NULL, parse_memcopy, sema_memcopy, emit_memcopy},
    {"_MEMFREE", NULL, NULL, NULL, parse_memfree, sema_memfree, emit_memfree},
    {0},
};
