/* Recursive-descent parser: tokens -> AST.
 *
 * Operator precedence follows qb64pe's isoperator() table, lowest first:
 *   _ORELSE, _ANDALSO, IMP, EQV, XOR, OR, AND, _NEGATE, NOT,
 *   relational (= <> < > <= >=), + -, MOD, \, * /, unary minus, ^
 * All binary operators are left-associative (2 ^ 3 ^ 2 = 64), and unary
 * minus binds looser than ^ (-2 ^ 2 = -4). NOT may also follow a tighter
 * operator or unary minus (a + NOT b); its operand then runs through the
 * relational level. _NEGATE may not (qb64pe rejects a + _NEGATE b).
 *
 * Statements that belong to a feature group (file I/O, errors, ...) are
 * found in the groups' tables (ext.h); this file parses the language core:
 * PRINT, assignment, DIM, REDIM and STATIC, CONST, TYPE, IF, FOR, DO/WHILE,
 * SELECT CASE, GOTO and labels, GOSUB/RETURN, EXIT, SUB/FUNCTION definitions
 * and calls, ON ERROR and RESUME. A '.' after a name or ')' selects a TYPE
 * element (name.element(i).x). */
#include "parser.h"
#include "ext.h"
#include "libshim.h"
#include "util.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct Parser {
    TokenList *tl;
    int pos;
    int uid;
    Program *prog;
    Proc *proc;          /* SUB/FUNCTION being parsed */
    Stmt *loops[256];    /* enclosing DO and FOR statements */
    int nloops;
    char **sub_names;    /* SUBs callable without arguments: `name:` is a call of one (qb64pe) */
    int nsub_names;
    char **label_refs;   /* names given to GOTO, GOSUB, RESTORE and RESUME anywhere */
    int nlabel_refs;
    int dyn;             /* $DYNAMIC in effect: DIM with constant bounds makes a dynamic array */
    int base;            /* OPTION BASE: the default lower bound, 0 or 1 */
    int in_const;        /* parsing the value of a CONST */
    int fixctx;          /* where parse_as_type reads STRING * n: FIX_DIM, FIX_PARAM or FIX_TYPE (qb64pe words each one's errors) */
    QType deft[27];      /* DEFxxx / _DEFINE: the type of an unsuffixed name by its first letter, A-Z and _ */
};

/* The type DEFxxx and _DEFINE give an unsuffixed name at this point of the source. As in
 * qb64pe (defineaz, set by the statement as the source is read), the table follows source
 * order, SUBs and FUNCTIONs included, and is never reset (conformance/deftype_*). */
static QType deft_of(Parser *p, const Token *t) {
    char c = t->text[0];
    if (t->suffix[0])
        return QT_NONE;
    if (c == '_')
        return p->deft[26];
    return c >= 'A' && c <= 'Z' ? p->deft[c - 'A'] : QT_SINGLE;
}

void block_push(Block *b, Stmt *s) {
    if (b->n == b->cap) {
        b->cap = b->cap ? b->cap * 2 : 16;
        b->v = xrealloc(b->v, (size_t)b->cap * sizeof *b->v);
    }
    b->v[b->n++] = s;
}

Token *px_cur(Parser *p) { return &p->tl->toks[p->pos]; }
Token *px_peek(Parser *p, int off) {
    int i = p->pos + off;
    if (i >= p->tl->n)
        i = p->tl->n - 1;
    return &p->tl->toks[i];
}
Token *px_advance(Parser *p) {
    Token *t = px_cur(p);
    if (t->kind != TK_EOF)
        p->pos++;
    return t;
}

int px_is_kw(Token *t, const char *kw) {
    return t->kind == TK_IDENT && !t->suffix[0] && !strcmp(t->text, kw);
}
static int is_op(Token *t, const char *op) {
    return t->kind == TK_OP && !strcmp(t->text, op);
}

#define cur px_cur
#define peek_at px_peek
#define advance px_advance
#define is_kw px_is_kw

const char *px_tok_desc(Token *t) {
    static char buf[64];
    switch (t->kind) {
    case TK_EOF: return "end of file";
    case TK_EOL: return "end of line";
    case TK_COLON: return "':'";
    case TK_COMMA: return "','";
    case TK_SEMI: return "';'";
    case TK_LPAREN: return "'('";
    case TK_RPAREN: return "')'";
    case TK_HASH: return "'#'";
    case TK_DOT: return "'.'";
    case TK_STRING: return "string literal";
    case TK_META: return "metacommand";
    case TK_DATA: return "DATA items";
    default:
        snprintf(buf, sizeof buf, "'%.40s%s'", t->text, t->suffix);
        return buf;
    }
}
#define tok_desc px_tok_desc

int px_accept_kw(Parser *p, const char *kw) {
    if (!is_kw(cur(p), kw))
        return 0;
    advance(p);
    return 1;
}

void px_expect_kw(Parser *p, const char *kw) {
    if (!is_kw(cur(p), kw))
        fatal_at(cur(p)->line, "expected %s, found %s", kw, tok_desc(cur(p)));
    advance(p);
}
#define expect_kw px_expect_kw

int px_accept(Parser *p, TokKind k) {
    if (cur(p)->kind != k)
        return 0;
    advance(p);
    return 1;
}

void px_expect(Parser *p, TokKind k, const char *what) {
    if (cur(p)->kind != k)
        fatal_at(cur(p)->line, "expected %s, found %s", what, tok_desc(cur(p)));
    advance(p);
}

static Expr *new_expr(ExprKind k, int line) {
    Expr *e = xcalloc(1, sizeof *e);
    e->kind = k;
    e->line = line;
    return e;
}

Stmt *px_new_stmt(StmtKind k, int line) {
    Stmt *s = xcalloc(1, sizeof *s);
    s->kind = k;
    s->line = line;
    return s;
}
#define new_stmt px_new_stmt

void px_add_arg(Stmt *s, Expr *e) {
    s->args = xrealloc(s->args, (size_t)(s->nargs + 1) * sizeof *s->args);
    s->args[s->nargs++] = e;
}

/* ---- expressions ---------------------------------------------------------- */

static Expr *parse_expr(Parser *p);
Expr *px_expr(Parser *p) { return parse_expr(p); }

static Expr *binary(Op op, Expr *a, Expr *b, int line) {
    Expr *e = new_expr(EX_BINARY, line);
    e->op = op;
    e->a = a;
    e->b = b;
    return e;
}

static void call_args(Parser *p, Expr *e) {
    advance(p); /* ( */
    if (cur(p)->kind != TK_RPAREN) {
        for (;;) {
            e->args = xrealloc(e->args, (size_t)(e->nargs + 1) * sizeof *e->args);
            /* INPUT$(n, #f): qb64pe's evaluatefunc drops a '#' before INPUT$'s second argument */
            if (e->nargs == 1 && cur(p)->kind == TK_HASH && !strcmp(e->text, "INPUT") && !strcmp(e->suffix, "$"))
                advance(p);
            if (cur(p)->kind == TK_COMMA)
                e->args[e->nargs++] = NULL; /* omitted argument */
            else
                e->args[e->nargs++] = parse_expr(p);
            if (cur(p)->kind != TK_COMMA)
                break;
            advance(p);
        }
    }
    if (cur(p)->kind != TK_RPAREN)
        fatal_at(cur(p)->line, "expected ')' after the arguments of %s, found %s", e->text, tok_desc(cur(p)));
    advance(p);
}

enum { FIX_DIM, FIX_PARAM, FIX_TYPE };
static QType parse_as_type(Parser *p, int *fixlen, char **fixname, char **udt_name);

/* _MEMGET(mem, offset, type): the last argument names a type */
static void memget_args(Parser *p, Expr *e) {
    advance(p); /* ( */
    e->args = xrealloc(e->args, 2 * sizeof *e->args);
    e->args[0] = parse_expr(p);
    if (cur(p)->kind != TK_COMMA)
        fatal_at(cur(p)->line, "_MEMGET needs a block, an offset and a type");
    advance(p);
    e->args[1] = parse_expr(p);
    e->nargs = 2;
    if (cur(p)->kind != TK_COMMA)
        fatal_at(cur(p)->line, "_MEMGET needs a block, an offset and a type");
    advance(p);
    e->as_type = parse_as_type(p, NULL, NULL, NULL);
    if (cur(p)->kind != TK_RPAREN)
        fatal_at(cur(p)->line, "expected ')' after the arguments of _MEMGET, found %s", tok_desc(cur(p)));
    advance(p);
}

/* The tokens of a type name argument up to the next comma or the closing parenthesis, joined
 * by single spaces ("_UNSIGNED _BIT * 3"), as qb64pe hands them to type2symbol$. */
static char *type_text(Parser *p) {
    StrBuf tb;
    sb_init(&tb);
    while (cur(p)->kind != TK_COMMA && cur(p)->kind != TK_RPAREN && cur(p)->kind != TK_EOL && cur(p)->kind != TK_EOF) {
        Token *t = advance(p);
        if (tb.len)
            sb_putc(&tb, ' ');
        if (t->kind == TK_IDENT)
            sb_printf(&tb, "%s%s", t->text, t->suffix);
        else if ((t->kind == TK_OP || t->kind == TK_NUMBER) && t->text)
            sb_puts(&tb, t->text);
        else
            sb_puts(&tb, tok_desc(t));
    }
    return sb_take(&tb);
}

/* type2symbol$ (source/utilities/type.bas): the QB type a type name written as text stands for,
 * or QT_NONE for a name it does not know. *kind is 1 for a bare STRING, which type2symbol$
 * accepts and the callers refuse, and 2 for STRING, _BIT or _UNSIGNED _BIT with a length: qb64pe
 * reads the length as a literal with a type suffix, so that no such name converts there
 * (probe, conformance/errors/mk_bit_size). _BIT and _UNSIGNED _BIT alone are one bit. */
static QType type_from_text(const char *ty, int *kind) {
    static const struct {
        const char *name;
        QType qt;
    } names[] = {
        {"SINGLE", QT_SINGLE}, {"DOUBLE", QT_DOUBLE}, {"_FLOAT", QT_FLOAT},
        {"_UNSIGNED _BYTE", QT_UBYTE}, {"_BYTE", QT_BYTE}, {"_UNSIGNED INTEGER", QT_UINTEGER},
        {"INTEGER", QT_INTEGER}, {"_UNSIGNED LONG", QT_ULONG}, {"LONG", QT_LONG},
        {"_UNSIGNED _INTEGER64", QT_UINT64}, {"_INTEGER64", QT_INT64},
        {"_UNSIGNED _OFFSET", QT_UOFFSET}, {"_OFFSET", QT_OFFSET},
        {"_UNSIGNED _BIT", QT_UBIT + 1}, {"_BIT", QT_BIT + 1},
    };
    *kind = 0;
    for (size_t i = 0; i < sizeof names / sizeof names[0]; i++)
        if (!strcmp(ty, names[i].name))
            return names[i].qt;
    static const char *const sized[] = {"STRING", "_UNSIGNED _BIT", "_BIT"};
    for (size_t i = 0; i < sizeof sized / sizeof sized[0]; i++) {
        size_t n = strlen(sized[i]);
        if (strncmp(ty, sized[i], n))
            continue;
        *kind = ty[n] ? 2 : 1;
        return QT_NONE;
    }
    return QT_NONE;
}

/* _CAST(type, value...): the first argument names a numeric type, read as qb64pe's
 * type2symbol$ reads it (source/utilities/type.bas); a STRING or _BIT type is "_CAST TYPE
 * unsupported". The type goes to e->as_type and args[0] stays NULL. */
static void cast_args(Parser *p, Expr *e) {
    int line = cur(p)->line;
    advance(p); /* ( */
    char *ty = type_text(p);
    int kind;
    QType qt = type_from_text(ty, &kind);
    if (kind || qt_is_bit(qt))
        fatal_at(line, "_CAST TYPE unsupported");
    if (qt == QT_NONE)
        fatal_at(line, "Cannot convert type (%s) to symbol", ty);
    e->as_type = qt;
    free(ty);
    e->args = xrealloc(e->args, sizeof *e->args);
    e->args[0] = NULL;
    e->nargs = 1;
    while (cur(p)->kind == TK_COMMA) {
        advance(p);
        e->args = xrealloc(e->args, (size_t)(e->nargs + 1) * sizeof *e->args);
        e->args[e->nargs++] = parse_expr(p);
    }
    if (cur(p)->kind != TK_RPAREN)
        fatal_at(cur(p)->line, "expected ')' after the arguments of _CAST, found %s", tok_desc(cur(p)));
    advance(p);
}

/* _MK$(type, value) and _CV(type, string): the type is a type name read as for _CAST
 * (qb64pe: type2symbol$ in evaluatefunc), with STRING and _BIT too; it goes to
 * e->as_type (QT_STRING for STRING) and args[0] stays NULL. Anything after the second
 * argument is left to the call's own count check. */
static void mkcv_args(Parser *p, Expr *e) {
    int line = cur(p)->line;
    advance(p); /* ( */
    char *ty = type_text(p);
    int kind;
    QType qt = type_from_text(ty, &kind);
    if (kind == 1)
        qt = QT_STRING;
    else if (qt == QT_NONE)
        fatal_at(line, "Cannot convert type (%s) to symbol", ty);
    e->as_type = qt;
    free(ty);
    e->args = xrealloc(e->args, sizeof *e->args);
    e->args[0] = NULL;
    e->nargs = 1;
    while (cur(p)->kind == TK_COMMA) {
        advance(p);
        e->args = xrealloc(e->args, (size_t)(e->nargs + 1) * sizeof *e->args);
        e->args[e->nargs++] = parse_expr(p);
    }
    if (cur(p)->kind != TK_RPAREN)
        fatal_at(cur(p)->line, "expected ')' after the arguments of %s, found %s", e->text, tok_desc(cur(p)));
    advance(p);
}

/* VAL(text$[, type]): the type is a numeric type name (qb64pe evaluatefunc, 'VAL support',
 * through type2symbol$ in source/utilities/type.bas; conformance/val_types.bas,
 * errors/val_type_*) */
static void val_args(Parser *p, Expr *e) {
    advance(p); /* ( */
    e->args = xrealloc(e->args, sizeof *e->args);
    e->args[0] = parse_expr(p);
    e->nargs = 1;
    if (cur(p)->kind == TK_COMMA) {
        advance(p);
        Token *t = cur(p);
        int uns = 0;
        if (t->kind == TK_IDENT && !t->suffix[0] && !strcmp(t->text, "_UNSIGNED")) {
            uns = 1;
            advance(p);
            t = cur(p);
        }
        if (t->kind != TK_IDENT || t->suffix[0])
            fatal_at(t->line, "Cannot convert type (%s%s) to symbol", uns ? "_UNSIGNED " : "",
                     t->kind == TK_IDENT ? t->text : tok_desc(t));
        QType qt = qt_from_name(t->text);
        if (qt == QT_STRING || !strcmp(t->text, "_BIT"))
            fatal_at(t->line, "VAL TYPE unsupported (%s%s)", uns ? "_UNSIGNED " : "", t->text);
        if (uns)
            qt = qt_unsigned_of(qt);
        if (qt == QT_NONE)
            fatal_at(t->line, "Cannot convert type (%s%s) to symbol", uns ? "_UNSIGNED " : "", t->text);
        advance(p);
        e->as_type = qt;
    }
    if (cur(p)->kind == TK_COMMA)
        fatal_at(cur(p)->line, "Incorrect number of arguments - Reference: VAL(stringValue$[, numericalType])");
    if (cur(p)->kind != TK_RPAREN)
        fatal_at(cur(p)->line, "expected ')' after the arguments of VAL, found %s", tok_desc(cur(p)));
    advance(p);
}

/* .element[(subscripts)] ... after a name or an array element */
static Expr *field_chain(Parser *p, Expr *e) {
    while (cur(p)->kind == TK_DOT) {
        advance(p);
        Token *f = cur(p);
        if (f->kind != TK_IDENT)
            fatal_at(f->line, "expected an element name after '.', found %s", tok_desc(f));
        advance(p);
        Expr *x = new_expr(EX_FIELD, f->line);
        x->a = e;
        x->text = f->text;
        memcpy(x->suffix, f->suffix, sizeof x->suffix);
        if (cur(p)->kind == TK_LPAREN) {
            x->has_args = 1;
            call_args(p, x);
        }
        e = x;
    }
    return e;
}

static Expr *parse_rel(Parser *p);

/* An integer literal above INT64_MAX. A CONST reads it with VAL(_UNSIGNED _INTEGER64) after an
 * unsigned suffix and VAL(_INTEGER64) otherwise, saturating (qb64pe elementGetNumericValue;
 * conformance/const_saturate.bas, const_big_unsigned.bas). Elsewhere fixoperationorder gives an
 * unsuffixed one the suffix ~&&, and the C++ ull literal keeps the value mod 2^64 (g++ truncates
 * a larger one), as does a ~&& one (big_unsigned_literal.bas). With any other suffix, and
 * negated without one (negate), the C++ literal is a g++ __int128, which C99 cannot reproduce. */
static void big_literal(Parser *p, Expr *e, const Token *t) {
    e->big = t->big;
    e->littext = t->text;
    if (p->in_const) {
        if (t->suffix[0] && qt_is_unsigned(t->lit_type)) {
            e->lit_type = QT_UINT64;
            if (t->big == 2)
                e->ival = (int64_t)UINT64_MAX;
        } else {
            e->lit_type = QT_INT64;
            e->ival = INT64_MAX;
        }
    } else if (t->suffix[0] && t->lit_type != QT_UINT64) {
        e->wide = 1;
    }
}

/* NOT after a binary operator or unary minus (a + NOT b, -NOT b): its operand
 * runs through the relational level, so a + NOT b + c is a + NOT (b + c) and
 * a + NOT b = c is a + NOT (b = c) (conformance/not_operand.bas). */
static Expr *parse_atom(Parser *p) {
    Token *t = cur(p);
    if (is_kw(t, "NOT")) {
        advance(p);
        Expr *e = new_expr(EX_UNARY, t->line);
        e->op = OP_NOT;
        e->a = parse_rel(p);
        return e;
    }
    if (t->kind == TK_NUMBER) {
        advance(p);
        Expr *e = new_expr(EX_NUM, t->line);
        e->is_int = t->is_int;
        e->ival = t->ival;
        e->lit_type = t->lit_type;
        e->ctext = t->ctext;
        memcpy(e->suffix, t->suffix, sizeof e->suffix);
        if (t->big)
            big_literal(p, e, t);
        return e;
    }
    if (t->kind == TK_STRING) {
        advance(p);
        Expr *e = new_expr(EX_STR, t->line);
        e->text = t->text;
        e->len = t->len;
        return e;
    }
    if (t->kind == TK_LPAREN) {
        advance(p);
        Expr *e = parse_expr(p);
        if (cur(p)->kind != TK_RPAREN)
            fatal_at(cur(p)->line, "expected ')', found %s", tok_desc(cur(p)));
        advance(p);
        e->paren = 1;
        return e;
    }
    if (t->kind == TK_IDENT && !t->suffix[0] &&
        (!strcmp(t->text, "_ANDALSO") || !strcmp(t->text, "_ORELSE") || !strcmp(t->text, "_NEGATE")))
        fatal_at(t->line, "expected an expression, found %s", tok_desc(t));
    if (t->kind == TK_IDENT) {
        advance(p);
        Expr *e = new_expr(cur(p)->kind == TK_LPAREN ? EX_CALL : EX_VAR, t->line);
        e->text = t->text;
        memcpy(e->suffix, t->suffix, sizeof e->suffix);
        e->deft = deft_of(p, t);
        e->has_args = e->kind == EX_CALL;
        if (e->kind == EX_CALL && !strcmp(e->text, "_MEMGET") && !e->suffix[0])
            memget_args(p, e);
        else if (e->kind == EX_CALL && !strcmp(e->text, "_CAST") && !e->suffix[0])
            cast_args(p, e);
        else if (e->kind == EX_CALL && !strcmp(e->text, "_MK") && !strcmp(e->suffix, "$"))
            mkcv_args(p, e);
        else if (e->kind == EX_CALL && !strcmp(e->text, "_CV") && !e->suffix[0])
            mkcv_args(p, e);
        else if (e->kind == EX_CALL && !strcmp(e->text, "VAL") && !e->suffix[0])
            val_args(p, e);
        else if (e->kind == EX_CALL)
            call_args(p, e);
        return field_chain(p, e);
    }
    fatal_at(t->line, "expected an expression, found %s", tok_desc(t));
}

/* Negating a numeric literal makes a negative literal, typed by its value
 * when it has no suffix (qb64pe emits -32768 as an INTEGER constant;
 * HEX$(-1&) is LONG: conformance/str_funcs.bas). */
static Expr *negate(Expr *x, int line) {
    if (x->kind == EX_NUM && !x->paren) {
        if (x->is_int && x->big && x->wide != 2 &&
            (x->wide ? !strcmp(x->suffix, "&&") : !x->suffix[0] && x->lit_type == QT_UINT64)) {
            /* -N with N above INT64_MAX: _INTEGER64, a C++ __int128 literal that fits int64
             * only for N = 2^63 (big_unsigned_literal.bas) */
            if (x->big == 1 && (uint64_t)x->ival == (uint64_t)1 << 63) {
                x->wide = 0;
                x->lit_type = QT_INT64;
                x->ival = INT64_MIN;
            } else {
                x->wide = 2;
            }
            return x;
        }
        if (x->is_int) {
            x->negated = 1;
            x->ival = (int64_t)(0 - (uint64_t)x->ival);
            if (!x->suffix[0] && x->lit_type == QT_LONG && x->ival >= -32768)
                x->lit_type = QT_INTEGER;
            /* fixoperationorder compares text: -2147483648 itself is not below "-2147483648",
             * so it gets && (int_literal_boundary.bas) */
            else if (!x->suffix[0] && x->lit_type == QT_INT64 && x->ival > -2147483648LL)
                x->lit_type = x->ival >= -32768 ? QT_INTEGER : QT_LONG;
        } else {
            size_t n = strlen(x->ctext);
            char *s = xmalloc(n + 2);
            s[0] = '-';
            memcpy(s + 1, x->ctext, n + 1);
            x->ctext = s;
        }
        return x;
    }
    Expr *e = new_expr(EX_UNARY, line);
    e->op = OP_NEG;
    e->a = x;
    return e;
}

static Expr *parse_pow_operand(Parser *p) {
    if (is_op(cur(p), "-")) {
        int line = advance(p)->line;
        return negate(parse_pow_operand(p), line);
    }
    return parse_atom(p);
}

static Expr *parse_pow(Parser *p);

/* The right operand of ROOT: minus signs, then an operand with the ^ and ROOT after it */
static Expr *parse_root_operand(Parser *p) {
    if (is_op(cur(p), "-")) {
        int line = advance(p)->line;
        return negate(parse_root_operand(p), line);
    }
    return parse_pow(p);
}

/* ROOT exists only in a CONST (qb64pe's const_eval, Exponent): it binds as ^ does, and its
 * left operand is the operand just before it, so a ^ b ROOT c is a ^ (b ROOT c) and
 * a ROOT b ^ c is a ROOT (b ^ c) (const_root) */
static Expr *parse_pow(Parser *p) {
    Expr *e = parse_atom(p);
    for (;;) {
        if (is_op(cur(p), "^")) {
            int line = advance(p)->line;
            e = binary(OP_POW, e, parse_pow_operand(p), line);
        } else if (is_kw(cur(p), "ROOT")) {
            int line = advance(p)->line;
            if (!p->in_const)
                fatal_at(line, "ROOT is only valid in a CONST");
            if (e->kind == EX_BINARY && e->op == OP_POW && !e->paren)
                e->b = binary(OP_ROOT, e->b, parse_root_operand(p), line);
            else
                e = binary(OP_ROOT, e, parse_root_operand(p), line);
        } else {
            return e;
        }
    }
}

static Expr *parse_neg(Parser *p) {
    if (is_op(cur(p), "-")) {
        int line = advance(p)->line;
        return negate(parse_neg(p), line);
    }
    if (is_op(cur(p), "+")) {
        advance(p);
        return parse_neg(p);
    }
    return parse_pow(p);
}

static Expr *parse_mul(Parser *p) {
    Expr *e = parse_neg(p);
    for (;;) {
        if (is_op(cur(p), "*")) {
            int line = advance(p)->line;
            e = binary(OP_MUL, e, parse_neg(p), line);
        } else if (is_op(cur(p), "/")) {
            int line = advance(p)->line;
            e = binary(OP_DIV, e, parse_neg(p), line);
        } else {
            return e;
        }
    }
}

static Expr *parse_idiv(Parser *p) {
    Expr *e = parse_mul(p);
    while (is_op(cur(p), "\\")) {
        int line = advance(p)->line;
        e = binary(OP_IDIV, e, parse_mul(p), line);
    }
    return e;
}

static Expr *parse_mod(Parser *p) {
    Expr *e = parse_idiv(p);
    while (is_kw(cur(p), "MOD")) {
        int line = advance(p)->line;
        e = binary(OP_MOD, e, parse_idiv(p), line);
    }
    return e;
}

static Expr *parse_add(Parser *p) {
    Expr *e = parse_mod(p);
    for (;;) {
        if (is_op(cur(p), "+")) {
            int line = advance(p)->line;
            e = binary(OP_ADD, e, parse_mod(p), line);
        } else if (is_op(cur(p), "-")) {
            int line = advance(p)->line;
            e = binary(OP_SUB, e, parse_mod(p), line);
        } else {
            return e;
        }
    }
}

static Op rel_op(Token *t) {
    if (t->kind != TK_OP)
        return OP_NONE;
    if (!strcmp(t->text, "=")) return OP_EQ;
    if (!strcmp(t->text, "<>")) return OP_NE;
    if (!strcmp(t->text, "<")) return OP_LT;
    if (!strcmp(t->text, ">")) return OP_GT;
    if (!strcmp(t->text, "<=")) return OP_LE;
    if (!strcmp(t->text, ">=")) return OP_GE;
    return OP_NONE;
}

static Expr *parse_rel(Parser *p) {
    Expr *e = parse_add(p);
    for (;;) {
        Token *t = cur(p);
        Op op = rel_op(t);
        if (op == OP_NONE)
            return e;
        advance(p);
        e = binary(op, e, parse_add(p), t->line);
    }
}

static Expr *parse_not(Parser *p) {
    if (is_kw(cur(p), "NOT")) {
        int line = advance(p)->line;
        Expr *e = new_expr(EX_UNARY, line);
        e->op = OP_NOT;
        e->a = parse_not(p);
        return e;
    }
    return parse_rel(p);
}

typedef Expr *(*ParseFn)(Parser *);

static Expr *parse_left(Parser *p, ParseFn next, const char *kw, Op op) {
    Expr *e = next(p);
    while (is_kw(cur(p), kw)) {
        int line = advance(p)->line;
        e = binary(op, e, next(p), line);
    }
    return e;
}

/* _NEGATE ranks between AND and NOT and only opens an operand of AND or a
 * lower operator: its operand runs through NOT and the comparisons, and
 * _NEGATE after NOT, a comparison, arithmetic or another _NEGATE is an
 * error in qb64pe (conformance/negate.bas, errors/negate_*). */
static Expr *parse_negate(Parser *p) {
    if (is_kw(cur(p), "_NEGATE")) {
        int line = advance(p)->line;
        Expr *e = new_expr(EX_UNARY, line);
        e->op = OP_NEGATE;
        e->a = parse_not(p);
        return e;
    }
    return parse_not(p);
}

static Expr *parse_and(Parser *p) { return parse_left(p, parse_negate, "AND", OP_AND); }
static Expr *parse_or(Parser *p) { return parse_left(p, parse_and, "OR", OP_OR); }
static Expr *parse_xor(Parser *p) { return parse_left(p, parse_or, "XOR", OP_XOR); }
static Expr *parse_eqv(Parser *p) { return parse_left(p, parse_xor, "EQV", OP_EQV); }
static Expr *parse_imp(Parser *p) { return parse_left(p, parse_eqv, "IMP", OP_IMP); }
static Expr *parse_andalso(Parser *p) { return parse_left(p, parse_imp, "_ANDALSO", OP_ANDALSO); }
static Expr *parse_expr(Parser *p) { return parse_left(p, parse_andalso, "_ORELSE", OP_ORELSE); }

QType px_as_type(Parser *p) {
    return parse_as_type(p, NULL, NULL, NULL);
}

Expr *px_variable(Parser *p) {
    Token *t = cur(p);
    if (t->kind != TK_IDENT)
        fatal_at(t->line, "expected a variable, found %s", tok_desc(t));
    advance(p);
    Expr *e = new_expr(cur(p)->kind == TK_LPAREN ? EX_CALL : EX_VAR, t->line);
    e->text = t->text;
    memcpy(e->suffix, t->suffix, sizeof e->suffix);
    e->deft = deft_of(p, t);
    if (e->kind == EX_CALL)
        call_args(p, e); /* an array element */
    return field_chain(p, e);
}

/* ---- statements ------------------------------------------------------------ */

typedef enum {
    STOP_NONE = 0, STOP_IF, STOP_NEXT, STOP_LOOP, STOP_WEND, STOP_CASE, STOP_PROC
} StopSet;

static int inline_if_depth;

static int at_stmt_end_at(Parser *p, int k) {
    Token *t = peek_at(p, k);
    return t->kind == TK_EOL || t->kind == TK_COLON || t->kind == TK_EOF ||
           (inline_if_depth && is_kw(t, "ELSE"));
}

static int at_stmt_end(Parser *p) {
    return at_stmt_end_at(p, 0);
}

int px_at_end(Parser *p) { return at_stmt_end(p); }

void px_data_add(Parser *p, const char *bytes, size_t n) {
    Program *prog = p->prog;
    if (prog->ndata + n > prog->data_cap) {
        prog->data_cap = (prog->ndata + n) * 2;
        prog->data = xrealloc(prog->data, prog->data_cap);
    }
    memcpy(prog->data + prog->ndata, bytes, n);
    prog->ndata += n;
}

static void expect_stmt_end(Parser *p) {
    if (!at_stmt_end(p))
        fatal_at(cur(p)->line, "unexpected %s", tok_desc(cur(p)));
}

void px_expect_end(Parser *p) { expect_stmt_end(p); }

void px_args(Parser *p, Stmt *s) {
    if (at_stmt_end(p))
        return;
    for (;;) {
        if (cur(p)->kind == TK_COMMA)
            px_add_arg(s, NULL);
        else
            px_add_arg(s, parse_expr(p));
        if (cur(p)->kind != TK_COMMA)
            break;
        advance(p);
    }
    expect_stmt_end(p);
}

static Stmt *parse_statement(Parser *p);
static void parse_block(Parser *p, Block *b, StopSet stops);

/* USING format; item {;|, item} [;|,]: the rest of the PRINT. A ; or ,
 * between the values only separates them (xprint). */
static void parse_print_using(Parser *p, Stmt *s) {
    int line = cur(p)->line;
    advance(p);
    if (at_stmt_end(p))
        fatal_at(line, "expected a format after PRINT USING");
    s->ufmt = parse_expr(p);
    if (cur(p)->kind != TK_SEMI)
        fatal_at(cur(p)->line, "expected ';' after the PRINT USING format, found %s", tok_desc(cur(p)));
    advance(p);
    if (at_stmt_end(p))
        fatal_at(line, "expected a value after the PRINT USING format");
    s->ufirst = s->nitems;
    for (;;) {
        s->items = xrealloc(s->items, (size_t)(s->nitems + 1) * sizeof *s->items);
        PrintItem *it = &s->items[s->nitems++];
        it->e = parse_expr(p);
        it->sep = 0;
        if (at_stmt_end(p))
            return;
        if (cur(p)->kind != TK_SEMI && cur(p)->kind != TK_COMMA)
            fatal_at(cur(p)->line, "expected ';', ',' or end of PRINT, found %s", tok_desc(cur(p)));
        it->sep = cur(p)->kind == TK_SEMI ? ';' : ',';
        advance(p);
        if (at_stmt_end(p))
            return;
    }
}

static Stmt *parse_print(Parser *p, int line) {
    Stmt *s = new_stmt(ST_PRINT, line);
    if (cur(p)->kind == TK_HASH) {
        advance(p);
        s->a = parse_expr(p);
        if (!at_stmt_end(p))
            px_expect(p, TK_COMMA, "',' after the file number");
    }
    while (!at_stmt_end(p)) {
        Token *t = cur(p);
        if (t->kind == TK_SEMI || t->kind == TK_COMMA) {
            /* separator with no item before it */
            s->items = xrealloc(s->items, (size_t)(s->nitems + 1) * sizeof *s->items);
            s->items[s->nitems].e = NULL;
            s->items[s->nitems].sep = t->kind == TK_SEMI ? ';' : ',';
            s->nitems++;
            advance(p);
            continue;
        }
        if (is_kw(t, "USING")) {
            parse_print_using(p, s);
            break;
        }
        s->items = xrealloc(s->items, (size_t)(s->nitems + 1) * sizeof *s->items);
        PrintItem *it = &s->items[s->nitems++];
        it->e = parse_expr(p);
        it->sep = 0;
        if (cur(p)->kind == TK_SEMI) {
            it->sep = ';';
            advance(p);
        } else if (cur(p)->kind == TK_COMMA) {
            it->sep = ',';
            advance(p);
        } else if (!at_stmt_end(p)) {
            fatal_at(cur(p)->line, "expected ';', ',' or end of PRINT, found %s", tok_desc(cur(p)));
        }
    }
    return s;
}

/* The type after AS. STRING * n (a number or a CONST name) sets *fixlen or
 * *fixname; fixlen is NULL where a fixed-length string is not allowed. A
 * name that is not a QB type is a TYPE, returned in *udt_name (sema checks
 * that it is defined). */
static QType parse_as_type(Parser *p, int *fixlen, char **fixname, char **udt_name) {
    Token *ty = cur(p);
    if (ty->kind != TK_IDENT)
        fatal_at(ty->line, "expected a type after AS, found %s", tok_desc(ty));
    int bit_uns = !strcmp(ty->text, "_UNSIGNED") && !ty->suffix[0] && peek_at(p, 1)->kind == TK_IDENT &&
                  !peek_at(p, 1)->suffix[0] && !strcmp(peek_at(p, 1)->text, "_BIT");
    if (bit_uns || (!strcmp(ty->text, "_BIT") && !ty->suffix[0])) {
        if (bit_uns)
            advance(p);
        advance(p);
        int n = 1;
        if (is_op(cur(p), "*")) {
            advance(p);
            Token *nt = cur(p);
            if (at_stmt_end(p))
                fatal_at(nt->line, "Expected _BIT * number");
            if (nt->kind != TK_NUMBER || !nt->is_int || nt->suffix[0])
                fatal_at(nt->line, "Number expected after *");
            if (nt->ival > 64)
                fatal_at(nt->line, "Cannot create a _BIT variable of size > 64 bits");
            if (nt->ival < 1)
                fatal_at(nt->line, "Cannot create a _BIT variable of size 0 bits");
            n = (int)nt->ival;
            advance(p);
        }
        return qt_bit(n, bit_uns);
    }
    if (!strcmp(ty->text, "_UNSIGNED") && !ty->suffix[0]) {
        advance(p);
        Token *base = cur(p);
        QType u = base->kind == TK_IDENT && !base->suffix[0] ? qt_unsigned_of(qt_from_name(base->text)) : QT_NONE;
        if (u == QT_NONE)
            fatal_at(base->line, "unsupported type '_UNSIGNED %s'", base->kind == TK_IDENT ? base->text : "");
        advance(p);
        return u;
    }
    QType qt = qt_from_name(ty->text);
    if (qt == QT_NONE && !ty->suffix[0] && udt_name && (ty->text[0] != '_' || !strcmp(ty->text, "_MEM"))) {
        advance(p);
        *udt_name = ty->text;
        return QT_UDT;
    }
    if (qt == QT_NONE || ty->suffix[0])
        fatal_at(ty->line, "unsupported type '%s%s'", ty->text, ty->suffix);
    advance(p);
    if (qt == QT_STRING && is_op(cur(p), "*")) {
        if (!fixlen)
            fatal_at(ty->line, "STRING * n is not allowed here");
        advance(p);
        Token *n = cur(p);
        int ctx = p->fixctx;
        int plain = n->kind == TK_NUMBER && n->is_int && !n->suffix[0] && isdigit((unsigned char)n->text[0]);
        if (plain && n->ival > 0 && n->ival < 1000000000) {
            *fixlen = (int)n->ival;
        } else if (n->kind == TK_IDENT && !n->suffix[0]) {
            *fixname = n->text;
        } else if (plain && n->ival == 0) {
            fatal_at(n->line, ctx == FIX_DIM ? "Cannot create a fixed string of length 0" : "Invalid number after STRING * type");
        } else if (ctx == FIX_PARAM && (at_stmt_end(p) || n->kind == TK_RPAREN || n->kind == TK_COMMA)) {
            fatal_at(n->line, "Illegal SUB/FUNCTION parameter");
        } else if (ctx == FIX_TYPE && at_stmt_end(p)) {
            fatal_at(n->line, "Undefined type");
        } else if (ctx == FIX_DIM && at_stmt_end(p)) {
            fatal_at(n->line, "Expected STRING * number/constant");
        } else {
            fatal_at(n->line, ctx == FIX_DIM ? "Number/Constant expected after *" : "Invalid number/constant after STRING * type");
        }
        advance(p);
    }
    return qt;
}

/* (lo TO hi, hi, ...) of an array declaration. DIM or REDIM name() with
 * empty parentheses declares a plain variable (conformance/arr_dim_nobounds);
 * a TYPE element needs bounds. */
static void parse_bounds(Parser *p, DimDecl *d, int empty_ok) {
    advance(p); /* ( */
    if (cur(p)->kind == TK_RPAREN) {
        if (!empty_ok)
            fatal_at(d->line, "an array needs bounds ('%s')", d->name);
        advance(p);
        return;
    }
    for (;;) {
        Expr *lo = NULL, *hi = parse_expr(p);
        if (px_accept_kw(p, "TO")) {
            lo = hi;
            hi = parse_expr(p);
        } else if (p->base && !(hi->kind == EX_NUM && hi->is_int && hi->ival == 0 && !hi->paren)) {
            /* qb64pe keeps a bare 0 as 0 TO 0 under OPTION BASE 1 */
            lo = new_expr(EX_NUM, hi->line);
            lo->is_int = 1;
            lo->ival = p->base;
            lo->lit_type = QT_INTEGER;
        }
        d->bounds = xrealloc(d->bounds, (size_t)(d->ndims + 1) * 2 * sizeof *d->bounds);
        d->bounds[2 * d->ndims] = lo;
        d->bounds[2 * d->ndims + 1] = hi;
        d->ndims++;
        if (cur(p)->kind != TK_COMMA)
            break;
        advance(p);
    }
    px_expect(p, TK_RPAREN, "')' after the array bounds");
}

/* The offset of the token after the parentheses that open at offset k */
static int after_parens(Parser *p, int k) {
    int depth = 0;
    for (;; k++) {
        TokKind t = peek_at(p, k)->kind;
        if (t == TK_LPAREN)
            depth++;
        else if (t == TK_RPAREN && --depth == 0)
            return k + 1;
        else if (t == TK_EOL || t == TK_EOF)
            return k;
    }
}

/* REDIM of an array element of a TYPE: base[(subscripts)].element...(bounds),
 * the last parentheses being the bounds (qb64pe source/qb64pe.bas, 'REDIM',
 * redimMemberHandled). d->member is the element, with no subscripts. */
static void parse_redim_member(Parser *p, DimDecl *d, Token *name) {
    Expr *e = new_expr(cur(p)->kind == TK_LPAREN ? EX_CALL : EX_VAR, name->line);
    e->text = name->text;
    memcpy(e->suffix, name->suffix, sizeof e->suffix);
    e->deft = deft_of(p, name);
    if (e->kind == EX_CALL)
        call_args(p, e);
    while (cur(p)->kind == TK_DOT) {
        advance(p);
        Token *f = cur(p);
        if (f->kind != TK_IDENT)
            fatal_at(f->line, "expected an element name after '.', found %s", tok_desc(f));
        advance(p);
        Expr *x = new_expr(EX_FIELD, f->line);
        x->a = e;
        x->text = f->text;
        memcpy(x->suffix, f->suffix, sizeof x->suffix);
        e = x;
        if (cur(p)->kind != TK_LPAREN)
            continue;
        if (peek_at(p, after_parens(p, 0))->kind == TK_DOT) {
            x->has_args = 1;
            call_args(p, x);
        } else {
            parse_bounds(p, d, 0);
        }
    }
    if (!d->ndims)
        fatal_at(name->line, "Expected array-name");
    d->member = e;
}

/* DIM, REDIM when redim is set, STATIC when is_static is set; each as
 * "name[(bounds)] [AS type], ..." or "AS type name[(bounds)], ...". REDIM of
 * a name without bounds declares a variable as DIM does
 * (conformance/redim_scalar). The messages are qb64pe's (source/qb64pe.bas,
 * 'new dim syntax'). */
static Stmt *parse_dim(Parser *p, int line, int redim, int is_static) {
    Stmt *s = new_stmt(ST_DIM, line);
    s->mode = redim;
    s->static_decl = is_static;
    const char *kw = redim ? "REDIM" : is_static ? "STATIC" : "DIM";
    if (redim && px_accept_kw(p, "_PRESERVE"))
        s->preserve = 1;
    if (!is_static && px_accept_kw(p, "SHARED"))
        s->shared = 1;
    DimDecl list;
    memset(&list, 0, sizeof list);
    list.as_type = QT_NONE;
    int as_list = px_accept_kw(p, "AS");
    if (as_list) {
        if (!at_stmt_end(p))
            list.as_type = parse_as_type(p, &list.fixlen, &list.fixname, &list.udt_name);
        if (at_stmt_end(p))
            fatal_at(line, "Expected %s AS type variable-list or %s variable-name AS type", kw, kw);
    }
    for (;;) {
        Token *t = cur(p);
        if (as_list && at_stmt_end(p))
            fatal_at(line, "Expected %s AS type variable-list or %s variable-name AS type", kw, kw);
        if (!as_list && s->ndecls && is_kw(t, "AS"))
            fatal_at(t->line, "DIM: Expected ,");
        if (t->kind != TK_IDENT)
            fatal_at(t->line, "expected a variable name in %s, found %s", kw, tok_desc(t));
        advance(p);
        s->decls = xrealloc(s->decls, (size_t)(s->ndecls + 1) * sizeof *s->decls);
        DimDecl *d = &s->decls[s->ndecls++];
        *d = list;
        d->name = t->text;
        memcpy(d->suffix, t->suffix, sizeof d->suffix);
        d->deft = deft_of(p, t);
        d->line = t->line;
        if (as_list && d->suffix[0])
            fatal_at(d->line, "Cannot use type symbol with %s AS type variable-list (%s)", kw, d->suffix);
        int paren = cur(p)->kind == TK_LPAREN;
        if (redim && peek_at(p, paren ? after_parens(p, 0) : 0)->kind == TK_DOT) {
            parse_redim_member(p, d, t);
            if (is_kw(cur(p), "AS"))
                fatal_at(cur(p)->line, "DIM: Expected ,");
            paren = 1;
        } else if (paren) {
            parse_bounds(p, d, 1);
            /* STATIC name() is an array, not allocated before a REDIM (conformance/static_array_redim) */
            if (is_static && !d->ndims)
                d->ndims = -1;
        }
        if (as_list && cur(p)->kind != TK_COMMA && !at_stmt_end(p))
            fatal_at(d->line, s->ndecls == 1 && !paren ? "Unknown type" : "DIM: Expected ,");
        if (!as_list && px_accept_kw(p, "AS")) {
            if (d->suffix[0])
                fatal_at(d->line, "'%s%s' has a type suffix and an AS clause", d->name, d->suffix);
            d->as_type = parse_as_type(p, &d->fixlen, &d->fixname, &d->udt_name);
        }
        if (cur(p)->kind != TK_COMMA)
            break;
        advance(p);
    }
    return s;
}

/* The type of _DEFINE ... AS type, the tokens [from, to): one of the names qb64pe's
 * type2symbol knows, compared as text (source/utilities/type.bas). *text gets the type as
 * written, for its message. Returns QT_NONE for a name type2symbol rejects. */
static QType define_type(Parser *p, int from, int to, char *text, size_t size, int *fixed) {
    StrBuf b;
    sb_init(&b);
    for (int k = from; k < to; k++) {
        Token *t = peek_at(p, k);
        if (k > from)
            sb_putc(&b, ' ');
        sb_printf(&b, "%s%s", t->text ? t->text : "", t->kind == TK_IDENT || t->kind == TK_NUMBER ? t->suffix : "");
    }
    char *s = sb_take(&b);
    snprintf(text, size, "%s", s);
    static const struct {
        const char *name;
        QType t;
    } names[] = {
        {"SINGLE", QT_SINGLE}, {"DOUBLE", QT_DOUBLE}, {"_FLOAT", QT_FLOAT},
        {"_UNSIGNED _BYTE", QT_UBYTE}, {"_BYTE", QT_BYTE}, {"_UNSIGNED INTEGER", QT_UINTEGER},
        {"INTEGER", QT_INTEGER}, {"_UNSIGNED LONG", QT_ULONG}, {"LONG", QT_LONG},
        {"_UNSIGNED _INTEGER64", QT_UINT64}, {"_INTEGER64", QT_INT64},
        {"_UNSIGNED _OFFSET", QT_UOFFSET}, {"_OFFSET", QT_OFFSET}, {"STRING", QT_STRING},
    };
    QType r = QT_NONE;
    *fixed = 0;
    for (size_t i = 0; i < sizeof names / sizeof names[0]; i++)
        if (!strcmp(s, names[i].name))
            r = names[i].t;
    int uns = !strncmp(s, "_UNSIGNED _BIT", 14);
    if (uns || !strncmp(s, "_BIT", 4)) {
        const char *d = s + (uns ? 14 : 4);
        int n = 0;
        if (!*d)
            n = 1;
        else if (!strncmp(d, " * ", 3) && d[3] && strspn(d + 3, "0123456789") == strlen(d + 3) && strlen(d + 3) < 4)
            n = atoi(d + 3);
        if (n >= 1 && n <= 64)
            r = qt_bit(n, uns);
    }
    if (r == QT_NONE && !strncmp(s, "STRING * ", 9) && s[9]) {
        const char *d = s + 9;
        while (*d >= '0' && *d <= '9')
            d++;
        if (!*d && strspn(s + 9, "0") < strlen(s + 9)) {
            /* the symbol is $ and VAL of the digits (type2symbol), so STRING * 007 is STRING * 7 */
            double v = atof(s + 9);
            if (v > QB_DEFFIX_MAX)
                fatal_at(peek_at(p, from)->line, "_DEFINE AS %s is not supported: the length is over %d", s, QB_DEFFIX_MAX);
            *fixed = (int)v;
        }
    }
    free(s);
    return r;
}

/* DEFINT, DEFLNG, DEFSNG, DEFDBL, DEFSTR letters and _DEFINE letters AS type: letters
 * are single letters or _, alone or as a range (either way round), separated by commas.
 * They set the type of every unsuffixed name that starts with one of them from here
 * on (deft_of). The messages are qb64pe's (source/qb64pe.bas, 'predefine:';
 * conformance/errors/deftype_*). */
static void parse_deftype(Parser *p, const char *kw, int line) {
    static const struct {
        const char *kw;
        QType t;
    } defs[] = {{"DEFINT", QT_INTEGER}, {"DEFLNG", QT_LONG}, {"DEFSNG", QT_SINGLE},
                {"DEFDBL", QT_DOUBLE}, {"DEFSTR", QT_STRING}, {"_DEFINE", QT_NONE}};
    QType t = QT_NONE;
    for (size_t i = 0; i < sizeof defs / sizeof defs[0]; i++)
        if (!strcmp(kw, defs[i].kw))
            t = defs[i].t;
    int n = 0, as = -1;
    while (!at_stmt_end_at(p, n)) {
        if (is_kw(peek_at(p, n), "AS"))
            as = n;
        n++;
    }
    if (n == 0)
        fatal_at(line, "Syntax error");
    int last = n;
    char text[200] = "";
    int fixed = 0;
    if (t == QT_NONE) {
        if (as <= 0 || as == n - 1)
            fatal_at(line, "_DEFINE: Expected ... AS ...");
        t = define_type(p, as + 1, n, text, sizeof text, &fixed);
        last = as;
    }
    int k = 0, first = -1;
    for (;;) {
        for (int range = 0;; range = 1) {
            Token *e = peek_at(p, k);
            char c = e->kind == TK_IDENT && !e->suffix[0] && strlen(e->text) == 1 ? e->text[0] : 0;
            if (!(c == '_' || (c >= 'A' && c <= 'Z')))
                fatal_at(line, "_DEFINE: Expected an alphabet letter or the underscore character (_)");
            int idx = c == '_' ? 26 : c - 'A';
            if (fixed)
                t = deft_fix(fixed);
            if (t == QT_NONE)
                fatal_at(line, "Cannot convert type (%s) to symbol", text);
            if (!range) {
                first = idx;
                p->deft[idx] = t;
            } else {
                for (int i = first < idx ? first : idx; i <= (first < idx ? idx : first); i++)
                    p->deft[i] = t;
            }
            if (++k == last) {
                p->pos += n;
                return;
            }
            Token *sep = peek_at(p, k);
            if (range) {
                if (sep->kind != TK_COMMA)
                    fatal_at(line, "_DEFINE: Expected ,");
                break;
            }
            if (sep->kind == TK_COMMA)
                break;
            if (!is_op(sep, "-"))
                fatal_at(line, "_DEFINE: Expected - or ,");
            if (++k == last)
                fatal_at(line, "_DEFINE: Syntax incomplete");
        }
        k++;
    }
}

/* SHARED name[()] [AS type], ... or SHARED AS type name[()], ... in a SUB or
 * FUNCTION; the messages are qb64pe's (source/qb64pe.bas, 'SHARED (SUB)') */
static Stmt *parse_shared(Parser *p, int line) {
    if (!p->proc)
        fatal_at(line, "SHARED must be used within a SUB/FUNCTION");
    if (at_stmt_end(p))
        fatal_at(line, "Expected SHARED ...");
    Stmt *s = new_stmt(ST_SHARED, line);
    DimDecl list;
    memset(&list, 0, sizeof list);
    list.as_type = QT_NONE;
    int as_list = px_accept_kw(p, "AS");
    if (as_list)
        list.as_type = parse_as_type(p, &list.fixlen, &list.fixname, &list.udt_name);
    for (;;) {
        Token *t = cur(p);
        if (t->kind != TK_IDENT)
            fatal_at(t->line, "expected a variable name in SHARED, found %s", tok_desc(t));
        advance(p);
        s->decls = xrealloc(s->decls, (size_t)(s->ndecls + 1) * sizeof *s->decls);
        DimDecl *d = &s->decls[s->ndecls++];
        *d = list;
        d->name = t->text;
        memcpy(d->suffix, t->suffix, sizeof d->suffix);
        d->deft = deft_of(p, t);
        d->line = t->line;
        if (as_list && d->suffix[0])
            fatal_at(d->line, "Cannot use type symbol with SHARED AS type variable-list (%s)", d->suffix);
        if (cur(p)->kind == TK_LPAREN) {
            advance(p);
            if (cur(p)->kind != TK_RPAREN)
                fatal_at(d->line, "Expected ()");
            advance(p);
            d->ndims = -1;
        }
        if (!as_list && px_accept_kw(p, "AS")) {
            d->as_type = parse_as_type(p, &d->fixlen, &d->fixname, &d->udt_name);
            if (d->suffix[0])
                fatal_at(d->line, "Expected symbol or AS type after variable name");
        }
        if (cur(p)->kind != TK_COMMA)
            break;
        advance(p);
    }
    return s;
}

/* "AS type element[(bounds)], ..." in a TYPE; the messages are qb64pe's
 * (source/qb64pe.bas, 'new AS type element-list syntax') */
static void parse_type_as_list(Parser *p, Udt *u) {
    const char *expected = "Expected element-name AS type, AS type element-list, or END TYPE";
    int line = cur(p)->line;
    advance(p); /* AS */
    DimDecl list;
    memset(&list, 0, sizeof list);
    if (at_stmt_end(p))
        fatal_at(line, "%s", expected);
    list.as_type = parse_as_type(p, &list.fixlen, &list.fixname, &list.udt_name);
    if (qt_is_bit(list.as_type))
        fatal_at(line, "Cannot use _BIT inside user defined types");
    for (int first = 1;; first = 0) {
        Token *t = cur(p);
        if (t->kind != TK_IDENT || t->suffix[0])
            fatal_at(line, "%s", first ? expected : "Expected element-name");
        advance(p);
        u->decls = xrealloc(u->decls, (size_t)(u->ndecls + 1) * sizeof *u->decls);
        DimDecl *d = &u->decls[u->ndecls++];
        *d = list;
        d->name = t->text;
        d->line = t->line;
        if (cur(p)->kind == TK_LPAREN)
            parse_bounds(p, d, 0);
        if (at_stmt_end(p))
            return;
        if (cur(p)->kind != TK_COMMA)
            fatal_at(line, "Expected,");
        advance(p);
        if (at_stmt_end(p))
            fatal_at(line, "Expected element-name");
    }
}

/* TYPE name, then one "element[(bounds)] AS type" or "AS type element[(bounds)],
 * ..." per statement, END TYPE */
static Stmt *parse_type(Parser *p, int line) {
    Token *n = cur(p);
    if (n->kind != TK_IDENT || n->suffix[0])
        fatal_at(n->line, "expected a TYPE name, found %s", tok_desc(n));
    advance(p);
    expect_stmt_end(p);
    Udt *u = xcalloc(1, sizeof *u);
    u->name = n->text;
    u->line = line;
    int end_line = line;
    for (Udt *o = p->prog->udts; o; o = o->next)
        if (!strcmp(o->name, u->name))
            fatal_at(line, "Name already in use (%s)", u->name);
    for (;;) {
        while (cur(p)->kind == TK_EOL || cur(p)->kind == TK_COLON)
            advance(p);
        Token *t = cur(p);
        if (t->kind == TK_EOF)
            fatal_at(line, "TYPE without END TYPE");
        if (is_kw(t, "END") && (is_kw(peek_at(p, 1), "SUB") || is_kw(peek_at(p, 1), "FUNCTION")))
            fatal_at(t->line, "Expected END TYPE");
        if (is_kw(t, "END") && is_kw(peek_at(p, 1), "TYPE")) {
            end_line = t->line;
            advance(p);
            advance(p);
            break;
        }
        if (is_kw(t, "AS")) {
            parse_type_as_list(p, u);
            continue;
        }
        if (t->kind != TK_IDENT)
            fatal_at(t->line, "expected an element name in TYPE %s, found %s", u->name, tok_desc(t));
        advance(p);
        u->decls = xrealloc(u->decls, (size_t)(u->ndecls + 1) * sizeof *u->decls);
        DimDecl *d = &u->decls[u->ndecls++];
        memset(d, 0, sizeof *d);
        d->name = t->text;
        memcpy(d->suffix, t->suffix, sizeof d->suffix);
        d->line = t->line;
        if (cur(p)->kind == TK_LPAREN)
            parse_bounds(p, d, 0);
        if (d->suffix[0] || !px_accept_kw(p, "AS"))
            fatal_at(t->line, "an element of a TYPE needs 'AS type' and no suffix ('%s%s')", t->text, t->suffix);
        Token *bit = is_kw(cur(p), "_UNSIGNED") ? peek_at(p, 1) : cur(p);
        if (is_kw(bit, "_BIT"))
            fatal_at(t->line, "Cannot use _BIT inside user defined types");
        p->fixctx = FIX_TYPE;
        d->as_type = parse_as_type(p, &d->fixlen, &d->fixname, &d->udt_name);
        p->fixctx = FIX_DIM;
        expect_stmt_end(p);
    }
    if (u->ndecls == 0)
        fatal_at(end_line, "No elements defined in TYPE");
    Udt **tail = &p->prog->udts;
    while (*tail)
        tail = &(*tail)->next;
    *tail = u;
    Stmt *s = new_stmt(ST_TYPE, line);
    s->udt = u;
    return s;
}

static Stmt *parse_const(Parser *p, int line) {
    Stmt *s = new_stmt(ST_CONST, line);
    for (;;) {
        Token *t = cur(p);
        if (t->kind != TK_IDENT)
            fatal_at(t->line, "expected a name in CONST, found %s", tok_desc(t));
        advance(p);
        s->decls = xrealloc(s->decls, (size_t)(s->ndecls + 1) * sizeof *s->decls);
        DimDecl *d = &s->decls[s->ndecls++];
        d->name = t->text;
        memcpy(d->suffix, t->suffix, sizeof d->suffix);
        d->as_type = QT_NONE;
        d->line = t->line;
        if (!is_op(cur(p), "="))
            fatal_at(cur(p)->line, "expected '=' in CONST, found %s", tok_desc(cur(p)));
        advance(p);
        p->in_const = 1;
        px_add_arg(s, parse_expr(p));
        p->in_const = 0;
        if (cur(p)->kind != TK_COMMA)
            break;
        advance(p);
    }
    expect_stmt_end(p);
    return s;
}

static Stmt *goto_stmt(int line, const char *label) {
    Stmt *g = new_stmt(ST_GOTO, line);
    g->label = xstrdup(label);
    return g;
}

/* A ':' just before the ELSE of a single-line IF belongs to the branch before it (if_colon_else) */
static void skip_colon_before_else(Parser *p) {
    if (cur(p)->kind == TK_COLON && is_kw(peek_at(p, 1), "ELSE"))
        advance(p);
}

/* After THEN/ELSE on one line: statements separated by ':'; a line number
 * alone is a GOTO. */
static void parse_inline(Parser *p, Block *b) {
    if (cur(p)->kind == TK_NUMBER && cur(p)->is_int) {
        Token *n = advance(p);
        block_push(b, goto_stmt(n->line, n->text));
        skip_colon_before_else(p);
        return;
    }
    for (;;) {
        Stmt *st = parse_statement(p);
        if (st)
            block_push(b, st);
        skip_colon_before_else(p);
        if (cur(p)->kind == TK_COLON) {
            advance(p);
            continue;
        }
        break;
    }
}

static Stmt *parse_if(Parser *p, int line) {
    Stmt *s = new_stmt(ST_IF, line);
    Expr *cond = parse_expr(p);
    /* IF cond GOTO label: qb64pe takes the GOTO as the whole single-line body (if_goto_nothen) */
    if (!px_accept_kw(p, "THEN") && !is_kw(cur(p), "GOTO"))
        expect_kw(p, "THEN");
    s->conds = xmalloc(sizeof *s->conds);
    s->cond_lines = xmalloc(sizeof *s->cond_lines);
    s->blocks = xcalloc(1, sizeof *s->blocks);
    s->conds[0] = cond;
    s->cond_lines[0] = line;
    s->nconds = 1;
    if (cur(p)->kind != TK_EOL && cur(p)->kind != TK_EOF) {
        /* single-line IF */
        inline_if_depth++;
        parse_inline(p, &s->blocks[0]);
        if (px_accept_kw(p, "ELSE")) {
            s->else_block = xcalloc(1, sizeof *s->else_block);
            parse_inline(p, s->else_block);
        }
        inline_if_depth--;
        return s;
    }
    /* block IF */
    int saved = inline_if_depth;
    inline_if_depth = 0;
    parse_block(p, &s->blocks[0], STOP_IF);
    for (;;) {
        Token *t = cur(p);
        if (is_kw(t, "ELSEIF")) {
            int cline = advance(p)->line;
            Expr *c = parse_expr(p);
            expect_kw(p, "THEN");
            s->conds = xrealloc(s->conds, (size_t)(s->nconds + 1) * sizeof *s->conds);
            s->cond_lines = xrealloc(s->cond_lines, (size_t)(s->nconds + 1) * sizeof *s->cond_lines);
            s->blocks = xrealloc(s->blocks, (size_t)(s->nconds + 1) * sizeof *s->blocks);
            s->conds[s->nconds] = c;
            s->cond_lines[s->nconds] = cline;
            memset(&s->blocks[s->nconds], 0, sizeof(Block));
            parse_block(p, &s->blocks[s->nconds], STOP_IF);
            s->nconds++;
            continue;
        }
        if (is_kw(t, "ELSE")) {
            advance(p);
            s->else_block = xcalloc(1, sizeof *s->else_block);
            parse_block(p, s->else_block, STOP_IF);
            continue;
        }
        if (is_kw(t, "END") && is_kw(peek_at(p, 1), "IF")) {
            advance(p);
            advance(p);
            break;
        }
        if (is_kw(t, "ENDIF")) {
            advance(p);
            break;
        }
        fatal_at(line, "IF block without END IF");
    }
    inline_if_depth = saved;
    return s;
}

static void push_loop(Parser *p, Stmt *s) {
    if (p->nloops == (int)(sizeof p->loops / sizeof p->loops[0]))
        fatal_at(s->line, "loops nested too deeply");
    p->loops[p->nloops++] = s;
}

static Stmt *parse_for(Parser *p, int line) {
    Stmt *s = new_stmt(ST_FOR, line);
    Token *v = cur(p);
    if (v->kind != TK_IDENT)
        fatal_at(v->line, "expected a variable after FOR, found %s", tok_desc(v));
    s->var = px_variable(p);
    if (!is_op(cur(p), "="))
        fatal_at(cur(p)->line, "expected '=' in FOR, found %s", tok_desc(cur(p)));
    advance(p);
    s->start = parse_expr(p);
    expect_kw(p, "TO");
    s->limit = parse_expr(p);
    if (px_accept_kw(p, "STEP"))
        s->step = parse_expr(p);
    s->uid = ++p->uid;
    s->body = xcalloc(1, sizeof *s->body);
    int saved = inline_if_depth;
    inline_if_depth = 0;
    push_loop(p, s);
    parse_block(p, s->body, STOP_NEXT);
    p->nloops--;
    inline_if_depth = saved;
    if (!is_kw(cur(p), "NEXT"))
        fatal_at(line, "FOR without NEXT");
    advance(p);
    if (cur(p)->kind == TK_IDENT) {
        Token *n = advance(p);
        if (strcmp(n->text, v->text) || strcmp(n->suffix, v->suffix))
            fatal_at(n->line, "NEXT %s%s does not match FOR %s%s", n->text, n->suffix, v->text, v->suffix);
        if (cur(p)->kind == TK_COMMA)
            fatal_at(n->line, "NEXT with several variables is not supported yet");
    }
    return s;
}

static void parse_do_cond(Parser *p, Stmt *s, int pos) {
    if (is_kw(cur(p), "WHILE") || is_kw(cur(p), "UNTIL")) {
        if (s->cond_pos)
            fatal_at(cur(p)->line, "DO with a condition at both ends");
        s->until = is_kw(cur(p), "UNTIL");
        advance(p);
        s->cond = parse_expr(p);
        s->cond_pos = pos;
    }
}

static Stmt *parse_do(Parser *p, int line) {
    Stmt *s = new_stmt(ST_DO, line);
    s->uid = ++p->uid;
    parse_do_cond(p, s, 1);
    s->body = xcalloc(1, sizeof *s->body);
    int saved = inline_if_depth;
    inline_if_depth = 0;
    push_loop(p, s);
    parse_block(p, s->body, STOP_LOOP);
    p->nloops--;
    inline_if_depth = saved;
    if (!is_kw(cur(p), "LOOP"))
        fatal_at(line, "DO without LOOP");
    s->loop_line = cur(p)->line;
    advance(p);
    parse_do_cond(p, s, 2);
    return s;
}

static Stmt *parse_while(Parser *p, int line) {
    Stmt *s = new_stmt(ST_DO, line);
    s->uid = ++p->uid;
    s->cond = parse_expr(p);
    s->cond_pos = 1;
    s->body = xcalloc(1, sizeof *s->body);
    int saved = inline_if_depth;
    inline_if_depth = 0;
    push_loop(p, s);
    parse_block(p, s->body, STOP_WEND);
    p->nloops--;
    inline_if_depth = saved;
    if (!is_kw(cur(p), "WEND"))
        fatal_at(line, "WHILE without WEND");
    advance(p);
    return s;
}

static Stmt *parse_select(Parser *p, int line) {
    Stmt *s = new_stmt(ST_SELECT, line);
    if (px_accept_kw(p, "EVERYCASE"))
        s->mode = 1;
    else if (!px_accept_kw(p, "CASE"))
        fatal_at(line, "Expected CASE or EVERYCASE");
    s->sel = parse_expr(p);
    s->uid = ++p->uid;
    int saved = inline_if_depth;
    inline_if_depth = 0;
    for (;;) {
        while (cur(p)->kind == TK_EOL || cur(p)->kind == TK_COLON)
            advance(p);
        Token *t = cur(p);
        if (is_kw(t, "END") && is_kw(peek_at(p, 1), "SELECT")) {
            advance(p);
            advance(p);
            break;
        }
        if (is_kw(t, "ENDSELECT")) {
            advance(p);
            break;
        }
        /* a label on the first CASE's line comes after the selector, before
         * any CASE is tested (qb64pe; conformance/erl) */
        if (!s->ncases && t->line_start &&
            ((t->kind == TK_NUMBER && t->is_int) || (t->kind == TK_IDENT && peek_at(p, 1)->kind == TK_COLON))) {
            Stmt *l = parse_statement(p);
            if (l && l->kind == ST_LABEL) {
                if (!s->body)
                    s->body = xcalloc(1, sizeof *s->body);
                block_push(s->body, l);
                continue;
            }
            fatal_at(t->line, "expected CASE or END SELECT, found %s", tok_desc(t));
        }
        if (!is_kw(t, "CASE"))
            fatal_at(t->line, "expected CASE or END SELECT, found %s", tok_desc(t));
        advance(p);
        s->cases = xrealloc(s->cases, (size_t)(s->ncases + 1) * sizeof *s->cases);
        CaseClause *c = &s->cases[s->ncases++];
        memset(c, 0, sizeof *c);
        c->line = t->line;
        if (!px_accept_kw(p, "ELSE")) {
            for (;;) {
                c->items = xrealloc(c->items, (size_t)(c->nitems + 1) * sizeof *c->items);
                CaseItem *it = &c->items[c->nitems++];
                memset(it, 0, sizeof *it);
                if (px_accept_kw(p, "IS")) {
                    it->kind = 2;
                    it->op = rel_op(cur(p));
                    if (it->op == OP_NONE)
                        fatal_at(cur(p)->line, "expected a comparison after CASE IS, found %s", tok_desc(cur(p)));
                    advance(p);
                    it->a = parse_expr(p);
                } else {
                    it->a = parse_expr(p);
                    if (px_accept_kw(p, "TO")) {
                        it->kind = 1;
                        it->b = parse_expr(p);
                    }
                }
                if (cur(p)->kind != TK_COMMA)
                    break;
                advance(p);
            }
        }
        parse_block(p, &c->body, STOP_CASE);
    }
    inline_if_depth = saved;
    return s;
}

static Stmt *parse_exit(Parser *p, int line) {
    Stmt *s = new_stmt(ST_EXIT, line);
    Token *t = cur(p);
    if (is_kw(t, "DO") || is_kw(t, "FOR") || is_kw(t, "WHILE")) {
        s->exit_kind = is_kw(t, "FOR") ? EXIT_FOR : EXIT_DO;
        advance(p);
        for (int i = p->nloops - 1; i >= 0; i--) {
            Stmt *l = p->loops[i];
            if ((s->exit_kind == EXIT_FOR) == (l->kind == ST_FOR)) {
                s->target_loop = l;
                l->exit_used = 1;
                break;
            }
        }
        if (!s->target_loop)
            fatal_at(line, "EXIT %s outside a %s loop", t->text, t->text);
        return s;
    }
    if (is_kw(t, "SUB") || is_kw(t, "FUNCTION")) {
        s->exit_kind = is_kw(t, "SUB") ? EXIT_SUB : EXIT_FUNCTION;
        advance(p);
        if (!p->proc || p->proc->is_func != (s->exit_kind == EXIT_FUNCTION))
            fatal_at(line, "EXIT %s outside a %s", t->text, t->text);
        p->proc->exit_used = 1;
        return s;
    }
    fatal_at(line, "expected DO, FOR, SUB or FUNCTION after EXIT, found %s", tok_desc(t));
}

static Stmt *parse_continue(Parser *p, int line) {
    Stmt *s = new_stmt(ST_EXIT, line);
    s->exit_kind = EXIT_CONTINUE;
    if (!at_stmt_end(p))
        fatal_at(line, "_CONTINUE takes no arguments");
    if (!p->nloops)
        fatal_at(line, "_CONTINUE outside DO..LOOP/FOR..NEXT/WHILE..WEND block");
    s->target_loop = p->loops[p->nloops - 1];
    s->target_loop->continue_used = 1;
    return s;
}

static char *label_name(Parser *p) {
    Token *t = cur(p);
    if (t->kind == TK_NUMBER && t->is_int) {
        advance(p);
        return t->text;
    }
    if (t->kind == TK_IDENT && !t->suffix[0]) {
        advance(p);
        return t->text;
    }
    fatal_at(t->line, "expected a label, found %s", tok_desc(t));
}

static Stmt *parse_on(Parser *p, int line) {
    if (!px_accept_kw(p, "ERROR")) {
        Stmt *s = new_stmt(ST_ON, line);
        s->value = parse_expr(p);
        int gosub = is_kw(cur(p), "GOSUB");
        if (!gosub && !is_kw(cur(p), "GOTO"))
            fatal_at(line, "expected GOTO or GOSUB after ON, found %s", tok_desc(cur(p)));
        advance(p);
        s->mode = gosub;
        do {
            Stmt *t = new_stmt(gosub ? ST_GOSUB : ST_GOTO, line);
            t->label = label_name(p);
            s->targets = xrealloc(s->targets, (size_t)(s->ntargets + 1) * sizeof *s->targets);
            s->targets[s->ntargets++] = t;
        } while (px_accept(p, TK_COMMA));
        return s;
    }
    expect_kw(p, "GOTO");
    Stmt *s = new_stmt(ST_ONERROR, line);
    /* the handler history (mode 1 _NEWHANDLER label, 2 _LASTHANDLER); qb64pe's messages */
    if (is_kw(cur(p), "_NEWHANDLER") || is_kw(cur(p), "_LASTHANDLER")) {
        int last = is_kw(cur(p), "_LASTHANDLER");
        advance(p);
        if (last) {
            if (!at_stmt_end(p))
                fatal_at(line, "No label allowed after _LASTHANDLER");
            s->mode = 2;
            s->label = xstrdup("");
            return s;
        }
        if (at_stmt_end(p))
            fatal_at(line, "Expected: ON ERROR GOTO [_NEWHANDLER] label");
        if (cur(p)->kind == TK_NUMBER && cur(p)->is_int && cur(p)->ival == 0)
            fatal_at(line, "Zero not allowed after _NEWHANDLER");
        s->mode = 1;
        s->label = label_name(p);
        return s;
    }
    if (cur(p)->kind == TK_NUMBER && cur(p)->is_int && cur(p)->ival == 0) {
        advance(p);
        s->label = xstrdup("");
    } else {
        s->label = label_name(p);
    }
    return s;
}

static Stmt *parse_resume(Parser *p, int line) {
    Stmt *s = new_stmt(ST_RESUME, line);
    if (px_accept_kw(p, "NEXT")) {
        s->resume_next = 1;
        return s;
    }
    if (at_stmt_end(p) || (cur(p)->kind == TK_NUMBER && cur(p)->is_int && cur(p)->ival == 0)) {
        if (!at_stmt_end(p))
            advance(p);
        s->resume_retry = 1;
        p->prog->has_retry = 1;
        return s;
    }
    s->label = label_name(p);
    return s;
}

/* name [args] / CALL name[(args)] */
static Stmt *parse_call(Parser *p, Token *name, int with_call) {
    Stmt *s = new_stmt(ST_CALL, name->line);
    s->name = name->text;
    if (name->suffix[0])
        fatal_at(name->line, "a SUB name cannot have a type suffix ('%s%s')", name->text, name->suffix);
    if (with_call) {
        if (cur(p)->kind == TK_LPAREN) {
            advance(p);
            if (cur(p)->kind == TK_RPAREN)
                fatal_at(name->line, "CALL %s() with empty parentheses: leave them out", name->text);
            for (;;) {
                px_add_arg(s, parse_expr(p));
                if (cur(p)->kind != TK_COMMA)
                    break;
                advance(p);
            }
            px_expect(p, TK_RPAREN, "')'");
        }
        expect_stmt_end(p);
        return s;
    }
    if (at_stmt_end(p))
        return s;
    for (;;) {
        px_add_arg(s, parse_expr(p));
        if (cur(p)->kind != TK_COMMA)
            break;
        advance(p);
    }
    expect_stmt_end(p);
    return s;
}

/* SUB or FUNCTION name and (parameters); BYVAL only in DECLARE LIBRARY.
 * The current token is the name. */
static Proc *parse_proc_head(Parser *p, int is_func, int line, int lib) {
    Token *n = cur(p);
    if (n->kind != TK_IDENT)
        fatal_at(n->line, "expected a name after %s, found %s", is_func ? "FUNCTION" : "SUB", tok_desc(n));
    advance(p);
    Proc *pr = xcalloc(1, sizeof *pr);
    pr->name = n->text;
    pr->is_func = is_func;
    pr->line = line;
    if (is_func) {
        QType t = n->suffix[0] ? qt_from_suffix(n->suffix) : deft_of(p, n);
        pr->ret = deft_type(t);
        pr->retfix = deft_fixlen(t);
    } else if (n->suffix[0])
        fatal_at(n->line, "a SUB name cannot have a type suffix");
    if (lib) {
        if (px_accept_kw(p, "ALIAS")) {
            Token *a = cur(p);
            if (a->kind != TK_STRING || !a->len)
                fatal_at(a->line, "expected a C name in quotes after ALIAS, found %s", tok_desc(a));
            advance(p);
            pr->lib_cname = xstrndup(a->text, a->len);
            pr->lib_alias = 1;
        } else {
            pr->lib_cname = xstrdup(n->text);
        }
    }
    if (px_accept(p, TK_LPAREN) && !px_accept(p, TK_RPAREN)) {
        for (;;) {
            int byval = 0;
            if (is_kw(cur(p), "BYVAL")) {
                if (!lib)
                    fatal_at(cur(p)->line, "BYVAL parameters are not supported yet");
                advance(p);
                byval = 1;
            }
            Token *a = cur(p);
            if (a->kind != TK_IDENT)
                fatal_at(a->line, "expected a parameter name, found %s", tok_desc(a));
            advance(p);
            pr->params = xrealloc(pr->params, (size_t)(pr->nparams + 1) * sizeof *pr->params);
            Param *pa = &pr->params[pr->nparams++];
            memset(pa, 0, sizeof *pa);
            pa->byval = byval;
            if (px_accept(p, TK_LPAREN)) {
                px_expect(p, TK_RPAREN, "')' after an array parameter's name");
                pa->is_array = 1;
            }
            pa->name = a->text;
            memcpy(pa->suffix, a->suffix, sizeof pa->suffix);
            pa->line = a->line;
            pa->type = a->suffix[0] ? qt_from_suffix(a->suffix) : deft_of(p, a);
            pa->deffix = deft_fixlen(pa->type);
            pa->type = deft_type(pa->type);
            if (px_accept_kw(p, "AS")) {
                if (a->suffix[0])
                    fatal_at(a->line, "'%s%s' has a type suffix and an AS clause", a->text, a->suffix);
                int fl = 0;
                p->fixctx = FIX_PARAM;
                pa->type = parse_as_type(p, &fl, &pa->fixname, &pa->udt_name);
                p->fixctx = FIX_DIM;
                pa->deffix = fl;
                if (lib && pa->fixname)
                    fatal_at(a->line, "Cannot convert type (STRING * %s) to symbol", pa->fixname);
                if (lib && fl)
                    fatal_at(a->line, "Cannot convert type ($%d) to symbol", fl);
                pa->suffix[0] = 0;
                pa->suffix[1] = 1; /* marks an AS declaration */
            }
            if (cur(p)->kind != TK_COMMA)
                break;
            advance(p);
        }
        px_expect(p, TK_RPAREN, "')' after the parameters");
    }
    /* a FUNCTION's result type is its name's suffix or DEF type: qb64pe has no AS here (conformance/errors/fixstr_func_result) */
    if (is_func && !lib && is_kw(cur(p), "AS"))
        fatal_at(cur(p)->line, pr->nparams ? "Expected )" : "Expected (");
    return pr;
}

static void proc_append(Parser *p, Proc *pr) {
    pr->next = NULL;
    Proc **tail = &p->prog->procs;
    while (*tail)
        tail = &(*tail)->next;
    *tail = pr;
}

static void parse_proc(Parser *p, int is_func, int line) {
    if (p->proc)
        fatal_at(line, "SUB and FUNCTION cannot be nested");
    Proc *pr = parse_proc_head(p, is_func, line, 0);
    /* qb64pe.bas registers SUB _GL as the OpenGL render callback; ADR-1317 excludes it (conformance/errors/gl_sub) */
    if (!is_func && !strcmp(pr->name, "_GL"))
        fatal_at(line, "SUB _GL is not supported: OpenGL (_GL) is excluded (ADR-1317)");
    pr->all_static = px_accept_kw(p, "STATIC");
    expect_stmt_end(p);
    p->proc = pr;
    int saved = p->nloops;
    p->nloops = 0;
    parse_block(p, &pr->body, STOP_PROC);
    p->nloops = saved;
    p->proc = NULL;
    Token *e = cur(p);
    if (!(is_kw(e, "END") && is_kw(peek_at(p, 1), is_func ? "FUNCTION" : "SUB")))
        fatal_at(line, "%s without END %s", is_func ? "FUNCTION" : "SUB", is_func ? "FUNCTION" : "SUB");
    advance(p);
    advance(p);
    proc_append(p, pr);
}

/* DECLARE LIBRARY "name" ... END DECLARE; the current token follows DECLARE */
static void parse_declare_library(Parser *p, int line) {
    if (is_kw(cur(p), "DYNAMIC") || is_kw(cur(p), "CUSTOMTYPE") || is_kw(cur(p), "STATIC"))
        fatal_at(line, "DECLARE %s LIBRARY is not supported: native library bindings are excluded (ADR-1317)", cur(p)->text);
    expect_kw(p, "LIBRARY");
    /* inside a SUB or FUNCTION too: the names are global as in qb64pe (case declare_library_in_proc) */
    /* without a name the block holds only the allowlisted C functions (ADR-1592) */
    int unnamed = cur(p)->kind != TK_STRING;
    char *lib = unnamed ? xstrdup("") : xstrndup(cur(p)->text, cur(p)->len);
    if (!unnamed)
        advance(p);
    expect_stmt_end(p);
    if (!unnamed)
        libshim_check_library(lib, line);
    Proc **held = NULL;
    int nheld = 0;
    for (;;) {
        while (cur(p)->kind == TK_EOL || cur(p)->kind == TK_COLON)
            advance(p);
        Token *t = cur(p);
        if (t->kind == TK_EOF)
            fatal_at(line, "DECLARE LIBRARY without END DECLARE");
        if (is_kw(t, "END") && is_kw(peek_at(p, 1), "DECLARE")) {
            advance(p);
            advance(p);
            expect_stmt_end(p);
            if (unnamed) {
                libshim_unnamed_check(held, nheld, line);
                for (int i = 0; i < nheld; i++) {
                    libshim_resolve(held[i], held[i]->line);
                    proc_append(p, held[i]);
                }
                free(held);
            }
            return;
        }
        int is_func = is_kw(t, "FUNCTION");
        if (!is_func && !is_kw(t, "SUB"))
            fatal_at(t->line, "expected SUB, FUNCTION or END DECLARE in DECLARE LIBRARY, found %s", tok_desc(t));
        advance(p);
        Proc *pr = parse_proc_head(p, is_func, t->line, 1);
        expect_stmt_end(p);
        pr->lib = lib;
        if (unnamed) {
            held = xrealloc(held, (size_t)(nheld + 1) * sizeof *held);
            held[nheld++] = pr;
            continue;
        }
        libshim_resolve(pr, t->line);
        proc_append(p, pr);
    }
}

static void name_list_add(char ***v, int *n, const char *name) {
    *v = xrealloc(*v, (size_t)(*n + 1) * sizeof **v);
    (*v)[(*n)++] = xstrdup(name);
}

static int name_listed(char **v, int n, const char *name) {
    for (int i = 0; i < n; i++)
        if (!strcmp(v[i], name))
            return 1;
    return 0;
}

/* qb64pe reads a line-initial `name:` as a call when name is a SUB that takes
 * no arguments, unless a GOTO, GOSUB, RESTORE or RESUME anywhere names it
 * (conformance case label_sub_names). Both sets are collected before parsing,
 * because the SUB may follow the line. */
static void scan_sub_labels(Parser *p) {
    Token *t = p->tl->toks;
    int n = p->tl->n;
    for (int i = 0; i < n; i++) {
        if (t[i].kind != TK_IDENT || t[i].suffix[0])
            continue;
        if (t[i].line_start && !strcmp(t[i].text, "SUB") && i + 1 < n && t[i + 1].kind == TK_IDENT) {
            Token *a = &t[i + 2 < n ? i + 2 : n - 1];
            int noargs = a->kind != TK_LPAREN || (i + 3 < n && t[i + 3].kind == TK_RPAREN);
            if (noargs)
                name_list_add(&p->sub_names, &p->nsub_names, t[i + 1].text);
        } else if (!strcmp(t[i].text, "GOTO") || !strcmp(t[i].text, "GOSUB") || !strcmp(t[i].text, "RESTORE") ||
                   !strcmp(t[i].text, "RESUME")) {
            for (int j = i + 1; j < n && t[j].kind == TK_IDENT && !t[j].suffix[0]; j += 2) {
                name_list_add(&p->label_refs, &p->nlabel_refs, t[j].text);
                if (j + 1 >= n || t[j + 1].kind != TK_COMMA)
                    break;
            }
        }
    }
}

static int is_sub_call_label(Parser *p, const char *name) {
    return name_listed(p->sub_names, p->nsub_names, name) && !name_listed(p->label_refs, p->nlabel_refs, name);
}

/* Words that start a statement or close a block: never a label. */
static int reserved_word(const char *w) {
    static const char *const words[] = {
        "PRINT", "END", "ELSE", "ELSEIF", "LOOP", "WEND", "NEXT", "SYSTEM", "RETURN", "CLS",
        "DO", "CASE", "RESUME", "STOP", "BEEP", "THEN", "REM", NULL};
    for (int i = 0; words[i]; i++)
        if (!strcmp(words[i], w))
            return 1;
    return 0;
}

/* name[(...)] {.element[(...)]} = : an assignment to an array element or
 * a TYPE element */
static int element_assignment(Parser *p) {
    int i = 1;
    for (;;) {
        if (peek_at(p, i)->kind == TK_LPAREN) {
            int depth = 0;
            for (;; i++) {
                Token *t = peek_at(p, i);
                if (t->kind == TK_EOL || t->kind == TK_EOF)
                    return 0;
                if (t->kind == TK_LPAREN)
                    depth++;
                else if (t->kind == TK_RPAREN && --depth == 0)
                    break;
            }
            i++;
        }
        if (peek_at(p, i)->kind != TK_DOT)
            return i > 1 && is_op(peek_at(p, i), "=");
        if (peek_at(p, i + 1)->kind != TK_IDENT)
            return 0;
        i += 2;
    }
}

static Stmt *parse_ext(Parser *p, const StmtDef *d, Token *t) {
    advance(p);
    if (d->kw2)
        advance(p);
    if (d->parse)
        return d->parse(p, d, t->line);
    Stmt *s = new_stmt(ST_EXT, t->line);
    s->def = d;
    px_args(p, s);
    return s;
}

static Stmt *parse_statement_raw(Parser *p);

/* A statement carries the $DYNAMIC and OPTION BASE state it was written under. */
static Stmt *parse_statement(Parser *p) {
    int dyn = p->dyn, base = p->base;
    Stmt *s = parse_statement_raw(p);
    if (s) {
        s->dyn = dyn;
        s->base = base;
    }
    return s;
}

static Stmt *parse_statement_raw(Parser *p) {
    Token *t = cur(p);
    int line = t->line;
    if (t->kind == TK_META) {
        advance(p);
        if (!strcmp(t->text, "$CONSOLE:ONLY") || !strcmp(t->text, "$CONSOLE") || !strcmp(t->text, "$ASSERTS:CONSOLE")) {
            p->prog->console_only = 1;
            if (strcmp(t->text, "$CONSOLE:ONLY"))
                p->prog->windowed = 1;
            if (t->text[1] == 'A')
                p->prog->asserts = 1;
            return NULL;
        }
        if (!strcmp(t->text, "$ASSERTS")) {
            p->prog->asserts = 1;
            return NULL;
        }
        /* only the precompiler flag: outside the IDE qb64pe's $DEBUG support
         * (vwatch.bm) does nothing (conformance/meta_debug.bas, ADR-1343) */
        if (!strcmp(t->text, "$DEBUG"))
            return NULL;
        if (!strncmp(t->text, "$ASSERTS:", 9) || !strncmp(t->text, "$DEBUG:", 7))
            fatal_at(line, "Syntax error");
        if (!strcmp(t->text, "$SCREENHIDE")) {
            p->prog->screen_hide = 1;
            return NULL;
        }
        /* qb64pe's prepass keeps the last one of these (ResizeOn, ResizeScale,
         * ScreenHideOn); only the window shows them: the screen keeps its size
         * (conformance/win_resize_stretch.bas, meta_resize_*, meta_screenshow_*). */
        if (!strcmp(t->text, "$SCREENSHOW")) {
            p->prog->screen_hide = 0;
            return NULL;
        }
        if (!strcmp(t->text, "$RESIZE:OFF")) {
            p->prog->resize = 0;
            return NULL;
        }
        if (!strcmp(t->text, "$RESIZE:ON")) {
            p->prog->resize = 1;
            return NULL;
        }
        if (!strcmp(t->text, "$RESIZE:STRETCH")) {
            p->prog->resize = 2;
            return NULL;
        }
        if (!strcmp(t->text, "$RESIZE:SMOOTH")) {
            p->prog->resize = 3;
            return NULL;
        }
        if (!strncmp(t->text, "$RESIZE", 7))
            fatal_at(line, "Syntax error");
        if (!strcmp(t->text, "$CHECKING:ON") || !strcmp(t->text, "$CHECKING:OFF"))
            return NULL;
        if (!strcmp(t->text, "$DYNAMIC") || !strcmp(t->text, "$STATIC")) {
            p->dyn = t->text[1] == 'D';
            return NULL;
        }
        fatal_at(line, "unsupported metacommand %s", t->raw ? t->raw : t->text);
    }
    if (t->kind == TK_NUMBER && t->line_start && t->is_int) {
        advance(p);
        Stmt *s = new_stmt(ST_LABEL, line);
        s->label = t->text;
        s->mode = (int)p->prog->ndata; /* RESTORE here reads from this DATA offset */
        px_accept(p, TK_COLON);
        return s;
    }
    if (t->kind != TK_IDENT) {
        if (t->kind == TK_EOL || t->kind == TK_COLON || t->kind == TK_EOF)
            return NULL;
        fatal_at(line, "unexpected %s at start of statement", tok_desc(t));
    }
    if (t->line_start && !t->suffix[0] && peek_at(p, 1)->kind == TK_COLON && !reserved_word(t->text) &&
        !stmt_lookup(t->text, NULL) && !is_sub_call_label(p, t->text)) {
        advance(p);
        Stmt *s = new_stmt(ST_LABEL, line);
        s->label = t->text;
        s->mode = (int)p->prog->ndata;
        /* the ':' stays: it separates the label from what follows */
        return s;
    }
    char full[80];
    snprintf(full, sizeof full, "%s%s", t->text, t->suffix);
    {
        Token *n = peek_at(p, 1);
        int eq = n->kind == TK_OP && !strcmp(n->text, "=");
        const StmtDef *d = stmt_lookup(full, n->kind == TK_IDENT && !n->suffix[0] ? n->text : eq ? "=" : NULL);
        if (d && (d->kw2 || !eq))
            return parse_ext(p, d, t);
    }
    if (!t->suffix[0]) {
        const char *k = t->text;
        if (!strcmp(k, "PRINT")) {
            advance(p);
            return parse_print(p, line);
        }
        /* qb64pe 4.5.0 has no DEF FN: every DEF statement but DEF SEG is this error
         * (conformance/errors/def_fn_*) */
        if (!strcmp(k, "DEF") && !is_kw(peek_at(p, 1), "SEG"))
            fatal_at(line, "Command not implemented");
        if (!strcmp(k, "DIM") || !strcmp(k, "REDIM")) {
            advance(p);
            Stmt *s = parse_dim(p, line, k[0] == 'R', 0);
            expect_stmt_end(p);
            return s;
        }
        if (!strcmp(k, "SHARED")) {
            advance(p);
            Stmt *s = parse_shared(p, line);
            expect_stmt_end(p);
            return s;
        }
        if (!strcmp(k, "STATIC")) {
            advance(p);
            if (!p->proc)
                fatal_at(line, "STATIC is only allowed in a SUB or FUNCTION");
            Stmt *s = parse_dim(p, line, 0, 1);
            expect_stmt_end(p);
            return s;
        }
        if (!strcmp(k, "TYPE")) {
            advance(p);
            return parse_type(p, line);
        }
        if (!strcmp(k, "CONST")) {
            advance(p);
            return parse_const(p, line);
        }
        if (!strcmp(k, "IF")) {
            advance(p);
            return parse_if(p, line);
        }
        if (!strcmp(k, "FOR")) {
            advance(p);
            return parse_for(p, line);
        }
        if (!strcmp(k, "DO")) {
            advance(p);
            return parse_do(p, line);
        }
        if (!strcmp(k, "WHILE")) {
            advance(p);
            return parse_while(p, line);
        }
        if (!strcmp(k, "SELECT")) {
            advance(p);
            return parse_select(p, line);
        }
        if (!strcmp(k, "GOTO")) {
            advance(p);
            Stmt *s = new_stmt(ST_GOTO, line);
            s->label = label_name(p);
            return s;
        }
        if (!strcmp(k, "GOSUB")) {
            advance(p);
            Stmt *s = new_stmt(ST_GOSUB, line);
            s->label = label_name(p);
            return s;
        }
        if (!strcmp(k, "RETURN")) {
            advance(p);
            Stmt *s = new_stmt(ST_RETURN, line);
            s->label = at_stmt_end(p) ? NULL : label_name(p);
            return s;
        }
        if (!strcmp(k, "_CONTINUE")) {
            advance(p);
            return parse_continue(p, line);
        }
        if (!strcmp(k, "EXIT")) {
            advance(p);
            return parse_exit(p, line);
        }
        if (!strcmp(k, "ON")) {
            advance(p);
            return parse_on(p, line);
        }
        if (!strcmp(k, "RESUME")) {
            advance(p);
            return parse_resume(p, line);
        }
        if (!strcmp(k, "CALL")) {
            advance(p);
            Token *n = cur(p);
            if (n->kind != TK_IDENT)
                fatal_at(line, "expected a SUB name after CALL, found %s", tok_desc(n));
            advance(p);
            return parse_call(p, n, 1);
        }
        if (!strcmp(k, "SUB") || !strcmp(k, "FUNCTION")) {
            advance(p);
            parse_proc(p, k[0] == 'F', line);
            return NULL;
        }
        if (!strcmp(k, "DEFINT") || !strcmp(k, "DEFLNG") || !strcmp(k, "DEFSNG") || !strcmp(k, "DEFDBL") ||
            !strcmp(k, "DEFSTR") || !strcmp(k, "_DEFINE")) {
            advance(p);
            parse_deftype(p, k, line);
            return NULL;
        }
        if (!strcmp(k, "DECLARE")) {
            advance(p);
            if (is_kw(cur(p), "LIBRARY") || is_kw(peek_at(p, 1), "LIBRARY")) {
                parse_declare_library(p, line);
                return NULL;
            }
            while (!at_stmt_end(p))
                advance(p);
            return NULL;
        }
        if (!strcmp(k, "END")) {
            advance(p);
            Stmt *s = new_stmt(ST_END, line);
            if (cur(p)->kind == TK_IDENT &&
                (is_kw(cur(p), "IF") || is_kw(cur(p), "SELECT") || is_kw(cur(p), "SUB") ||
                 is_kw(cur(p), "FUNCTION") || is_kw(cur(p), "TYPE") || is_kw(cur(p), "DECLARE")))
                fatal_at(line, "END %s without a matching block", cur(p)->text);
            if (!at_stmt_end(p))
                s->value = parse_expr(p);
            return s;
        }
        if (!strcmp(k, "SYSTEM")) {
            advance(p);
            Stmt *s = new_stmt(ST_SYSTEM, line);
            if (!at_stmt_end(p))
                s->value = parse_expr(p);
            return s;
        }
        if (!strcmp(k, "STOP")) {
            advance(p);
            Stmt *s = new_stmt(ST_STOP, line);
            if (!at_stmt_end(p))
                s->value = parse_expr(p);
            return s;
        }
        if (!strcmp(k, "OPTION")) {
            advance(p);
            if (is_kw(cur(p), "_EXPLICIT")) {
                advance(p);
                p->prog->option_explicit = 1;
                expect_stmt_end(p);
                return NULL;
            }
            if (is_kw(cur(p), "BASE")) {
                advance(p);
                Token *n = cur(p);
                if (n->kind != TK_NUMBER || !n->is_int || n->ival < 0 || n->ival > 1)
                    fatal_at(line, "expected OPTION BASE 0 or 1, found %s", tok_desc(n));
                advance(p);
                p->base = (int)n->ival;
                expect_stmt_end(p);
                return NULL;
            }
            fatal_at(line, "unsupported OPTION %s", tok_desc(cur(p)));
        }
        if (!strcmp(k, "LET")) {
            advance(p);
            t = cur(p);
            if (t->kind != TK_IDENT)
                fatal_at(line, "expected a variable after LET");
        }
    }
    /* assignment, to a variable or an array element */
    if (is_op(peek_at(p, 1), "=") || element_assignment(p)) {
        Stmt *s = new_stmt(ST_ASSIGN, line);
        s->target = px_variable(p);
        advance(p); /* = */
        s->value = parse_expr(p);
        expect_stmt_end(p);
        return s;
    }
    advance(p);
    return parse_call(p, t, 0);
}

static int at_stop(Parser *p, StopSet stops) {
    Token *t = cur(p);
    if (t->kind == TK_EOF)
        return 1;
    switch (stops) {
    case STOP_IF:
        return is_kw(t, "ELSE") || is_kw(t, "ELSEIF") || is_kw(t, "ENDIF") ||
               (is_kw(t, "END") && is_kw(peek_at(p, 1), "IF"));
    case STOP_NEXT: return is_kw(t, "NEXT");
    case STOP_LOOP: return is_kw(t, "LOOP");
    case STOP_WEND: return is_kw(t, "WEND");
    case STOP_CASE:
        return is_kw(t, "CASE") || is_kw(t, "ENDSELECT") || (is_kw(t, "END") && is_kw(peek_at(p, 1), "SELECT"));
    case STOP_PROC:
        return is_kw(t, "END") && (is_kw(peek_at(p, 1), "SUB") || is_kw(peek_at(p, 1), "FUNCTION"));
    default:
        return 0;
    }
}

static void parse_block(Parser *p, Block *b, StopSet stops) {
    for (;;) {
        while (cur(p)->kind == TK_EOL || cur(p)->kind == TK_COLON)
            advance(p);
        if (at_stop(p, stops))
            return;
        Token *t = cur(p);
        if (is_kw(t, "NEXT"))
            fatal_at(t->line, "NEXT without FOR");
        if (is_kw(t, "LOOP"))
            fatal_at(t->line, "LOOP without DO");
        if (is_kw(t, "WEND"))
            fatal_at(t->line, "WEND without WHILE");
        if (is_kw(t, "CASE"))
            fatal_at(t->line, "CASE without SELECT CASE");
        if (is_kw(t, "ELSE") || is_kw(t, "ELSEIF") || is_kw(t, "ENDIF") ||
            (is_kw(t, "END") && is_kw(peek_at(p, 1), "IF")))
            fatal_at(t->line, "%s without IF", t->text);
        if (is_kw(t, "END") && (is_kw(peek_at(p, 1), "SUB") || is_kw(peek_at(p, 1), "FUNCTION")))
            fatal_at(t->line, "END %s without %s", peek_at(p, 1)->text, peek_at(p, 1)->text);
        if (is_kw(t, "END") && is_kw(peek_at(p, 1), "SELECT"))
            fatal_at(t->line, "END SELECT without SELECT CASE");
        if (stops == STOP_NONE && stops != STOP_PROC && t->kind == TK_EOF)
            return;
        Stmt *s = parse_statement(p);
        if (s)
            block_push(b, s);
        /* a line number may be followed directly by a statement */
        if (!(s && s->kind == ST_LABEL))
            expect_stmt_end(p);
    }
}

/* ; , + ) and the comparisons: what may follow a string literal in a PRINT expression */
static int continues_string(const Token *t) {
    if (t->kind == TK_SEMI || t->kind == TK_COMMA || t->kind == TK_RPAREN)
        return 1;
    return t->kind == TK_OP && strcmp(t->text, "-") && strcmp(t->text, "*") && strcmp(t->text, "/") &&
           strcmp(t->text, "\\") && strcmp(t->text, "^");
}

/* ; , + ( the comparisons and USING: what may come before a string literal in PRINT */
static int precedes_string(Token *t) {
    if (t->kind == TK_SEMI || t->kind == TK_COMMA || t->kind == TK_LPAREN || is_kw(t, "USING"))
        return 1;
    return continues_string(t) && t->kind == TK_OP;
}

/* qb64pe puts a ';' into a PRINT statement (not PRINT # or PRINT USING) after a string
 * literal that the next element cannot continue, and before a string literal that the element
 * before it cannot lead into: PRINT 123"abc"n is PRINT 123; "abc"; n (qb64pe.bas, 'check to
 * see if we need to auto-add semicolons'; print_auto_semicolon). Done on the tokens before
 * parsing, as qb64pe does on its elements. */
static void print_semicolons(TokenList *tl) {
    Token *out = xmalloc((size_t)tl->n * 2 * sizeof *out);
    int n = 0, in_print = 0, first = 0;
    for (int i = 0; i < tl->n; i++) {
        Token *t = &tl->toks[i];
        if (in_print && (t->kind == TK_EOL || t->kind == TK_COLON || t->kind == TK_EOF || is_kw(t, "ELSE")))
            in_print = 0;
        if (in_print) {
            Token *prev = &out[n - 1];
            if (!first && !continues_string(t) &&
                (prev->kind == TK_STRING || (t->kind == TK_STRING && !precedes_string(prev)))) {
                memset(&out[n], 0, sizeof out[n]);
                out[n].kind = TK_SEMI;
                out[n].line = t->line;
                n++;
            }
            first = 0;
        } else if (is_kw(t, "PRINT") && i + 1 < tl->n && tl->toks[i + 1].kind != TK_HASH &&
                   !is_kw(&tl->toks[i + 1], "USING")) {
            in_print = first = 1;
        }
        out[n++] = *t;
    }
    tl->toks = out;
    tl->n = n;
}

Program *parse_program(TokenList *toks) {
    Parser p;
    memset(&p, 0, sizeof p);
    p.tl = toks;
    for (int i = 0; i < 27; i++)
        p.deft[i] = QT_SINGLE;
    Program *prog = xcalloc(1, sizeof *prog);
    p.prog = prog;
    print_semicolons(toks);
    scan_sub_labels(&p);
    parse_block(&p, &prog->main, STOP_NONE);
    return prog;
}
