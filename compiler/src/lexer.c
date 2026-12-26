/* Lexer. Case-insensitive names, type suffixes, QB numeric literals, and
 * the metacommands that act on the source text itself: '$INCLUDE (spliced
 * in place, the path taken relative to the including file and its case
 * kept), $IF/$ELSE IF ($ELSEIF)/$ELSE/$END IF and $LET (conformance/include_meta.bas).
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
#include <sys/stat.h>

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

/* qb64pe's UserDefine table, in its order: the presets, then each $LET name
 * once. $LET never changes a preset; a $LET of a preset's name adds an entry. */
typedef struct {
    char *name;
    char *value;
    int preset;
} MetaVar;

static MetaVar *meta_vars;
static int nmeta, meta_cap, npresets;

typedef struct {
    int active;   /* lines are being lexed */
    int taken;    /* a branch of this $IF has been active */
    int outer;    /* the enclosing region was active */
    int has_else; /* its $ELSE has been seen */
    int loc;
} Cond;

static Cond conds[64];
static int nconds;

static int cond_active(void) {
    return nconds == 0 || conds[nconds - 1].active;
}

static void meta_add(const char *name, const char *value, int preset) {
    if (nmeta == meta_cap) {
        meta_cap = meta_cap ? meta_cap * 2 : 32;
        meta_vars = xrealloc(meta_vars, (size_t)meta_cap * sizeof *meta_vars);
    }
    meta_vars[nmeta].name = xstrdup(name);
    meta_vars[nmeta].value = xstrdup(value);
    meta_vars[nmeta].preset = preset;
    nmeta++;
}

/* qb64pe SetPreLET */
static void meta_set(const char *name, const char *value) {
    for (int i = 0; i < nmeta; i++)
        if (!meta_vars[i].preset && !strcmp(meta_vars[i].name, name)) {
            meta_vars[i].value = xstrdup(value);
            return;
        }
    meta_add(name, value, 0);
}

#define META_VERSION "4.5.0"

static void meta_init(void) {
    static int done;
    if (done)
        return;
    done = 1;
    meta_add("WINDOWS", "0", 1);
    meta_add("WIN", "0", 1);
    meta_add("LINUX", "-1", 1);
    meta_add("MAC", "0", 1);
    meta_add("MACOSX", "0", 1);
    meta_add("32BIT", sizeof(void *) == 4 ? "-1" : "0", 1);
    meta_add("64BIT", sizeof(void *) == 8 ? "-1" : "0", 1);
    meta_add("VERSION", META_VERSION, 1);
    meta_add("_QB64PE_", "-1", 1);
    /* qb64pe on Linux x86-64, as _OS$ (no [ARM]) on every target (ADR-1343) */
    meta_add("_ARM_", "0", 1);
    npresets = nmeta;
}

/* qb64pe's RCStateVars behind the precompiler flags: a metacommand or the main
 * pass sets the wanted value, and a pass that ends with a wanted value differing
 * from an unlocked actual one is redone with it (utilities/statevars.bas). */
typedef struct {
    int wanted, actual, locked;
} RCState;

enum { RC_OPT_EXPL, RC_OPT_EXPL_ARR, RC_ASSERTS, RC_CONSOLE, RC_DEBUG, RC_SOCKETS, RC_N };

static RCState rc[RC_N];
static int recompile;

/* the precompiler names, in setPrecompFlags' order, then each one's state */
static const char *const flag_names[] = {"_EXPLICIT_", "_EXPLICITARRAY_", "_ASSERTS_", "_CONSOLE_", "_DEBUG_", "_SOCKETS_"};
static const int flag_state[] = {RC_OPT_EXPL, RC_OPT_EXPL_ARR, RC_ASSERTS, RC_CONSOLE, RC_DEBUG, RC_SOCKETS};
static int flags_read; /* a $IF looked at one of them during this pass */

static void rc_set(int v, int value) {
    rc[v].wanted = value;
    if (rc[v].actual != rc[v].wanted && !rc[v].locked)
        recompile = 1;
}

static void rc_execute(int v) {
    if (!rc[v].locked) {
        rc[v].actual = rc[v].wanted;
        if (rc[v].actual)
            rc[v].locked = 1;
    }
}

static void meta_set_int(const char *name, int value) {
    char buf[16];
    snprintf(buf, sizeof buf, "%d", value);
    meta_set(name, buf);
}

/* qb64pe setPrecompFlags, at the first line of each pass */
static void set_precomp_flags(void) {
    for (int i = 0; i < (int)(sizeof flag_names / sizeof flag_names[0]); i++) {
        int v = rc[flag_state[i]].actual;
        if (flag_state[i] == RC_OPT_EXPL_ARR)
            v = rc[RC_OPT_EXPL].actual | v;
        meta_set_int(flag_names[i], v);
    }
}

static int meta_is_version(int i) {
    return meta_vars[i].preset && !strcmp(meta_vars[i].name, "VERSION");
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

/* A '.' with blanks around it, after a name or ')' and before a name: qb64pe reads
 * a . b and x ( 0 ) . b as a.b and x(0).b (conformance/type_dot_spaces). */
static int spaced_dot(Lexer *L) {
    size_t k = 1;
    while (peekc(L, k) == ' ' || peekc(L, k) == '\t')
        k++;
    int n = peekc(L, k);
    if ((!isalpha(n) && n != '_') || !out.n)
        return 0;
    TokKind last = out.toks[out.n - 1].kind;
    return last == TK_IDENT || last == TK_RPAREN;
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

static int after_then_else(TokenList tl) {
    if (tl.n == 0)
        return 0;
    const Token *p = &tl.toks[tl.n - 1];
    return p->kind == TK_IDENT && p->text && (!strcmp(p->text, "THEN") || !strcmp(p->text, "ELSE"));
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

static int is_regular_file(const char *path) {
    struct stat st;
    return stat(path, &st) == 0 && S_ISREG(st.st_mode);
}

static int is_directory(const char *path) {
    struct stat st;
    return stat(path, &st) == 0 && S_ISDIR(st.st_mode);
}

/* $EXEICON:'file' as qb64pe's prepass checks it (qb64pe.bas, "$EXEICON"):
 * the checks and messages are qb64pe's on every platform; the icon itself is
 * only used in a Windows executable and is not embedded here (ADR-1343).
 * A name starting "./" or ".\" is taken from the main source's directory, any
 * other from the current directory; one with a directory part needs that
 * directory. qb64pe words the missing-file message with the absolute path
 * where a directory part is given: here the path as joined is written. */
static void do_exeicon(Lexer *L, const char *raw, int loc) {
    static int seen_line;
    const char *q1 = strchr(raw, '\'');
    const char *q2 = q1 ? strchr(q1 + 1, '\'') : NULL;
    if (seen_line)
        fatal_at(loc, "$EXEICON already defined in line %d", seen_line);
    if (!q2)
        fatal_at(loc, "Expected $EXEICON:'filename'");
    char *file = trim_dup(q1 + 1, (size_t)(q2 - q1 - 1));
    if (!*file)
        fatal_at(loc, "Expected $EXEICON:'filename'");
    StrBuf b;
    sb_init(&b);
    if (file[0] == '.' && (file[1] == '/' || file[1] == '\\')) {
        sb_printf(&b, "%s%s", dir_of(src_get(0)->path), file + 2);
    } else {
        const char *cut = NULL;
        for (const char *c = file; *c; c++)
            if (*c == '/' || *c == '\\')
                cut = c;
        if (cut) {
            char *dir = xstrndup(file, (size_t)(cut - file + 1));
            if (!is_directory(dir))
                fatal_at(loc, "File '%s' not found", cut + 1);
        }
        sb_printf(&b, "%s", file);
    }
    char *path = sb_take(&b);
    if (!is_regular_file(path))
        fatal_at(loc, "File '%s' not found", path);
    seen_line = L->file == 0 ? L->line : src_get(L->file)->main_line;
}

/* $VERSIONINFO:key=value as qb64pe's prepass checks it; the resource only
 * goes into a Windows executable and is not written here (ADR-1343). Its
 * warning for a string value without quotes is not reproduced. */
static void do_versioninfo(const char *raw, const char *up, int loc) {
    static const char *const strings[] = {"COMPANYNAME", "FILEDESCRIPTION", "FILEVERSION", "INTERNALNAME", "LEGALCOPYRIGHT", "LEGALTRADEMARKS",
                                          "ORIGINALFILENAME", "PRODUCTNAME", "PRODUCTVERSION", "COMMENTS", "WEB"};
    const char *colon = strchr(up, ':');
    const char *eq = colon ? strchr(colon + 1, '=') : NULL;
    if (!eq || eq == colon + 1)
        fatal_at(loc, "Expected $VERSIONINFO:key=value");
    char *key = trim_dup(colon + 1, (size_t)(eq - colon - 1));
    char *value = trim_dup(raw + (eq - up) + 1, strlen(raw + (eq - up) + 1));
    if (!strcmp(key, "FILEVERSION#") || !strcmp(key, "PRODUCTVERSION#")) {
        size_t n = strlen(value);
        int commas = 0, bad = n == 0 || value[n - 1] == ',';
        for (size_t i = 0; i < n && !bad; i++) {
            if (value[i] == ',')
                commas++;
            if (!strchr("0123456789,", value[i]) || (i == n - 1 && commas != 3))
                bad = 1;
        }
        if (bad)
            fatal_at(loc, "Expected $VERSIONINFO:%s=#,#,#,# (4 comma-separated numeric values: major, minor, revision and build)", key);
        return;
    }
    for (size_t i = 0; i < sizeof strings / sizeof strings[0]; i++)
        if (!strcmp(key, strings[i]))
            return;
    fatal_at(loc,
             "Invalid key. (Use FILEVERSION#, PRODUCTVERSION#, CompanyName, FileDescription, FileVersion, InternalName, LegalCopyright, "
             "LegalTrademarks, OriginalFilename, ProductName, ProductVersion, Comments or Web)");
}

/* QB string helpers for the $IF port below: 1-based positions, LTRIM$ and
 * RTRIM$ remove spaces only, MID$ clips as libqb's func_mid does. */
static char *qb_mid(const char *s, long start, long n) {
    long len = (long)strlen(s);
    if (start < 1) {
        n = n - 1 + start;
        start = 1;
    }
    if (n < 1 || start > len)
        return xstrdup("");
    if (start + n > len)
        n = len - start + 1;
    return xstrndup(s + start - 1, (size_t)n);
}

static char *qb_mid_rest(const char *s, long start) {
    long len = (long)strlen(s);
    if (start < 1)
        start = 1;
    return start > len ? xstrdup("") : xstrdup(s + start - 1);
}

static char *qb_trim(const char *s, int left, int right) {
    size_t n = strlen(s);
    if (left)
        while (n && *s == ' ') {
            s++;
            n--;
        }
    if (right)
        while (n && s[n - 1] == ' ')
            n--;
    return xstrndup(s, n);
}

/* qb64pe VerifyNumber: VAL into a LONG gives the text back, so the trimmed
 * text is the decimal form of a 32-bit integer. */
static int meta_number(const char *text) {
    char *t = qb_trim(text, 1, 1);
    const char *p = t[0] == '-' ? t + 1 : t;
    if (!*p || (p[0] == '0' && (p[1] || t[0] == '-')))
        return 0;
    for (const char *c = p; *c; c++)
        if (!isdigit((unsigned char)*c) || c - p > 9)
            return 0;
    long long v = strtoll(t, NULL, 10);
    return v >= -2147483648LL && v <= 2147483647LL;
}

/* VAL of a version segment, stored into a LONG */
static long long version_segment(const char *s) {
    while (*s == ' ')
        s++;
    int neg = *s == '-';
    if (*s == '-' || *s == '+')
        s++;
    long long v = 0;
    for (; isdigit((unsigned char)*s); s++)
        if (v < 10000000000LL)
            v = v * 10 + (*s - '0');
    return neg ? -v : v;
}

/* qb64pe CompareVersions: -1, 0 or 1 by the dot-separated numbers */
static int compare_versions(const char *a, const char *b) {
    char *t = xstrdup(a), *t1 = xstrdup(b);
    size_t n = strlen(t), n1 = strlen(t1);
    if (n >= 8 && !strcmp(t + n - 8, "-UNKNOWN"))
        t[n - 8] = 0;
    if (n1 >= 8 && !strcmp(t1 + n1 - 8, "-UNKNOWN"))
        t1[n1 - 8] = 0;
    for (;;) {
        char *l = strchr(t, '.'), *l1 = strchr(t1, '.');
        long long v, v1;
        if (l) {
            *l = 0;
            v = version_segment(t);
            t = l + 1;
        } else {
            v = version_segment(t);
            t = "";
        }
        if (l1) {
            *l1 = 0;
            v1 = version_segment(t1);
            t1 = l1 + 1;
        } else {
            v1 = version_segment(t1);
            t1 = "";
        }
        if (v < v1)
            return -1;
        if (v > v1)
            return 1;
        if (!*t && !*t1)
            return 0;
        if (!*t)
            return -1;
        if (!*t1)
            return 1;
    }
}

/* A name or a number as a truth value, as EvalPreIF's AND/OR/XOR pass and its
 * last step read it: a LONG decimal is true when not 0; a name is true when
 * any entry of that name has a value other than "0" and "". */
static int meta_truth(const char *s) {
    if (meta_number(s))
        return strtoll(s, NULL, 10) != 0;
    for (int k = 0; k < nmeta; k++)
        if (!strcmp(meta_vars[k].name, s)) {
            char *v = qb_trim(meta_vars[k].value, 1, 1);
            if (strcmp(v, "0") && v[0])
                return 1;
        }
    return 0;
}

/* The condition of a $IF line (skip 3, "$IF") or of an $ELSE IF line from its
 * IF (skip 2): NULL when the line does not end in " THEN", else the text after
 * the keyword without the THEN, trimmed. */
static char *if_condition(const char *line, size_t skip) {
    char *expr = xstrdup(line);
    for (char *c = expr; *c; c++)
        if (*c == '\t')
            *c = ' ';
    char *t = qb_trim(expr, 1, 1);
    size_t n = strlen(t);
    if (n < 5 || strcmp(t + n - 5, " THEN"))
        return NULL;
    t[n - 4] = 0;
    return qb_trim(t + skip, 1, 1);
}

/* qb64pe EvalPreIF. First each NAME op VALUE (op one of = < > <> <= >= and
 * the spellings >< =< =>) becomes -1 or 0: VERSION compares as a version for
 * =, < and >; other names compare as numbers when both sides are LONG
 * decimals and as text otherwise. Then AND, OR and XOR (each with a blank on
 * both sides) combine the words from left to right, without precedence, each
 * word a number or a name (meta_truth). What is left must be one word. */
static int eval_if(const char *cond, int loc) {
    for (size_t f = 0; f < sizeof flag_names / sizeof flag_names[0]; f++)
        if (strstr(cond, flag_names[f]))
            flags_read = 1;
    char *temp = xstrdup(cond);
    static const char ops[3] = {'=', '<', '>'};
    long first;
    do {
        first = 0;
        char firstsym = 0;
        for (int i = 0; i < 3; i++) {
            char *p = strchr(temp, ops[i]);
            long t = p ? (long)(p - temp) + 1 : 0;
            if (first == 0) {
                first = t;
                firstsym = ops[i];
            }
            if (t != 0 && t < first) {
                first = t;
                firstsym = ops[i];
            }
        }
        long second = 0, len = (long)strlen(temp);
        for (long i = first + 1; i <= len; i++) {
            char a = temp[i - 1];
            if (a == ' ')
                continue;
            if (a != '=' && a != '<' && a != '>')
                break;
            if (a == firstsym)
                fatal_at(loc, "Duplicate operator (%c)", a);
            second = i;
        }
        if (!first)
            break;
        char *l = qb_trim(qb_mid(temp, 1, first - 1), 0, 1);
        char *r = qb_trim(qb_mid_rest(temp, second ? second + 1 : first + 1), 1, 0);
        char sym[3] = {temp[first - 1], second ? temp[second - 1] : 0, 0};
        long ll = (long)strlen(l), i;
        for (i = ll; i >= 1; i--)
            if (l[i - 1] == ' ')
                break;
        char *leftside = qb_trim(qb_mid(temp, 1, i), 0, 1);
        l = qb_trim(qb_mid(temp, i + 1, ll - i), 1, 1);
        long rl = (long)strlen(r);
        for (i = 1; i <= rl; i++)
            if (r[i - 1] == ' ')
                break;
        char *rightside = qb_trim(qb_mid_rest(r, i + 1), 1, 0);
        r = qb_trim(qb_mid(r, 1, i - 1), 1, 1);
        if (!strcmp(sym, "=<"))
            strcpy(sym, "<=");
        if (!strcmp(sym, "=>"))
            strcpy(sym, ">=");
        if (!strcmp(sym, "><"))
            strcpy(sym, "<>");
        int res = 0, is_version = !strcmp(l, "VERSION");
        if (!strcmp(sym, "<>"))
            for (int k = 0; k < nmeta && !res; k++)
                res = !strcmp(meta_vars[k].name, l) && strcmp(meta_vars[k].value, r);
        if (!res && strchr(sym, '=')) {
            int found = 0;
            res = is_version && compare_versions(META_VERSION, r) == 0;
            for (int k = 0; k < nmeta && !res; k++) {
                if (meta_is_version(k) || strcmp(meta_vars[k].name, l))
                    continue;
                found = 1;
                res = !strcmp(meta_vars[k].value, r);
            }
            char *rt = qb_trim(r, 1, 1);
            if (!res && !found && !strcmp(rt, "UNDEFINED"))
                res = 1;
            if (!res && found && !strcmp(rt, "DEFINED"))
                res = 1;
        }
        for (int dir = 1; dir >= -1; dir -= 2) {
            if (res || !strchr(sym, dir > 0 ? '>' : '<'))
                continue;
            res = is_version && compare_versions(META_VERSION, r) == dir;
            for (int k = 0; k < nmeta && !res; k++) {
                if (meta_is_version(k) || strcmp(meta_vars[k].name, l))
                    continue;
                int c;
                if (meta_number(r) && meta_number(meta_vars[k].value)) {
                    long long a = strtoll(meta_vars[k].value, NULL, 10), b = strtoll(r, NULL, 10);
                    c = (a > b) - (a < b);
                } else {
                    c = strcmp(meta_vars[k].value, r);
                    c = (c > 0) - (c < 0);
                }
                res = c == dir;
            }
        }
        StrBuf b;
        sb_init(&b);
        sb_printf(&b, "%s%s%s", leftside, res ? " -1 " : " 0 ", rightside);
        temp = sb_take(&b);
    } while (first);
    static const char *const logic[3] = {" AND ", " OR ", " XOR "};
    for (;;) {
        long at = 0;
        int op = 0;
        for (int i = 0; i < 3; i++) {
            char *p = strstr(temp, logic[i]);
            long t = p ? (long)(p - temp) + 1 : 0;
            if (t && (!at || t < at)) {
                at = t;
                op = i;
            }
        }
        if (!at)
            break;
        long oplen = (long)strlen(logic[op]);
        char *leftside = qb_trim(qb_mid(temp, 1, at - 1), 0, 1);
        char *t = qb_mid_rest(temp, at + oplen);
        char *sp = strchr(t, ' ');
        char *m, *rightside;
        if (sp) {
            m = qb_trim(qb_mid(t, 1, (long)(sp - t)), 1, 1);
            rightside = qb_trim(sp, 1, 0);
        } else {
            m = qb_trim(t, 1, 0);
            rightside = "";
        }
        int lr = meta_truth(leftside), rr = meta_truth(m);
        int res = op == 0 ? lr && rr : op == 1 ? lr || rr : lr != rr;
        StrBuf b;
        sb_init(&b);
        sb_printf(&b, "%s%s", res ? " -1 " : " 0 ", rightside);
        temp = sb_take(&b);
    }
    if (!meta_number(temp) && strchr(temp, ' '))
        fatal_at(loc, "Invalid Resolution of $IF; check statements");
    return meta_truth(temp);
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
    /* The checks, their order and their messages are qb64pe's prepass. A
     * condition is evaluated, and can fail, in an inactive region too; only an
     * $ELSE IF after a taken branch is not (errors/meta_if_inactive). */
    if (!strncmp(up, "$IF ", 4)) {
        char *cond = if_condition(up, 3);
        if (!cond)
            fatal_at(loc, "$IF without THEN");
        if (nconds == (int)(sizeof conds / sizeof conds[0]))
            fatal_at(loc, "$IF nested too deeply");
        int outer = cond_active();
        int v = eval_if(cond, loc) && outer;
        conds[nconds].active = v;
        conds[nconds].taken = v;
        conds[nconds].outer = outer;
        conds[nconds].has_else = 0;
        conds[nconds].loc = loc;
        nconds++;
        return 1;
    }
    if (!strcmp(up, "$ELSE")) {
        if (!nconds)
            fatal_at(loc, "$ELSE without $IF");
        Cond *c = &conds[nconds - 1];
        if (c->has_else)
            fatal_at(loc, "$IF block already has $ELSE statement in it");
        c->has_else = 1;
        c->active = c->outer && !c->taken;
        c->taken = 1;
        return 1;
    }
    if (!strncmp(up, "$ELSE", 5)) {
        /* $ELSE IF, also spelled $ELSEIF */
        const char *rest = up + 5;
        while (*rest == ' ')
            rest++;
        if (!strncmp(rest, "IF ", 3)) {
            if (!nconds)
                fatal_at(loc, "$ELSE IF without $IF");
            Cond *c = &conds[nconds - 1];
            if (c->has_else)
                fatal_at(loc, "$ELSE IF cannot follow $ELSE");
            char *cond = if_condition(rest, 2);
            if (!cond)
                fatal_at(loc, "$ELSE IF without THEN");
            if (c->taken) {
                c->active = 0;
                return 1;
            }
            c->active = eval_if(cond, loc) && c->outer;
            c->taken = c->active;
            return 1;
        }
    }
    if (!strcmp(up, "$END IF") || !strcmp(up, "$ENDIF")) {
        if (!nconds)
            fatal_at(loc, "$END IF without $IF");
        nconds--;
        return 1;
    }
    if (!cond_active())
        return 1;
    if (!strncmp(up, "$VERSIONINFO", 12)) {
        do_versioninfo(raw, up, loc);
        return 1;
    }
    if (!strncmp(up, "$EXEICON", 8)) {
        do_exeicon(L, raw, loc);
        return 1;
    }
    if (!strncmp(up, "$LET ", 5)) {
        char *eq = strchr(up + 5, '=');
        if (!eq)
            fatal_at(loc, "expected $LET NAME = value");
        char *name = trim_dup(up + 5, (size_t)(eq - (up + 5)));
        char *val = trim_dup(eq + 1, strlen(eq + 1));
        meta_set(name, val);
        return 1;
    }
    /* qb64pe's prepass sets the precompiler flags as it meets these; the
     * parser still sees them */
    if (!in_comment) {
        int asserts = !strcmp(up, "$ASSERTS") || !strcmp(up, "$ASSERTS:CONSOLE");
        int console = !strcmp(up, "$CONSOLE") || !strcmp(up, "$ASSERTS:CONSOLE") ? 1 : !strcmp(up, "$CONSOLE:ONLY") ? 2 : 0;
        if (asserts) {
            rc_set(RC_ASSERTS, 1);
            meta_set("_ASSERTS_", "1");
        }
        if (console) {
            rc_set(RC_CONSOLE, console);
            meta_set_int("_CONSOLE_", console);
        }
        if (!strcmp(up, "$DEBUG")) {
            rc_set(RC_DEBUG, 1);
            meta_set("_DEBUG_", "1");
        }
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
        if (!strncmp(up, "$IF ", 4) || !strncmp(up, "$ELSE", 5) || !strcmp(up, "$END IF") || !strcmp(up, "$ENDIF"))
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
    if (c == '`' || (c == '~' && c2 == '`')) {
        /* _BIT * n: ` ~` `n ~`n */
        size_t n = c == '~' ? 2 : 1;
        while (n < 6 && isdigit(peekc(L, n)))
            n++;
        memcpy(suffix, L->s + L->pos, n);
        suffix[n] = 0;
        L->pos += n;
        if (isdigit(peekc(L, 0)) || (suffix[n - 1] != '`' && qt_from_suffix(suffix) == QT_NONE)) {
            int bits = atoi(suffix + (c == '~' ? 2 : 1));
            if (bits == 0)
                fatal_at(LOC(L->file, L->line), "Cannot create a _BIT variable of size 0 bits");
            fatal_at(LOC(L->file, L->line), "Invalid symbol");
        }
        return;
    }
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
    int saw_dot = 0, saw_exp = 0, d_exp = 0, f_exp = 0, sig = 0, nonzero_seen = 0;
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
    int c = toupper(peekc(L, 0));
    /* qb64pe's lineformat reads E (SINGLE), D (DOUBLE) or F (_FLOAT) after the mantissa, then
     * a sign and digits, each optional: 23E+ is 23E+0 and 3F is 3F+0 (literals_exp_forms) */
    if (c == 'E' || c == 'D' || c == 'F') {
        saw_exp = 1;
        d_exp = c == 'D';
        f_exp = c == 'F';
        L->pos++;
        exp_start = L->pos;
        if (peekc(L, 0) == '+' || peekc(L, 0) == '-')
            L->pos++;
        while (isdigit(peekc(L, 0)))
            L->pos++;
        exp_end = L->pos;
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
    else if (f_exp)
        t->lit_type = QT_FLOAT;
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
        if (!isdigit((unsigned char)L->s[exp_end - 1]))
            sb_putc(&b, '0');
    }
    if (t->lit_type == QT_FLOAT)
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
        if (c == '.' && ((L.pos > 0 && (isalpha(peekc(&L, 1)) || peekc(&L, 1) == '_') &&
                          (isalnum((unsigned char)L.s[L.pos - 1]) || L.s[L.pos - 1] == '_' || L.s[L.pos - 1] == ')')) ||
                         spaced_dot(&L))) {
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
        if (c == '?' && (statement_start(out) || after_then_else(out))) {
            /* ? is PRINT where a statement starts (conformance/console_question) */
            Token *t = push(&L, TK_IDENT);
            t->text = xstrdup("PRINT");
            L.pos++;
            continue;
        }
        if (c == '#') { push(&L, TK_HASH); L.pos++; continue; }
        if (c == '<' || c == '>' || c == '=') {
            /* qb64pe's lineformat joins two of < = > with only spaces between them and spells
             * >< as <>, => as >= and =< as <= (compare_spellings) */
            size_t k = L.pos + 1;
            while (k < L.len && L.s[k] == ' ')
                k++;
            int c2 = k < L.len ? L.s[k] : 0;
            const char *op = c == '<' ? (c2 == '=' ? "<=" : c2 == '>' ? "<>" : NULL)
                           : c == '>' ? (c2 == '=' ? ">=" : c2 == '<' ? "<>" : NULL)
                                      : (c2 == '>' ? ">=" : c2 == '<' ? "<=" : NULL);
            Token *t = push(&L, TK_OP);
            if (op) {
                t->text = xstrndup(op, 2);
                L.pos = k + 1;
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

/* What qb64pe's main pass sets: OPTION _EXPLICIT and _EXPLICITARRAY, and the
 * sockets dependency of _OPENHOST and _OPENCLIENT (subs_functions.bas), which
 * $DEBUG brings in too: its vwatch.bm calls _OPENCLIENT (meta_if_debug_sockets). */
static void main_pass_states(void) {
    for (int i = 0; i < out.n; i++) {
        const Token *t = &out.toks[i];
        if (t->kind == TK_META && !strcmp(t->text, "$DEBUG"))
            rc_set(RC_SOCKETS, 1);
        if (t->kind != TK_IDENT)
            continue;
        if (!strcmp(t->text, "_OPENHOST") || !strcmp(t->text, "_OPENCLIENT"))
            rc_set(RC_SOCKETS, 1);
        if (!strcmp(t->text, "OPTION") && i + 1 < out.n && out.toks[i + 1].kind == TK_IDENT) {
            if (!strcmp(out.toks[i + 1].text, "_EXPLICIT"))
                rc_set(RC_OPT_EXPL, 1);
            if (!strcmp(out.toks[i + 1].text, "_EXPLICITARRAY"))
                rc_set(RC_OPT_EXPL_ARR, 1);
        }
    }
}

/* ---- dotted names -------------------------------------------------------- */

/* qb64pe decides statement by statement whether a '.' selects a TYPE element or is part of a
 * name (source/qb64pe.bas, "convert non-UDT dimensioned periods to _046_"). Each '.' that is
 * not the last element of its statement is looked at in turn, with the element before it:
 * after a ')' or after an earlier element selection it selects an element; after a name that
 * is a TYPE variable (or an array of a TYPE) visible in the scope it selects an element; after
 * any other name the two names are fused into one, written with _046_ for the period, so
 * `path.exe$` is a plain variable and so is `t.path.exe$` (the second '.' looks at `path`, the
 * raw element before it, not at the fused name). The scope is what findid sees: DIM SHARED
 * names everywhere, other names in the module or in the SUB or FUNCTION that declared them
 * (parameters and the SHARED statement included). Conformance: dot_names, dot_names_scope. */
typedef struct {
    char **v;
    int n, cap;
} NameSet;

static void ns_clear(NameSet *s) {
    for (int i = 0; i < s->n; i++)
        free(s->v[i]);
    s->n = 0;
}

static int ns_has(const NameSet *s, const char *name) {
    for (int i = 0; i < s->n; i++)
        if (!strcmp(s->v[i], name))
            return 1;
    return 0;
}

static void ns_add(NameSet *s, const char *name) {
    if (ns_has(s, name))
        return;
    if (s->n == s->cap) {
        s->cap = s->cap ? s->cap * 2 : 16;
        s->v = xrealloc(s->v, (size_t)s->cap * sizeof *s->v);
    }
    s->v[s->n++] = xstrdup(name);
}

typedef struct {
    NameSet types, mod_udt, shared_udt, loc_udt;
    int in_proc, in_type, in_decl;
} DotScope;

static int tok_kw(const Token *t, const char *k) {
    return t->kind == TK_IDENT && !t->suffix[0] && !strcmp(t->text, k);
}

static int is_udt_name(const DotScope *d, const char *name) {
    return ns_has(&d->shared_udt, name) || ns_has(d->in_proc ? &d->loc_udt : &d->mod_udt, name);
}

static int is_decl_modifier(const Token *t) {
    return tok_kw(t, "DIM") || tok_kw(t, "REDIM") || tok_kw(t, "SHARED") || tok_kw(t, "STATIC") ||
           tok_kw(t, "_PRESERVE") || tok_kw(t, "COMMON");
}

/* The TYPE variables that toks[from, to) declares: `name[(...)] AS type` and `AS type a, b(...)`. */
static void dot_declare(DotScope *d, const Token *toks, int from, int to, int shared) {
    NameSet *dst = d->in_proc ? &d->loc_udt : shared ? &d->shared_udt : &d->mod_udt;
    for (int j = from; j + 1 < to; j++) {
        if (!tok_kw(&toks[j], "AS") || toks[j + 1].kind != TK_IDENT || !ns_has(&d->types, toks[j + 1].text))
            continue;
        const Token *b = j > from ? &toks[j - 1] : NULL;
        if (b && b->kind == TK_RPAREN) {
            int depth = 0, k = j - 1;
            for (; k >= from; k--) {
                if (toks[k].kind == TK_RPAREN)
                    depth++;
                else if (toks[k].kind == TK_LPAREN && --depth == 0)
                    break;
            }
            b = k > from ? &toks[k - 1] : NULL;
        }
        if (b && b->kind == TK_IDENT && !is_decl_modifier(b)) {
            ns_add(dst, b->text);
            continue;
        }
        if (j > from && !is_decl_modifier(&toks[j - 1]))
            continue;
        for (int k = j + 2; k < to;) {
            if (toks[k].kind != TK_IDENT || tok_kw(&toks[k], "AS"))
                break;
            ns_add(dst, toks[k].text);
            k++;
            if (k < to && toks[k].kind == TK_LPAREN) {
                int depth = 0;
                for (; k < to; k++) {
                    if (toks[k].kind == TK_LPAREN)
                        depth++;
                    else if (toks[k].kind == TK_RPAREN && --depth == 0) {
                        k++;
                        break;
                    }
                }
            }
            if (k >= to || toks[k].kind != TK_COMMA)
                break;
            k++;
        }
    }
}

/* What one statement, toks[from, to) after its dots are settled, changes in the scope */
static void dot_statement(DotScope *d, const Token *toks, int from, int to) {
    if (from < to && toks[from].kind == TK_NUMBER && toks[from].line_start)
        from++;
    if (from >= to)
        return;
    const Token *f = &toks[from];
    if (tok_kw(f, "END") && from + 1 < to) {
        if (tok_kw(&toks[from + 1], "TYPE"))
            d->in_type = 0;
        else if (tok_kw(&toks[from + 1], "DECLARE"))
            d->in_decl = 0;
        else if (tok_kw(&toks[from + 1], "SUB") || tok_kw(&toks[from + 1], "FUNCTION")) {
            d->in_proc = 0;
            ns_clear(&d->loc_udt);
        }
        return;
    }
    if (tok_kw(f, "TYPE") && from + 1 < to && toks[from + 1].kind == TK_IDENT) {
        ns_add(&d->types, toks[from + 1].text);
        d->in_type = 1;
        return;
    }
    if (d->in_type || d->in_decl)
        return;
    if (tok_kw(f, "DECLARE") && from + 1 < to &&
        (tok_kw(&toks[from + 1], "LIBRARY") || tok_kw(&toks[from + 1], "DYNAMIC") ||
         tok_kw(&toks[from + 1], "CUSTOMTYPE") || tok_kw(&toks[from + 1], "STATIC"))) {
        d->in_decl = 1;
        return;
    }
    if (tok_kw(f, "SUB") || tok_kw(f, "FUNCTION")) {
        d->in_proc = 1;
        ns_clear(&d->loc_udt);
        dot_declare(d, toks, from, to, 0);
        return;
    }
    for (int k = from; k < to; k++) {
        const Token *t = &toks[k];
        if (k != from && !tok_kw(&toks[k - 1], "THEN") && !tok_kw(&toks[k - 1], "ELSE"))
            continue;
        if (tok_kw(t, "SHARED") && d->in_proc) {
            for (int j = k + 1; j < to; j++)
                if (toks[j].kind == TK_IDENT && !tok_kw(&toks[j - 1], "AS") && ns_has(&d->mod_udt, toks[j].text))
                    ns_add(&d->loc_udt, toks[j].text);
            dot_declare(d, toks, k + 1, to, 0);
        } else if (tok_kw(t, "DIM") || tok_kw(t, "REDIM") || tok_kw(t, "STATIC") || tok_kw(t, "COMMON")) {
            int shared = 0;
            for (int j = k + 1; j < to && is_decl_modifier(&toks[j]); j++)
                shared |= tok_kw(&toks[j], "SHARED");
            dot_declare(d, toks, k + 1, to, shared);
        }
    }
}

static void fuse_dots(void) {
    static DotScope d;
    ns_add(&d.types, "_MEM");
    Token *toks = out.toks;
    /* every TYPE is known from the start, wherever it is written (type_in_sub) */
    for (int i = 0; i + 1 < out.n; i++) {
        const Token *p = i ? &toks[i - 1] : NULL;
        int at_start = !p || p->kind == TK_EOL || p->kind == TK_COLON || (p->kind == TK_NUMBER && p->line_start);
        if (at_start && tok_kw(&toks[i], "TYPE") && toks[i + 1].kind == TK_IDENT)
            ns_add(&d.types, toks[i + 1].text);
    }
    int w = 0, r = 0;
    while (r < out.n) {
        int e = r;
        while (e < out.n && toks[e].kind != TK_COLON && toks[e].kind != TK_EOL && toks[e].kind != TK_EOF)
            e++;
        int ws = w, except = 0;
        TokKind prev_kind = TK_EOL;
        const char *prev_text = "";
        for (int i = r; i < e; i++) {
            Token *t = &toks[i];
            if (i > r) {
                if (except == 1)
                    except = 2;
                else if (t->kind == TK_DOT && i + 1 < e && toks[i + 1].kind == TK_IDENT) {
                    if (except == 2 || prev_kind == TK_RPAREN || (prev_kind == TK_IDENT && is_udt_name(&d, prev_text)))
                        except = 1;
                    else if (prev_kind == TK_IDENT && w > ws && !toks[w - 1].suffix[0]) {
                        Token *last = &toks[w - 1], *nx = &toks[i + 1];
                        size_t la = strlen(last->text), lb = strlen(nx->text);
                        last->text = xrealloc(last->text, la + lb + 6);
                        memcpy(last->text + la, "_046_", 5);
                        memcpy(last->text + la + 5, nx->text, lb + 1);
                        memcpy(last->suffix, nx->suffix, sizeof last->suffix);
                        prev_text = nx->text;
                        i++;
                        continue;
                    }
                } else
                    except = 0;
            }
            toks[w++] = *t;
            prev_kind = t->kind;
            prev_text = t->text ? t->text : "";
        }
        dot_statement(&d, toks, ws, w);
        if (e < out.n)
            toks[w++] = toks[e];
        r = e + 1;
    }
    out.n = w;
}

/* One pass per qb64pe compile pass: a pass whose metacommands or main-pass
 * statements change a precompiler flag is redone with the flag's new value
 * from the first line, as qb64pe recompiles, so $IF _CONSOLE_ above $CONSOLE
 * sees it (meta_if_flag_order). A pass whose $IFs read no flag is final. */
TokenList lex_program(const char *path) {
    meta_init();
    const char *base = strrchr(path, '/');
    for (;;) {
        out.n = 0;
        nconds = 0;
        nmeta = npresets;
        src_reset();
        embed_reset();
        recompile = 0;
        flags_read = 0;
        set_precomp_flags();
        lex_file(path, base ? base + 1 : path, 0);
        if (nconds)
            fatal_at(conds[nconds - 1].loc, "$IF without $END IF");
        main_pass_states();
        if (!recompile || !flags_read)
            break;
        for (int v = 0; v < RC_N; v++)
            rc_execute(v);
    }
    fuse_dots();
    Lexer L;
    memset(&L, 0, sizeof L);
    L.line = 1;
    push(&L, TK_EOF);
    return out;
}
