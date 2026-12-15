/* C99 emitter. Expressions keep the structure (and so the C arithmetic
 * types) of the C++ that qb64pe generates; see sema.c for the rules. */
#include "emit.h"
#include "names.h"
#include "util.h"

#include <inttypes.h>
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    StrBuf body;
    StrBuf decls;
    int indent;
} Emitter;

static void ind(Emitter *E) {
    for (int i = 0; i < E->indent; i++)
        sb_puts(&E->body, "    ");
}

#if defined(__GNUC__)
__attribute__((format(printf, 2, 3)))
#endif
static void line(Emitter *E, const char *fmt, ...);

static void line(Emitter *E, const char *fmt, ...) {
    char buf[4096];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, sizeof buf, fmt, ap);
    va_end(ap);
    ind(E);
    sb_puts(&E->body, buf);
    sb_putc(&E->body, '\n');
}

static void emit_expr(StrBuf *b, Expr *e);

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
static void emit_str_of(StrBuf *b, Expr *x) {
    switch (x->qt) {
    case QT_SINGLE: sb_puts(b, RT("str_single") "((float)("); break;
    case QT_DOUBLE: sb_puts(b, RT("str_double") "((double)("); break;
    case QT_FLOAT: sb_puts(b, RT("str_float") "((long double)("); break;
    default: sb_puts(b, RT("str_i64") "((int64_t)("); break;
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

static void emit_call(StrBuf *b, Expr *e) {
    Expr *x = e->args[0];
    const char *f = e->text;
    if (!strcmp(f, "STR$")) {
        emit_str_of(b, x);
    } else if (!strcmp(f, "LEN")) {
        if (x->qt == QT_STRING) {
            sb_puts(b, "((int32_t)(");
            emit_expr(b, x);
            sb_puts(b, ")->len)");
        } else {
            sb_printf(b, "((int32_t)%d)", x->qt == QT_FLOAT ? 32 : qt_bits(x->qt) / 8);
        }
    } else if (!strcmp(f, "CINT") || !strcmp(f, "CLNG")) {
        int is_cint = !strcmp(f, "CINT");
        if (qt_is_float(x->qt))
            sb_puts(b, is_cint ? RT("cint_double") "(" : RT("clng_double") "(");
        else
            sb_puts(b, is_cint ? RT("cint_i64") "(" : RT("clng_i64") "(");
        emit_expr(b, x);
        sb_putc(b, ')');
    } else if (!strcmp(f, "INT") || !strcmp(f, "FIX")) {
        if (!qt_is_float(x->qt)) {
            emit_expr(b, x);
            return;
        }
        int is_int = !strcmp(f, "INT");
        const char *fn;
        if (x->ct == CT_FLOAT)
            fn = is_int ? "floorf" : RT("fixf");
        else if (x->ct == CT_LDOUBLE)
            fn = is_int ? "floorl" : RT("fixl");
        else
            fn = is_int ? "floor" : RT("fix");
        sb_printf(b, "%s(", fn);
        emit_expr(b, x);
        sb_putc(b, ')');
    }
}

static void emit_expr(StrBuf *b, Expr *e) {
    switch (e->kind) {
    case EX_NUM:
        if (e->is_int) {
            const char *suf = e->ct == CT_LLONG ? "LL" : "";
            if (e->ival < 0)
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
        sb_puts(b, e->var->cname);
        return;
    case EX_UNARY:
        sb_puts(b, e->op == OP_NEG ? "(-(" : "(~(");
        emit_conv(b, e->conv_a, e->a);
        sb_puts(b, "))");
        return;
    case EX_CALL:
        emit_call(b, e);
        return;
    case EX_BINARY:
        break;
    }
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
    int rel = e->op >= OP_EQ && e->op <= OP_GE;
    int notl = e->op == OP_EQV || e->op == OP_IMP;
    sb_puts(b, rel ? "(-(" : "(");
    if (notl)
        sb_puts(b, "(~");
    emit_conv(b, e->conv_a, e->a);
    if (notl)
        sb_putc(b, ')');
    sb_printf(b, " %s ", c_binop(e->op));
    emit_conv(b, e->conv_b, e->b);
    sb_puts(b, rel ? "))" : ")");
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

static void emit_block(Emitter *E, Block *b);

static void emit_print(Emitter *E, Stmt *s) {
    int newline = 1;
    for (int i = 0; i < s->nitems; i++) {
        PrintItem *it = &s->items[i];
        if (it->e) {
            StrBuf b;
            sb_init(&b);
            if (it->e->qt == QT_STRING) {
                sb_puts(&b, RT("print") "(");
                emit_expr(&b, it->e);
            } else {
                sb_puts(&b, RT("print_num") "(");
                emit_str_of(&b, it->e);
            }
            sb_puts(&b, ");");
            char *t = sb_take(&b);
            line(E, "%s", t);
            free(t);
        }
        if (it->sep == ',')
            line(E, RT("print_tab") "();");
        newline = it->sep == 0;
    }
    if (newline)
        line(E, RT("print_newline") "();");
    line(E, RT("tmp_cleanup") "();");
}

static const char *for_temp_ctype(QType t) {
    switch (t) {
    case QT_INTEGER: return "int32_t";
    case QT_LONG:
    case QT_INT64: return "int64_t";
    case QT_SINGLE: return "double";
    default: return "long double";
    }
}

/* FOR, laid out as qb64pe lays it out: the counter is stored from a wider
 * temporary, the step is added to the counter's current value, and the
 * exit test compares the temporary with the limit. */
static void emit_for(Emitter *E, Stmt *s) {
    QType vt = s->var->qt;
    const char *tt = for_temp_ctype(vt);
    int u = s->uid;
    int int_temp = qt_is_int(vt);
    sb_printf(&E->decls, "static %s for_value%d, for_limit%d, for_step%d;\nstatic int for_neg%d;\n",
              tt, u, u, u, u);
    char *v = s->var->var->cname;
    char *start = conv_str(int_temp && qt_is_float(s->start->qt) ? CV_QBR : CV_NONE, s->start);
    char *limit = conv_str(int_temp && qt_is_float(s->limit->qt) ? CV_QBR : CV_NONE, s->limit);
    char *step = s->step ? conv_str(int_temp && qt_is_float(s->step->qt) ? CV_QBR : CV_NONE, s->step)
                         : xstrdup("1");
    line(E, "for_value%d = %s;", u, start);
    line(E, "for_limit%d = %s;", u, limit);
    line(E, "for_step%d = %s;", u, step);
    line(E, "for_neg%d = for_step%d < 0;", u, u);
    line(E, RT("tmp_cleanup") "();");
    line(E, "goto for_entry%d;", u);
    line(E, "for (;;) {");
    E->indent++;
    line(E, "for_value%d = for_step%d + (%s);", u, u, v);
    E->indent--;
    line(E, "for_entry%d:", u);
    E->indent++;
    line(E, "%s = for_value%d;", v, u);
    line(E, "if (for_neg%d) {", u);
    line(E, "    if (for_value%d < for_limit%d) break;", u, u);
    line(E, "} else {");
    line(E, "    if (for_value%d > for_limit%d) break;", u, u);
    line(E, "}");
    emit_block(E, s->body);
    E->indent--;
    line(E, "}");
    free(start);
    free(limit);
    free(step);
}

static void emit_cond(Emitter *E, const char *kw, Expr *c) {
    char *t = expr_str(c);
    line(E, "%s (" RT("tmp_cleanup_cond") "(%s)) {", kw, t);
    free(t);
}

static void emit_stmt(Emitter *E, Stmt *s) {
    switch (s->kind) {
    case ST_DIM:
        return;
    case ST_PRINT:
        emit_print(E, s);
        return;
    case ST_ASSIGN: {
        char *v = conv_str(s->conv_value, s->value);
        if (s->target->qt == QT_STRING)
            line(E, RT("str_set") "(%s, %s);", s->target->var->cname, v);
        else
            line(E, "%s = %s;", s->target->var->cname, v);
        line(E, RT("tmp_cleanup") "();");
        free(v);
        return;
    }
    case ST_IF:
        for (int i = 0; i < s->nconds; i++) {
            if (i == 0) {
                emit_cond(E, "if", s->conds[i]);
            } else {
                ind(E);
                sb_puts(&E->body, "} else ");
                char *t = expr_str(s->conds[i]);
                sb_printf(&E->body, "if (" RT("tmp_cleanup_cond") "(%s)) {\n", t);
                free(t);
            }
            E->indent++;
            emit_block(E, &s->blocks[i]);
            E->indent--;
        }
        if (s->else_block) {
            line(E, "} else {");
            E->indent++;
            emit_block(E, s->else_block);
            E->indent--;
        }
        line(E, "}");
        return;
    case ST_FOR:
        emit_for(E, s);
        return;
    case ST_END:
        line(E, RT("end") "();");
        return;
    case ST_SYSTEM:
        line(E, RT("system") "(0);");
        return;
    }
}

static void emit_block(Emitter *E, Block *b) {
    for (int i = 0; i < b->n; i++)
        emit_stmt(E, b->v[i]);
}

void emit_program(FILE *out, Program *prog, SemaResult *sr, const char *src_name) {
    Emitter E;
    memset(&E, 0, sizeof E);
    sb_init(&E.body);
    sb_init(&E.decls);
    E.indent = 1;
    for (Var *v = sr->vars; v; v = v->next)
        if (v->type == QT_STRING)
            line(&E, "%s = " RT("str_new_var") "();", v->cname);
    emit_block(&E, &prog->main);

    fprintf(out, "/* Generated by " QBOOSTER_TOOL_NAME " from %s. Do not edit. */\n", src_name);
    fprintf(out, "#include <math.h>\n#include <stdint.h>\n\n#include \"" QBOOSTER_RT_HEADER "\"\n\n");
    for (Var *v = sr->vars; v; v = v->next) {
        if (v->type == QT_STRING)
            fprintf(out, RT("str") " *%s;\n", v->cname);
        else
            fprintf(out, "%s %s;\n", qt_ctype(v->type), v->cname);
    }
    if (E.decls.s)
        fputs(E.decls.s, out);
    fprintf(out, "\nvoid " RT("program") "(void) {\n%s}\n", E.body.s ? E.body.s : "");
    sb_free(&E.body);
    sb_free(&E.decls);
}
