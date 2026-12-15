/* Recursive-descent parser: tokens -> AST.
 *
 * Operator precedence follows qb64pe's isoperator() table, lowest first:
 *   IMP, EQV, XOR, OR, AND, NOT, relational (= <> < > <= >=), + -,
 *   MOD, \, * /, unary minus, ^
 * All binary operators are left-associative (2 ^ 3 ^ 2 = 64), and unary
 * minus binds looser than ^ (-2 ^ 2 = -4). */
#include "parser.h"
#include "util.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    TokenList *tl;
    int pos;
    int for_uid;
} Parser;

void block_push(Block *b, Stmt *s) {
    if (b->n == b->cap) {
        b->cap = b->cap ? b->cap * 2 : 16;
        b->v = xrealloc(b->v, (size_t)b->cap * sizeof *b->v);
    }
    b->v[b->n++] = s;
}

static Token *cur(Parser *p) { return &p->tl->toks[p->pos]; }
static Token *peek_at(Parser *p, int off) {
    int i = p->pos + off;
    if (i >= p->tl->n)
        i = p->tl->n - 1;
    return &p->tl->toks[i];
}
static Token *advance(Parser *p) {
    Token *t = cur(p);
    if (t->kind != TK_EOF)
        p->pos++;
    return t;
}

static int is_kw(Token *t, const char *kw) {
    return t->kind == TK_IDENT && !t->suffix[0] && !strcmp(t->text, kw);
}
static int is_op(Token *t, const char *op) {
    return t->kind == TK_OP && !strcmp(t->text, op);
}

static const char *tok_desc(Token *t) {
    static char buf[64];
    switch (t->kind) {
    case TK_EOF: return "end of file";
    case TK_EOL: return "end of line";
    case TK_COLON: return "':'";
    case TK_COMMA: return "','";
    case TK_SEMI: return "';'";
    case TK_LPAREN: return "'('";
    case TK_RPAREN: return "')'";
    case TK_STRING: return "string literal";
    case TK_META: return "metacommand";
    default:
        snprintf(buf, sizeof buf, "'%.40s%s'", t->text, t->suffix);
        return buf;
    }
}

static void expect_kw(Parser *p, const char *kw) {
    if (!is_kw(cur(p), kw))
        fatal_at(cur(p)->line, "expected %s, found %s", kw, tok_desc(cur(p)));
    advance(p);
}

static Expr *new_expr(ExprKind k, int line) {
    Expr *e = xcalloc(1, sizeof *e);
    e->kind = k;
    e->line = line;
    return e;
}

static Stmt *new_stmt(StmtKind k, int line) {
    Stmt *s = xcalloc(1, sizeof *s);
    s->kind = k;
    s->line = line;
    return s;
}

/* ---- expressions ---------------------------------------------------------- */

static Expr *parse_expr(Parser *p);

static Expr *binary(Op op, Expr *a, Expr *b, int line) {
    Expr *e = new_expr(EX_BINARY, line);
    e->op = op;
    e->a = a;
    e->b = b;
    return e;
}

static const char *builtin_funcs[] = {"STR$", "LEN", "CINT", "CLNG", "INT", "FIX", NULL};

static Expr *parse_atom(Parser *p) {
    Token *t = cur(p);
    if (t->kind == TK_NUMBER) {
        advance(p);
        Expr *e = new_expr(EX_NUM, t->line);
        e->is_int = t->is_int;
        e->ival = t->ival;
        e->lit_type = t->lit_type;
        e->ctext = t->ctext;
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
        return e;
    }
    if (t->kind == TK_IDENT) {
        advance(p);
        if (cur(p)->kind == TK_LPAREN) {
            char full[80];
            snprintf(full, sizeof full, "%s%s", t->text, t->suffix);
            int known = 0;
            for (int i = 0; builtin_funcs[i]; i++)
                if (!strcmp(builtin_funcs[i], full))
                    known = 1;
            if (!known)
                fatal_at(t->line, "unsupported function or array '%s'", full);
            advance(p);
            Expr *e = new_expr(EX_CALL, t->line);
            e->text = xstrdup(full);
            if (cur(p)->kind != TK_RPAREN) {
                for (;;) {
                    e->args = xrealloc(e->args, (size_t)(e->nargs + 1) * sizeof *e->args);
                    e->args[e->nargs++] = parse_expr(p);
                    if (cur(p)->kind != TK_COMMA)
                        break;
                    advance(p);
                }
            }
            if (cur(p)->kind != TK_RPAREN)
                fatal_at(cur(p)->line, "expected ')' after arguments of %s, found %s", full, tok_desc(cur(p)));
            advance(p);
            return e;
        }
        Expr *e = new_expr(EX_VAR, t->line);
        e->text = t->text;
        memcpy(e->suffix, t->suffix, sizeof e->suffix);
        return e;
    }
    fatal_at(t->line, "expected an expression, found %s", tok_desc(t));
}

/* Negating a numeric literal makes a negative literal, typed by its value
 * (qb64pe emits -32768 as an INTEGER constant). */
static Expr *negate(Expr *x, int line) {
    if (x->kind == EX_NUM) {
        if (x->is_int) {
            x->ival = -x->ival;
            if (x->lit_type == QT_LONG && x->ival >= -32768)
                x->lit_type = QT_INTEGER;
            else if (x->lit_type == QT_INT64 && x->ival >= -2147483648LL)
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

static Expr *parse_pow(Parser *p);

static Expr *parse_pow_operand(Parser *p) {
    if (is_op(cur(p), "-")) {
        int line = advance(p)->line;
        return negate(parse_pow_operand(p), line);
    }
    return parse_atom(p);
}

static Expr *parse_pow(Parser *p) {
    Expr *e = parse_atom(p);
    while (is_op(cur(p), "^")) {
        int line = advance(p)->line;
        e = binary(OP_POW, e, parse_pow_operand(p), line);
    }
    return e;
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

static Expr *parse_rel(Parser *p) {
    Expr *e = parse_add(p);
    for (;;) {
        Token *t = cur(p);
        Op op = OP_NONE;
        if (t->kind == TK_OP) {
            if (!strcmp(t->text, "=")) op = OP_EQ;
            else if (!strcmp(t->text, "<>")) op = OP_NE;
            else if (!strcmp(t->text, "<")) op = OP_LT;
            else if (!strcmp(t->text, ">")) op = OP_GT;
            else if (!strcmp(t->text, "<=")) op = OP_LE;
            else if (!strcmp(t->text, ">=")) op = OP_GE;
        }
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

static Expr *parse_and(Parser *p) { return parse_left(p, parse_not, "AND", OP_AND); }
static Expr *parse_or(Parser *p) { return parse_left(p, parse_and, "OR", OP_OR); }
static Expr *parse_xor(Parser *p) { return parse_left(p, parse_or, "XOR", OP_XOR); }
static Expr *parse_eqv(Parser *p) { return parse_left(p, parse_xor, "EQV", OP_EQV); }
static Expr *parse_expr(Parser *p) { return parse_left(p, parse_eqv, "IMP", OP_IMP); }

/* ---- statements ------------------------------------------------------------ */

typedef enum { STOP_NONE = 0, STOP_IF = 1, STOP_NEXT = 2 } StopSet;

static int at_stmt_end(Parser *p, int inline_if) {
    Token *t = cur(p);
    return t->kind == TK_EOL || t->kind == TK_COLON || t->kind == TK_EOF ||
           (inline_if && is_kw(t, "ELSE"));
}

static void expect_stmt_end(Parser *p, int inline_if) {
    if (!at_stmt_end(p, inline_if))
        fatal_at(cur(p)->line, "unexpected %s", tok_desc(cur(p)));
}

static Stmt *parse_statement(Parser *p, Program *prog, int inline_if);
static void parse_block(Parser *p, Program *prog, Block *b, StopSet stops);

static Stmt *parse_print(Parser *p, int line, int inline_if) {
    Stmt *s = new_stmt(ST_PRINT, line);
    while (!at_stmt_end(p, inline_if)) {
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
        if (is_kw(t, "USING"))
            fatal_at(t->line, "PRINT USING is not supported yet");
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
        } else if (!at_stmt_end(p, inline_if)) {
            fatal_at(cur(p)->line, "expected ';', ',' or end of PRINT, found %s", tok_desc(cur(p)));
        }
    }
    return s;
}

static Stmt *parse_dim(Parser *p, int line) {
    Stmt *s = new_stmt(ST_DIM, line);
    if (is_kw(cur(p), "SHARED"))
        advance(p);
    for (;;) {
        Token *t = cur(p);
        if (t->kind != TK_IDENT)
            fatal_at(t->line, "expected a variable name in DIM, found %s", tok_desc(t));
        advance(p);
        if (cur(p)->kind == TK_LPAREN)
            fatal_at(t->line, "arrays are not supported yet ('%s')", t->text);
        s->decls = xrealloc(s->decls, (size_t)(s->ndecls + 1) * sizeof *s->decls);
        DimDecl *d = &s->decls[s->ndecls++];
        d->name = t->text;
        memcpy(d->suffix, t->suffix, sizeof d->suffix);
        d->as_type = QT_NONE;
        d->line = t->line;
        if (is_kw(cur(p), "AS")) {
            advance(p);
            Token *ty = cur(p);
            if (ty->kind != TK_IDENT)
                fatal_at(ty->line, "expected a type after AS, found %s", tok_desc(ty));
            if (!strcmp(ty->text, "_UNSIGNED"))
                fatal_at(ty->line, "_UNSIGNED types are not supported yet");
            QType qt = qt_from_name(ty->text);
            if (qt == QT_NONE || ty->suffix[0])
                fatal_at(ty->line, "unsupported type '%s%s'", ty->text, ty->suffix);
            advance(p);
            if (qt == QT_STRING && is_op(cur(p), "*"))
                fatal_at(ty->line, "fixed-length strings are not supported yet");
            if (d->suffix[0])
                fatal_at(d->line, "'%s%s' has a type suffix and an AS clause", d->name, d->suffix);
            d->as_type = qt;
        }
        if (cur(p)->kind != TK_COMMA)
            break;
        advance(p);
    }
    return s;
}

static Stmt *parse_if(Parser *p, Program *prog, int line) {
    Stmt *s = new_stmt(ST_IF, line);
    Expr *cond = parse_expr(p);
    expect_kw(p, "THEN");
    s->conds = xmalloc(sizeof *s->conds);
    s->blocks = xcalloc(1, sizeof *s->blocks);
    s->conds[0] = cond;
    s->nconds = 1;
    if (cur(p)->kind != TK_EOL && cur(p)->kind != TK_EOF) {
        /* single-line IF */
        if (cur(p)->kind == TK_NUMBER)
            fatal_at(cur(p)->line, "IF ... THEN <line number> is not supported");
        for (;;) {
            Stmt *st = parse_statement(p, prog, 1);
            if (st)
                block_push(&s->blocks[0], st);
            if (cur(p)->kind == TK_COLON) {
                advance(p);
                continue;
            }
            break;
        }
        if (is_kw(cur(p), "ELSE")) {
            advance(p);
            s->else_block = xcalloc(1, sizeof *s->else_block);
            for (;;) {
                Stmt *st = parse_statement(p, prog, 1);
                if (st)
                    block_push(s->else_block, st);
                if (cur(p)->kind == TK_COLON) {
                    advance(p);
                    continue;
                }
                break;
            }
        }
        return s;
    }
    /* block IF */
    parse_block(p, prog, &s->blocks[0], STOP_IF);
    for (;;) {
        Token *t = cur(p);
        if (is_kw(t, "ELSEIF")) {
            advance(p);
            Expr *c = parse_expr(p);
            expect_kw(p, "THEN");
            s->conds = xrealloc(s->conds, (size_t)(s->nconds + 1) * sizeof *s->conds);
            s->blocks = xrealloc(s->blocks, (size_t)(s->nconds + 1) * sizeof *s->blocks);
            s->conds[s->nconds] = c;
            memset(&s->blocks[s->nconds], 0, sizeof(Block));
            parse_block(p, prog, &s->blocks[s->nconds], STOP_IF);
            s->nconds++;
            continue;
        }
        if (is_kw(t, "ELSE")) {
            advance(p);
            s->else_block = xcalloc(1, sizeof *s->else_block);
            parse_block(p, prog, s->else_block, STOP_IF);
            continue;
        }
        if (is_kw(t, "END") && is_kw(peek_at(p, 1), "IF")) {
            advance(p);
            advance(p);
            return s;
        }
        if (is_kw(t, "ENDIF")) {
            advance(p);
            return s;
        }
        fatal_at(line, "IF block without END IF");
    }
}

static Stmt *parse_for(Parser *p, Program *prog, int line) {
    Stmt *s = new_stmt(ST_FOR, line);
    Token *v = cur(p);
    if (v->kind != TK_IDENT)
        fatal_at(v->line, "expected a variable after FOR, found %s", tok_desc(v));
    advance(p);
    s->var = new_expr(EX_VAR, v->line);
    s->var->text = v->text;
    memcpy(s->var->suffix, v->suffix, sizeof v->suffix);
    if (!is_op(cur(p), "="))
        fatal_at(cur(p)->line, "expected '=' in FOR, found %s", tok_desc(cur(p)));
    advance(p);
    s->start = parse_expr(p);
    expect_kw(p, "TO");
    s->limit = parse_expr(p);
    if (is_kw(cur(p), "STEP")) {
        advance(p);
        s->step = parse_expr(p);
    }
    s->uid = ++p->for_uid;
    s->body = xcalloc(1, sizeof *s->body);
    parse_block(p, prog, s->body, STOP_NEXT);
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

static Stmt *parse_statement(Parser *p, Program *prog, int inline_if) {
    Token *t = cur(p);
    int line = t->line;
    if (t->kind == TK_META) {
        advance(p);
        if (!strcmp(t->text, "$CONSOLE:ONLY") || !strcmp(t->text, "$CONSOLE")) {
            prog->console_only = 1;
            return NULL;
        }
        fatal_at(line, "unsupported metacommand %s", t->text);
    }
    if (t->kind != TK_IDENT) {
        if (t->kind == TK_EOL || t->kind == TK_COLON || t->kind == TK_EOF)
            return NULL;
        if (t->kind == TK_NUMBER)
            fatal_at(line, "line numbers and labels are not supported yet");
        fatal_at(line, "unexpected %s at start of statement", tok_desc(t));
    }
    if (!t->suffix[0]) {
        const char *k = t->text;
        if (!strcmp(k, "PRINT")) {
            advance(p);
            return parse_print(p, line, inline_if);
        }
        if (!strcmp(k, "DIM")) {
            advance(p);
            Stmt *s = parse_dim(p, line);
            expect_stmt_end(p, inline_if);
            return s;
        }
        if (!strcmp(k, "IF")) {
            advance(p);
            return parse_if(p, prog, line);
        }
        if (!strcmp(k, "FOR")) {
            advance(p);
            return parse_for(p, prog, line);
        }
        if (!strcmp(k, "END")) {
            advance(p);
            if (cur(p)->kind == TK_IDENT && !is_kw(cur(p), "ELSE"))
                fatal_at(line, "END %s without a matching block", cur(p)->text);
            expect_stmt_end(p, inline_if);
            return new_stmt(ST_END, line);
        }
        if (!strcmp(k, "SYSTEM")) {
            advance(p);
            if (!at_stmt_end(p, inline_if))
                fatal_at(line, "SYSTEM with an exit code is not supported yet");
            return new_stmt(ST_SYSTEM, line);
        }
        if (!strcmp(k, "OPTION")) {
            advance(p);
            if (is_kw(cur(p), "_EXPLICIT")) {
                advance(p);
                prog->option_explicit = 1;
                expect_stmt_end(p, inline_if);
                return NULL;
            }
            fatal_at(line, "unsupported OPTION %s", tok_desc(cur(p)));
        }
        if (!strcmp(k, "LET")) {
            advance(p);
            t = cur(p);
            if (t->kind != TK_IDENT)
                fatal_at(line, "expected a variable after LET");
        } else if (!is_op(peek_at(p, 1), "=")) {
            if (peek_at(p, 1)->kind == TK_LPAREN)
                fatal_at(line, "arrays and SUB calls are not supported yet ('%s')", k);
            fatal_at(line, "unsupported statement '%s'", k);
        }
    }
    /* assignment */
    if (!is_op(peek_at(p, 1), "=")) {
        if (peek_at(p, 1)->kind == TK_LPAREN)
            fatal_at(line, "arrays are not supported yet ('%s%s')", t->text, t->suffix);
        fatal_at(line, "unsupported statement '%s%s'", t->text, t->suffix);
    }
    advance(p);
    advance(p);
    Stmt *s = new_stmt(ST_ASSIGN, line);
    s->target = new_expr(EX_VAR, line);
    s->target->text = t->text;
    memcpy(s->target->suffix, t->suffix, sizeof t->suffix);
    s->value = parse_expr(p);
    expect_stmt_end(p, inline_if);
    return s;
}

static int at_stop(Parser *p, StopSet stops) {
    Token *t = cur(p);
    if (t->kind == TK_EOF)
        return 1;
    if (stops == STOP_IF)
        return is_kw(t, "ELSE") || is_kw(t, "ELSEIF") || is_kw(t, "ENDIF") ||
               (is_kw(t, "END") && is_kw(peek_at(p, 1), "IF"));
    if (stops == STOP_NEXT)
        return is_kw(t, "NEXT");
    return 0;
}

static void parse_block(Parser *p, Program *prog, Block *b, StopSet stops) {
    for (;;) {
        while (cur(p)->kind == TK_EOL || cur(p)->kind == TK_COLON)
            advance(p);
        if (at_stop(p, stops))
            return;
        if (stops == STOP_NONE) {
            Token *t = cur(p);
            if (is_kw(t, "NEXT"))
                fatal_at(t->line, "NEXT without FOR");
            if (is_kw(t, "ELSE") || is_kw(t, "ELSEIF") || is_kw(t, "ENDIF") ||
                (is_kw(t, "END") && is_kw(peek_at(p, 1), "IF")))
                fatal_at(t->line, "%s without IF", t->text);
        }
        Stmt *s = parse_statement(p, prog, 0);
        if (s)
            block_push(b, s);
        expect_stmt_end(p, 0);
    }
}

Program *parse_program(TokenList *toks) {
    Parser p;
    memset(&p, 0, sizeof p);
    p.tl = toks;
    Program *prog = xcalloc(1, sizeof *prog);
    parse_block(&p, prog, &prog->main, STOP_NONE);
    return prog;
}
