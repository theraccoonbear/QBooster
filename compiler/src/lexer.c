/* Lexer. Case-insensitive names, type suffixes, QB numeric literals.
 *
 * Literal types follow what qb64pe 4.5.0 generates (conformance/literals.bas):
 *   integer literal: INTEGER if it fits 16 bits, else LONG, else _INTEGER64
 *   with '.' or exponent: SINGLE with at most 7 significant digits, DOUBLE
 *   with more, DOUBLE with a D exponent; suffixes ! # ## % & && override.
 * A non-integer literal is emitted as a C double constant whatever its QB
 * type, as qb64pe does (so 0.1 in a SINGLE expression is the double 0.1). */
#include "lexer.h"
#include "util.h"

#include <ctype.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    const char *s;
    size_t len, pos;
    int line;
    int at_stmt_start;
    TokenList out;
    int cap;
} Lexer;

static Token *push(Lexer *L, TokKind k) {
    if (L->out.n == L->cap) {
        L->cap = L->cap ? L->cap * 2 : 256;
        L->out.toks = xrealloc(L->out.toks, (size_t)L->cap * sizeof(Token));
    }
    Token *t = &L->out.toks[L->out.n++];
    memset(t, 0, sizeof *t);
    t->kind = k;
    t->line = L->line;
    return t;
}

static int peekc(Lexer *L, size_t off) {
    return L->pos + off < L->len ? (unsigned char)L->s[L->pos + off] : 0;
}

static char *upper_dup(const char *s, size_t n) {
    char *r = xstrndup(s, n);
    for (size_t i = 0; i < n; i++)
        r[i] = (char)toupper((unsigned char)r[i]);
    return r;
}

/* A metacommand runs to the end of the line. */
static void lex_meta(Lexer *L, size_t start) {
    size_t e = start;
    while (e < L->len && L->s[e] != '\n' && L->s[e] != '\r')
        e++;
    size_t n = e - start;
    while (n && (L->s[start + n - 1] == ' ' || L->s[start + n - 1] == '\t'))
        n--;
    Token *t = push(L, TK_META);
    t->text = upper_dup(L->s + start, n);
    L->pos = e;
}

static void skip_to_eol(Lexer *L) {
    while (L->pos < L->len && L->s[L->pos] != '\n')
        L->pos++;
}

static void read_suffix(Lexer *L, char *suffix) {
    int c = peekc(L, 0), c2 = peekc(L, 1);
    suffix[0] = 0;
    if ((c == '&' && c2 == '&') || (c == '#' && c2 == '#') || (c == '%' && c2 == '%')) {
        suffix[0] = (char)c;
        suffix[1] = (char)c2;
        suffix[2] = 0;
        L->pos += 2;
    } else if (c == '%' || c == '&' || c == '!' || c == '#' || c == '$') {
        suffix[0] = (char)c;
        suffix[1] = 0;
        L->pos++;
    }
}

static void lex_number(Lexer *L) {
    size_t start = L->pos;
    int saw_dot = 0, saw_exp = 0, d_exp = 0, sig = 0, nonzero_seen = 0;
    while (isdigit(peekc(L, 0)) || (peekc(L, 0) == '.' && !saw_dot)) {
        int c = peekc(L, 0);
        if (c == '.') {
            saw_dot = 1;
        } else if (c != '0' || nonzero_seen) {
            nonzero_seen = 1;
            sig++;
        }
        L->pos++;
    }
    size_t mant_end = L->pos;
    size_t exp_start = 0, exp_end = 0;
    int c = peekc(L, 0);
    if (c == 'E' || c == 'e' || c == 'D' || c == 'd') {
        size_t save = L->pos;
        L->pos++;
        if (peekc(L, 0) == '+' || peekc(L, 0) == '-')
            L->pos++;
        if (isdigit(peekc(L, 0))) {
            saw_exp = 1;
            d_exp = (c == 'D' || c == 'd');
            exp_start = save + 1;
            while (isdigit(peekc(L, 0)))
                L->pos++;
            exp_end = L->pos;
        } else {
            L->pos = save;
        }
    }
    Token *t = push(L, TK_NUMBER);
    read_suffix(L, t->suffix);
    if (t->suffix[0] == '$' || !strcmp(t->suffix, "%%"))
        fatal_at(L->line, "unsupported literal suffix '%s'", t->suffix);
    QType st = qt_from_suffix(t->suffix);
    t->text = xstrndup(L->s + start, L->pos - start);

    if (!saw_dot && !saw_exp) {
        errno = 0;
        char *mant = xstrndup(L->s + start, mant_end - start);
        unsigned long long v = strtoull(mant, NULL, 10);
        int overflow = errno == ERANGE || v > 9223372036854775807ULL;
        free(mant);
        if (st == QT_NONE || qt_is_int(st)) {
            if (overflow)
                fatal_at(L->line, "integer literal %s is out of range (not supported yet)", t->text);
            t->is_int = 1;
            t->ival = (int64_t)v;
            if (st != QT_NONE)
                t->lit_type = st;
            else if (v <= 32767)
                t->lit_type = QT_INTEGER;
            else if (v <= 2147483647)
                t->lit_type = QT_LONG;
            else
                t->lit_type = QT_INT64;
            return;
        }
    }
    if (st == QT_INTEGER || st == QT_LONG || st == QT_INT64)
        fatal_at(L->line, "literal %s with an integer suffix is not supported yet", t->text);
    if (st != QT_NONE)
        t->lit_type = st;
    else if (d_exp || sig > 7)
        t->lit_type = QT_DOUBLE;
    else
        t->lit_type = QT_SINGLE;

    StrBuf b;
    sb_init(&b);
    for (size_t i = start; i < mant_end; i++)
        sb_putc(&b, L->s[i]);
    if (!saw_dot && !saw_exp)
        sb_puts(&b, ".0");
    else if (mant_end > start && L->s[mant_end - 1] == '.')
        sb_putc(&b, '0');
    if (saw_exp) {
        sb_putc(&b, 'E');
        for (size_t i = exp_start; i < exp_end; i++)
            sb_putc(&b, L->s[i]);
    }
    if (st == QT_FLOAT)
        sb_putc(&b, 'L');
    t->ctext = sb_take(&b);
}

TokenList lex_source(const char *src, size_t len) {
    Lexer L;
    memset(&L, 0, sizeof L);
    L.s = src;
    L.len = len;
    L.line = 1;
    L.at_stmt_start = 1;
    while (L.pos < L.len) {
        int c = peekc(&L, 0);
        if (c == '\n') {
            push(&L, TK_EOL);
            L.line++;
            L.pos++;
            L.at_stmt_start = 1;
            continue;
        }
        if (c == ' ' || c == '\t' || c == '\r') {
            L.pos++;
            continue;
        }
        if (c == '\'') {
            L.pos++;
            while (peekc(&L, 0) == ' ' || peekc(&L, 0) == '\t')
                L.pos++;
            if (peekc(&L, 0) == '$')
                lex_meta(&L, L.pos);
            else
                skip_to_eol(&L);
            continue;
        }
        if (c == '$' && L.at_stmt_start) {
            lex_meta(&L, L.pos);
            continue;
        }
        int was_start = L.at_stmt_start;
        L.at_stmt_start = 0;
        if (isalpha(c) || c == '_') {
            size_t start = L.pos;
            while (isalnum(peekc(&L, 0)) || peekc(&L, 0) == '_')
                L.pos++;
            char *name = upper_dup(L.s + start, L.pos - start);
            if (!strcmp(name, "REM")) {
                free(name);
                skip_to_eol(&L);
                continue;
            }
            Token *t = push(&L, TK_IDENT);
            t->text = name;
            read_suffix(&L, t->suffix);
            if (!strcmp(t->suffix, "%%"))
                fatal_at(L.line, "_BYTE variables (suffix %%%%) are not supported yet");
            continue;
        }
        if (isdigit(c) || (c == '.' && isdigit(peekc(&L, 1)))) {
            lex_number(&L);
            continue;
        }
        if (c == '"') {
            size_t start = ++L.pos;
            while (L.pos < L.len && L.s[L.pos] != '"' && L.s[L.pos] != '\n')
                L.pos++;
            Token *t = push(&L, TK_STRING);
            t->text = xstrndup(L.s + start, L.pos - start);
            t->len = L.pos - start;
            if (peekc(&L, 0) == '"')
                L.pos++;
            continue;
        }
        if (c == ':') {
            push(&L, TK_COLON);
            L.pos++;
            L.at_stmt_start = 1;
            continue;
        }
        if (c == ',') { push(&L, TK_COMMA); L.pos++; continue; }
        if (c == ';') { push(&L, TK_SEMI); L.pos++; continue; }
        if (c == '(') { push(&L, TK_LPAREN); L.pos++; continue; }
        if (c == ')') { push(&L, TK_RPAREN); L.pos++; continue; }
        if (c == '<' || c == '>') {
            int c2 = peekc(&L, 1);
            Token *t = push(&L, TK_OP);
            if ((c == '<' && (c2 == '=' || c2 == '>')) || (c == '>' && c2 == '=')) {
                t->text = xstrndup(L.s + L.pos, 2);
                L.pos += 2;
            } else {
                t->text = xstrndup(L.s + L.pos, 1);
                L.pos++;
            }
            continue;
        }
        if (strchr("+-*/\\^=", c)) {
            Token *t = push(&L, TK_OP);
            t->text = xstrndup(L.s + L.pos, 1);
            L.pos++;
            continue;
        }
        (void)was_start;
        fatal_at(L.line, "unexpected character '%c'", c);
    }
    push(&L, TK_EOL);
    push(&L, TK_EOF);
    return L.out;
}
