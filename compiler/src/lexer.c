/* Lexer. Case-insensitive names, type suffixes, QB numeric literals, and
 * the metacommands that act on the source text itself: '$INCLUDE (spliced
 * in place, the path taken relative to the including file and its case
 * kept), $IF/$ELSEIF/$ELSE/$END IF and $LET (conformance/include_meta.bas).
 * Other metacommands reach the parser as TK_META tokens. The rest of a DATA
 * statement is one TK_DATA token (lex_data).
 *
 * Literal types follow what qb64pe 4.5.0 generates (conformance/literals.bas):
 *   integer literal: INTEGER if it fits 16 bits, else LONG, else _INTEGER64
 *   with '.' and no exponent: SINGLE with at most 7 significant digits,
 *   DOUBLE with more; with an E exponent: SINGLE whatever the digits
 *   (conformance/lit_exp_digits.bas); DOUBLE with a D exponent; suffixes
 *   ! # ## % & && override, and so do %% %& and the unsigned ~% ~& ~%% ~&&
 *   ~%& (a ~&& literal may go up to 18446744073709551615;
 *   conformance/int_decl_forms.bas).
 * A non-integer literal is emitted as a C double constant whatever its QB
 * type, as qb64pe does (so 0.1 in a SINGLE expression is the double 0.1).
 * &H/&O/&B literals without a suffix are INTEGER up to 16 bits, LONG up to
 * 32 and _INTEGER64 above, wrapping into the type (&HFFFF is -1;
 * conformance/str_funcs.bas). */
#include "lexer.h"
#include "embed.h"
#include "util.h"

#include <ctype.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    const char *s;
    size_t len, pos;
    int line;
    int file;
    int at_stmt_start;
    int at_line_start;
} Lexer;

static TokenList out;
static int out_cap;

/* ---- $LET variables and $IF state ------------------------------------- */

typedef struct MetaVar {
    char *name;
    char *value;
    struct MetaVar *next;
} MetaVar;

static MetaVar *meta_vars;

typedef struct {
    int active; /* lines are being lexed */
    int taken;  /* a branch of this $IF has been active */
    int outer;  /* the enclosing region was active */
    int loc;
} Cond;

static Cond conds[64];
static int nconds;

static int cond_active(void) {
    return nconds == 0 || conds[nconds - 1].active;
}

static void meta_set(const char *name, const char *value) {
    for (MetaVar *v = meta_vars; v; v = v->next)
        if (!strcmp(v->name, name)) {
            v->value = xstrdup(value);
            return;
        }
    MetaVar *v = xcalloc(1, sizeof *v);
    v->name = xstrdup(name);
    v->value = xstrdup(value);
    v->next = meta_vars;
    meta_vars = v;
}

static const char *meta_get(const char *name) {
    for (MetaVar *v = meta_vars; v; v = v->next)
        if (!strcmp(v->name, name))
            return v->value;
    return "UNDEFINED";
}

static void meta_init(void) {
    static int done;
    if (done)
        return;
    done = 1;
    meta_set("WIN", "0");
    meta_set("WINDOWS", "0");
    meta_set("MAC", "0");
    meta_set("MACOSX", "0");
    meta_set("LINUX", "-1");
    meta_set("32BIT", sizeof(void *) == 4 ? "-1" : "0");
    meta_set("64BIT", sizeof(void *) == 8 ? "-1" : "0");
    meta_set("VERSION", "4.5.0");
}

/* ---- tokens ------------------------------------------------------------- */

static Token *push(Lexer *L, TokKind k) {
    if (out.n == out_cap) {
        out_cap = out_cap ? out_cap * 2 : 1024;
        out.toks = xrealloc(out.toks, (size_t)out_cap * sizeof(Token));
    }
    Token *t = &out.toks[out.n++];
    memset(t, 0, sizeof *t);
    t->kind = k;
    t->line = LOC(L->file, L->line);
    t->line_start = L->at_line_start;
    L->at_line_start = 0;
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

static char *trim_dup(const char *s, size_t n) {
    while (n && (*s == ' ' || *s == '\t')) {
        s++;
        n--;
    }
    while (n && (s[n - 1] == ' ' || s[n - 1] == '\t' || s[n - 1] == '\r'))
        n--;
    return xstrndup(s, n);
}

static void skip_to_eol(Lexer *L) {
    while (L->pos < L->len && L->s[L->pos] != '\n')
        L->pos++;
}

/* ---- DATA ------------------------------------------------------------------ */

/* A statement starts after the end of a line, a ':' or a line number. */
static int statement_start(TokenList tl) {
    if (tl.n == 0)
        return 1;
    const Token *p = &tl.toks[tl.n - 1];
    return p->kind == TK_EOL || p->kind == TK_COLON || (p->kind == TK_NUMBER && p->line_start);
}

/* The rest of a DATA statement, after the keyword, as one TK_DATA token. The
 * items are cut as qb64pe cuts them (the DATA branch of the line scanner in
 * source/qb64pe.bas, checked in conformance/data_forms.bas): the statement
 * runs to the end of the line or to a ':' outside a quoted item, an item is
 * trimmed of surrounding blanks, a quote opens a quoted item only at its
 * start, an apostrophe is ordinary text, and a missing closing quote is
 * supplied. The text is the items, each followed by a comma. */
static void lex_data(Lexer *L) {
    size_t i = L->pos, lim = L->pos, k = L->pos;
    while (k < L->len && (L->s[k] == ' ' || L->s[k] == '\t'))
        k++;
    if (k < L->len && L->s[k] == '=')
        return; /* a variable that happens to be called data */
    while (lim < L->len && L->s[lim] != '\n')
        lim++;
    if (lim > i && L->s[lim - 1] == '\r')
        lim--;
    StrBuf x;
    sb_init(&x);
    size_t n = 0, p1 = 0, p2 = 0;
    int have = 0, scan = 0, speech = 0, commanext = 0;
    for (;;) {
        int final = 0;
        if (i < lim) {
            int c = (unsigned char)L->s[i];
            int white = c == 9 || c == 32;
            if (white && !scan) {
                i++;
                continue;
            }
            if (c == ':' && !speech) {
                final = 1;
            } else if (!(c == ',' && !speech)) {
                if (commanext && !white)
                    fatal_at(LOC(L->file, L->line), "Expected , after quoted string in DATA statement");
                if (c == '"') {
                    if (speech) {
                        commanext = 1;
                        speech = 0;
                    }
                    if (!scan)
                        speech = 1;
                }
                scan = 1;
                if (!have) {
                    p1 = p2 = i;
                    have = 1;
                }
                if (!white)
                    p2 = i;
                i++;
                continue;
            }
        } else {
            final = 1;
        }
        if (have)
            for (size_t j = p1; j <= p2; j++, n++)
                sb_putc(&x, L->s[j]);
        if (speech) {
            sb_putc(&x, '"');
            n++;
        }
        sb_putc(&x, ',');
        n++;
        if (final)
            break;
        have = scan = speech = commanext = 0;
        i++;
    }
    L->pos = i;
    Token *t = push(L, TK_DATA);
    t->len = n;
    t->text = sb_take(&x);
}

/* ---- metacommands ------------------------------------------------------- */

static void lex_file(const char *path, const char *name, int main_line);

static char *dir_of(const char *path) {
    const char *slash = strrchr(path, '/');
    return slash ? xstrndup(path, (size_t)(slash - path + 1)) : xstrdup("");
}

static int file_exists(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f)
        return 0;
    fclose(f);
    return 1;
}

static void do_include(Lexer *L, const char *raw, int loc) {
    /* raw: everything after "$INCLUDE", e.g. ":'../src/x.bi'" */
    const char *p = raw;
    while (*p == ' ' || *p == '\t')
        p++;
    if (*p == ':')
        p++;
    while (*p == ' ' || *p == '\t')
        p++;
    if (*p != '\'')
        fatal_at(loc, "expected $INCLUDE:'filename'");
    p++;
    const char *e = strchr(p, '\'');
    if (!e)
        fatal_at(loc, "expected $INCLUDE:'filename'");
    char *written = xstrndup(p, (size_t)(e - p));
    for (char *c = written; *c; c++)
        if (*c == '\\')
            *c = '/';
    char *resolved;
    if (written[0] == '/') {
        resolved = xstrdup(written);
    } else {
        char *dir = dir_of(src_get(L->file)->path);
        StrBuf b;
        sb_init(&b);
        sb_printf(&b, "%s%s", dir, written);
        resolved = sb_take(&b);
        if (!file_exists(resolved) && L->file != 0) {
            char *mdir = dir_of(src_get(0)->path);
            StrBuf b2;
            sb_init(&b2);
            sb_printf(&b2, "%s%s", mdir, written);
            char *alt = sb_take(&b2);
            if (file_exists(alt))
                resolved = alt;
        }
    }
    if (!file_exists(resolved))
        fatal_at(loc, "cannot open include file '%s'", written);
    const char *base = strrchr(written, '/');
    int main_line = L->file == 0 ? L->line : src_get(L->file)->main_line;
    lex_file(resolved, base ? base + 1 : written, main_line);
}

/* "$IF NAME THEN", "$IF NAME = VALUE THEN", "$IF NAME <> VALUE THEN" */
static int eval_if(const char *up, int loc) {
    char *expr = xstrdup(up);
    size_t n = strlen(expr);
    while (n && (expr[n - 1] == ' ' || expr[n - 1] == '\t'))
        expr[--n] = 0;
    if (n < 4 || strcmp(expr + n - 4, "THEN"))
        fatal_at(loc, "expected THEN at the end of the $IF condition");
    expr[n - 4] = 0;
    char *op = strstr(expr, "<>");
    int ne = 0;
    if (op) {
        ne = 1;
        *op = 0;
        op += 2;
    } else if ((op = strchr(expr, '='))) {
        *op++ = 0;
    }
    char *name = trim_dup(expr, strlen(expr));
    if (!name[0] || strpbrk(name, " \t<>"))
        fatal_at(loc, "unsupported $IF condition '%s'", up);
    const char *val = meta_get(name);
    if (!op)
        return strcmp(val, "0") != 0 && strcmp(val, "UNDEFINED") != 0;
    char *want = trim_dup(op, strlen(op));
    int eq = !strcmp(val, want);
    return ne ? !eq : eq;
}

/* Handles a metacommand line. Returns 1 if it was consumed here. */
static int do_meta(Lexer *L, const char *raw, int in_comment) {
    int loc = LOC(L->file, L->line);
    char *up = upper_dup(raw, strlen(raw));
    if (!strncmp(up, "$INCLUDE", 8) && !isalnum((unsigned char)up[8])) {
        if (cond_active())
            do_include(L, raw + 8, loc);
        return 1;
    }
    if (in_comment) {
        /* '$DYNAMIC and '$STATIC on a line of their own reach the parser; other metacommands in comments are ignored */
        int dyn = !strcmp(up, "$DYNAMIC") || !strcmp(up, "$STATIC");
        if (!dyn || !L->at_stmt_start || !cond_active())
            return 1;
    }
    if (!strncmp(up, "$EMBED", 6) && !isalnum((unsigned char)up[6])) {
        if (cond_active())
            embed_add(loc, raw + 6, dir_of(src_get(0)->path));
        return 1;
    }
    if (!strncmp(up, "$IF ", 4)) {
        if (nconds == (int)(sizeof conds / sizeof conds[0]))
            fatal_at(loc, "$IF nested too deeply");
        int outer = cond_active();
        int v = outer && eval_if(up + 4, loc);
        conds[nconds].active = v;
        conds[nconds].taken = v;
        conds[nconds].outer = outer;
        conds[nconds].loc = loc;
        nconds++;
        return 1;
    }
    if (!strncmp(up, "$ELSEIF ", 8)) {
        if (!nconds)
            fatal_at(loc, "$ELSEIF without $IF");
        Cond *c = &conds[nconds - 1];
        if (c->taken || !c->outer) {
            c->active = 0;
        } else {
            c->active = eval_if(up + 8, loc);
            c->taken = c->active;
        }
        return 1;
    }
    if (!strcmp(up, "$ELSE")) {
        if (!nconds)
            fatal_at(loc, "$ELSE without $IF");
        Cond *c = &conds[nconds - 1];
        c->active = c->outer && !c->taken;
        c->taken = 1;
        return 1;
    }
    if (!strcmp(up, "$END IF") || !strcmp(up, "$ENDIF")) {
        if (!nconds)
            fatal_at(loc, "$END IF without $IF");
        nconds--;
        return 1;
    }
    if (!cond_active())
        return 1;
    if (!strncmp(up, "$LET ", 5)) {
        char *eq = strchr(up + 5, '=');
        if (!eq)
            fatal_at(loc, "expected $LET NAME = value");
        char *name = trim_dup(up + 5, (size_t)(eq - (up + 5)));
        char *val = trim_dup(eq + 1, strlen(eq + 1));
        meta_set(name, val);
        return 1;
    }
    return 0;
}

/* A metacommand runs to the end of the line. */
static void lex_meta(Lexer *L, size_t start, int in_comment) {
    size_t e = start;
    while (e < L->len && L->s[e] != '\n' && L->s[e] != '\r')
        e++;
    size_t n = e - start;
    while (n && (L->s[start + n - 1] == ' ' || L->s[start + n - 1] == '\t'))
        n--;
    char *raw = xstrndup(L->s + start, n);
    L->pos = e;
    if (do_meta(L, raw, in_comment))
        return;
    Token *t = push(L, TK_META);
    t->raw = raw;
    t->text = upper_dup(raw, n);
}

/* While a $IF region is inactive, whole lines are skipped; only the
 * conditional metacommands are looked at. */
static void skip_inactive_line(Lexer *L) {
    size_t p = L->pos;
    while (p < L->len && (L->s[p] == ' ' || L->s[p] == '\t'))
        p++;
    if (p < L->len && L->s[p] == '$') {
        size_t e = p;
        while (e < L->len && L->s[e] != '\n' && L->s[e] != '\r')
            e++;
        size_t n = e - p;
        while (n && (L->s[p + n - 1] == ' ' || L->s[p + n - 1] == '\t'))
            n--;
        char *raw = xstrndup(L->s + p, n);
        char *up = upper_dup(raw, n);
        if (!strncmp(up, "$IF ", 4) || !strncmp(up, "$ELSEIF ", 8) || !strcmp(up, "$ELSE") ||
            !strcmp(up, "$END IF") || !strcmp(up, "$ENDIF"))
            do_meta(L, raw, 0);
    }
    L->pos = p;
    skip_to_eol(L);
}

/* ---- literals ------------------------------------------------------------ */

static int is_radix_letter(int c) {
    return c == 'H' || c == 'h' || c == 'O' || c == 'o' || c == 'B' || c == 'b';
}

/* Type suffixes: % & ! # $ %% && ## %& and the unsigned ~% ~& ~%% ~&& ~%&. */
static void read_suffix(Lexer *L, char *suffix) {
    int c = peekc(L, 0), c2 = peekc(L, 1);
    suffix[0] = 0;
    if (c == '~') {
        int c3 = peekc(L, 2);
        int n = 0;
        if ((c2 == '%' && (c3 == '%' || c3 == '&')) || (c2 == '&' && c3 == '&'))
            n = 3;
        else if (c2 == '%' || (c2 == '&' && !is_radix_letter(c3)))
            n = 2;
        if (n) {
            memcpy(suffix, L->s + L->pos, (size_t)n);
            suffix[n] = 0;
            L->pos += (size_t)n;
        }
        return;
    }
    if (c == '%' && c2 == '&' && !is_radix_letter(peekc(L, 2))) {
        suffix[0] = '%';
        suffix[1] = '&';
        suffix[2] = 0;
        L->pos += 2;
    } else if ((c == '&' && c2 == '&') || (c == '#' && c2 == '#') || (c == '%' && c2 == '%')) {
        suffix[0] = (char)c;
        suffix[1] = (char)c2;
        suffix[2] = 0;
        L->pos += 2;
    } else if ((c == '&' && (c2 == 'H' || c2 == 'h' || c2 == 'O' || c2 == 'o' || c2 == 'B' || c2 == 'b'))) {
        /* "x&H10" is not a suffix */
    } else if (c == '%' || c == '&' || c == '!' || c == '#' || c == '$') {
        suffix[0] = (char)c;
        suffix[1] = 0;
        L->pos++;
    }
}

/* qb64pe's lineformat reads &H, &O and &B digits into an unsigned 64-bit value
 * ("Overflow" above it). A signed suffix takes values up to its unsigned
 * maximum, read as two's complement (&HFF%% is -1), and is "Overflow" past it;
 * an unsigned one keeps the whole value, as a decimal literal does
 * (literal_radix_suffix, errors/radix_overflow_*). */
static void lex_radix(Lexer *L) {
    size_t start = L->pos;
    int r = toupper(peekc(L, 1));
    int base = r == 'H' ? 16 : r == 'O' ? 8 : 2;
    L->pos += 2;
    uint64_t v = 0;
    int digits = 0, overflow = 0;
    for (;;) {
        int c = toupper(peekc(L, 0));
        int d;
        if (c >= '0' && c <= '9')
            d = c - '0';
        else if (c >= 'A' && c <= 'F')
            d = c - 'A' + 10;
        else
            break;
        if (d >= base)
            break;
        if (v > (UINT64_MAX - (uint64_t)d) / (uint64_t)base)
            overflow = 1;
        v = v * (uint64_t)base + (uint64_t)d;
        digits++;
        L->pos++;
    }
    if (!digits)
        fatal_at(LOC(L->file, L->line), "expected digits after &%c", r);
    Token *t = push(L, TK_NUMBER);
    read_suffix(L, t->suffix);
    t->text = xstrndup(L->s + start, L->pos - start);
    QType st = qt_from_suffix(t->suffix);
    if (qt_is_offset(st))
        fatal_at(t->line, "cannot use _OFFSET symbols after numbers");
    if (st != QT_NONE && !qt_is_int(st))
        fatal_at(t->line, "&%c literal with suffix '%s' is not supported", r, t->suffix);
    if (overflow || (st == QT_BYTE && v > 0xFFu) || (st == QT_INTEGER && v > 0xFFFFu) ||
        (st == QT_LONG && v > 0xFFFFFFFFu))
        fatal_at(t->line, "Overflow: %s does not fit its type", t->text);
    t->is_int = 1;
    if (st == QT_BYTE) {
        t->lit_type = st;
        t->ival = (int8_t)(uint8_t)v;
    } else if (st != QT_NONE && st != QT_INTEGER && st != QT_LONG && st != QT_INT64) {
        t->lit_type = st;
        t->ival = (int64_t)v;
    } else if (st == QT_INTEGER || (st == QT_NONE && v <= 0xFFFFu)) {
        t->lit_type = QT_INTEGER;
        t->ival = (int16_t)(uint16_t)v;
    } else if (st == QT_LONG || (st == QT_NONE && v <= 0xFFFFFFFFu)) {
        t->lit_type = QT_LONG;
        t->ival = (int32_t)(uint32_t)v;
    } else {
        t->lit_type = QT_INT64;
        t->ival = (int64_t)v;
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
    if (saw_exp && t->suffix[0])
        fatal_at(t->line, "a literal with an exponent cannot have a type suffix ('%s')", t->suffix);
    if (t->suffix[0] == '$')
        fatal_at(t->line, "unsupported literal suffix '%s'", t->suffix);
    QType st = qt_from_suffix(t->suffix);
    if (qt_is_offset(st))
        fatal_at(t->line, "cannot use _OFFSET symbols after numbers");
    t->text = xstrndup(L->s + start, L->pos - start);

    if (!saw_dot && !saw_exp) {
        uint64_t v = 0;
        int big = 0;
        for (size_t i = start; i < mant_end; i++) {
            uint64_t d = (uint64_t)(L->s[i] - '0');
            if (v > (UINT64_MAX - d) / 10)
                big = 2;
            v = v * 10 + d;
        }
        if (!big && v > (uint64_t)INT64_MAX)
            big = 1;
        if (st == QT_NONE || qt_is_int(st)) {
            t->is_int = 1;
            if (big) {
                /* the parser types it: it depends on CONST and on negation */
                t->big = big;
                t->ival = (int64_t)v;
                t->lit_type = st == QT_NONE ? QT_UINT64 : st;
                return;
            }
            /* qb64pe writes the decimal digits as they are, an int or long in C++, whatever the
             * suffix, and converts to the suffix's type only where the value is formatted or stored
             * (literal_narrow_suffix.bas) */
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
    if (qt_is_int(st))
        fatal_at(t->line, "literal %s with an integer suffix is not supported yet", t->text);
    if (st != QT_NONE)
        t->lit_type = st;
    else if (d_exp || (sig > 7 && !saw_exp))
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

/* '_' as the last thing on a line continues the statement on the next. */
static int is_continuation(Lexer *L) {
    if (peekc(L, 0) != '_' || isalnum(peekc(L, 1)) || peekc(L, 1) == '_')
        return 0;
    size_t p = L->pos + 1;
    while (p < L->len && (L->s[p] == ' ' || L->s[p] == '\t' || L->s[p] == '\r'))
        p++;
    return p >= L->len || L->s[p] == '\n';
}

/* ---- main loop ------------------------------------------------------------ */

static char *read_whole_file(const char *path, size_t *len) {
    FILE *f = fopen(path, "rb");
    if (!f)
        fatal("cannot open %s", path);
    StrBuf b;
    sb_init(&b);
    char buf[65536];
    size_t n;
    while ((n = fread(buf, 1, sizeof buf, f)) > 0)
        for (size_t i = 0; i < n; i++)
            sb_putc(&b, buf[i]);
    fclose(f);
    *len = b.len;
    return sb_take(&b);
}

static void lex_file(const char *path, const char *name, int main_line) {
    Lexer L;
    memset(&L, 0, sizeof L);
    L.file = src_add(path, name, main_line);
    L.s = read_whole_file(path, &L.len);
    L.line = 1;
    L.at_stmt_start = 1;
    L.at_line_start = 1;
    int new_line = 1;
    while (L.pos < L.len) {
        if (new_line) {
            new_line = 0;
            if (!cond_active()) {
                skip_inactive_line(&L);
                continue;
            }
        }
        int c = peekc(&L, 0);
        if (c == '\n') {
            push(&L, TK_EOL);
            L.line++;
            L.pos++;
            L.at_stmt_start = 1;
            L.at_line_start = 1;
            new_line = 1;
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
                lex_meta(&L, L.pos, 1);
            else
                skip_to_eol(&L);
            continue;
        }
        if (c == '$' && L.at_stmt_start) {
            lex_meta(&L, L.pos, 0);
            continue;
        }
        L.at_stmt_start = 0;
        if (is_continuation(&L)) {
            skip_to_eol(&L);
            if (L.pos < L.len) {
                L.pos++;
                L.line++;
            }
            continue;
        }
        if (isalpha(c) || c == '_') {
            size_t start = L.pos;
            while (isalnum(peekc(&L, 0)) || peekc(&L, 0) == '_')
                L.pos++;
            char *nm = upper_dup(L.s + start, L.pos - start);
            if (!strcmp(nm, "REM")) {
                free(nm);
                int at_start = statement_start(out);
                while (peekc(&L, 0) == ' ' || peekc(&L, 0) == '\t')
                    L.pos++;
                if (peekc(&L, 0) == '$') {
                    L.at_stmt_start = at_start;
                    lex_meta(&L, L.pos, 1);
                }
                else
                    skip_to_eol(&L);
                continue;
            }
            int data_ok = !strcmp(nm, "DATA") && statement_start(out);
            Token *t = push(&L, TK_IDENT);
            t->text = nm;
            read_suffix(&L, t->suffix);
            if (data_ok && !t->suffix[0])
                lex_data(&L);
            continue;
        }
        if (c == '.' && L.pos > 0 && (isalpha(peekc(&L, 1)) || peekc(&L, 1) == '_') &&
            (isalnum((unsigned char)L.s[L.pos - 1]) || L.s[L.pos - 1] == '_' || L.s[L.pos - 1] == ')')) {
            push(&L, TK_DOT);
            L.pos++;
            continue;
        }
        if (isdigit(c) || (c == '.' && isdigit(peekc(&L, 1)))) {
            lex_number(&L);
            continue;
        }
        if (c == '&') {
            int r = toupper(peekc(&L, 1));
            if (r == 'H' || r == 'O' || r == 'B') {
                lex_radix(&L);
                continue;
            }
        }
        if (c == '"') {
            size_t start = ++L.pos;
            while (L.pos < L.len && L.s[L.pos] != '"' && L.s[L.pos] != '\n')
                L.pos++;
            size_t end = L.pos;
            if (end > start && L.s[end - 1] == '\r' && (end >= L.len || L.s[end] == '\n'))
                end--;
            Token *t = push(&L, TK_STRING);
            t->text = xstrndup(L.s + start, end - start);
            t->len = end - start;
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
        if (c == '#') { push(&L, TK_HASH); L.pos++; continue; }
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
        fatal_at(LOC(L.file, L.line), "unexpected character '%c'", c);
    }
    push(&L, TK_EOL);
}

TokenList lex_program(const char *path) {
    meta_init();
    const char *base = strrchr(path, '/');
    lex_file(path, base ? base + 1 : path, 0);
    if (nconds)
        fatal_at(conds[nconds - 1].loc, "$IF without $END IF");
    Lexer L;
    memset(&L, 0, sizeof L);
    L.line = 1;
    push(&L, TK_EOF);
    return out;
}
