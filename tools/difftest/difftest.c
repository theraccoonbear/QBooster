/* difftest: random program generator, reducer and output comparer for
 * differential testing of qbooster against qb64pe (docs/adr/0010-*.md).
 *
 *   difftest gen SEED [-m MASK] [-n PROBES] [-x P,P,...]
 *   difftest reduce SEED PROBE [-m MASK] [-p PATH] [-f]
 *   difftest cmp EXPECTED ACTUAL
 *   difftest areas
 *
 * The generator only writes programs. It never computes what a program
 * should print: qb64pe decides that. Values are inspected only to keep
 * generated programs away from runtime errors (zero divisors, CINT/CLNG
 * arguments out of range) and to keep literals lexically valid. */
#include <ctype.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ---- feature areas ------------------------------------------------------ */

enum {
    A_FMT = 1 << 0,    /* SINGLE/DOUBLE/_FLOAT values, PRINT and STR$ */
    A_INT = 1 << 1,    /* integer arithmetic, wrap, stores, CINT/CLNG */
    A_DIV = 1 << 2,    /* \ and MOD */
    A_MIX = 1 << 3,    /* operands of different types in one expression */
    A_LOGIC = 1 << 4,  /* relational and logical operators */
    A_STR = 1 << 5,    /* concatenation, LEN, STR$, string comparison */
    A_STRFN = 1 << 6,  /* LEFT$ RIGHT$ MID$ ... (needs the M2 string library) */
    A_ONERR = 1 << 7,  /* ON ERROR handler; error-raising arguments allowed */
    A_MATHFN = 1 << 8, /* ABS SGN */
    A_POW = 1 << 9,    /* ^ with small integer exponents */
};

static const struct {
    const char *name;
    int bit;
    const char *what;
} areas[] = {
    {"fmt", A_FMT, "SINGLE/DOUBLE/_FLOAT literals and expressions through PRINT and STR$"},
    {"int", A_INT, "INTEGER/LONG/_INTEGER64 arithmetic, wraparound, stores, CINT/CLNG"},
    {"div", A_DIV, "\\ and MOD with integer and float operands"},
    {"mix", A_MIX, "mixed-type operands (promotion)"},
    {"logic", A_LOGIC, "relational operators, NOT AND OR XOR EQV IMP"},
    {"str", A_STR, "string concatenation, LEN, STR$, string comparison"},
    {"strfn", A_STRFN, "LEFT$ RIGHT$ MID$ LTRIM$ RTRIM$ UCASE$ LCASE$ SPACE$ STRING$ CHR$ INSTR VAL"},
    {"onerr", A_ONERR, "ON ERROR handler; arguments that raise runtime errors"},
    {"mathfn", A_MATHFN, "ABS SGN"},
    {"pow", A_POW, "^ with small integer exponents"},
};
#define NAREAS ((int)(sizeof areas / sizeof areas[0]))
/* What qbooster compiles today; extend as areas land. */
#define DEFAULT_MASK (A_FMT | A_INT | A_DIV | A_MIX | A_LOGIC | A_STR | A_STRFN | A_ONERR | A_MATHFN | A_POW)

/* ---- deterministic PRNG (splitmix64) ------------------------------------ */

typedef struct {
    uint64_t s;
} Rng;

static uint64_t rnext(Rng *r) {
    uint64_t z = (r->s += 0x9E3779B97F4A7C15ULL);
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
    return z ^ (z >> 31);
}
static int rint_(Rng *r, int n) { return (int)(rnext(r) % (uint64_t)n); }
static int chance(Rng *r, int pct) { return rint_(r, 100) < pct; }
static Rng rng_for(uint64_t seed, uint64_t stream) {
    Rng r;
    r.s = seed * 0xD1B54A32D192ED03ULL ^ (stream + 1) * 0x8CB92BA72F3D8DD7ULL;
    rnext(&r);
    return r;
}

/* ---- types and variables ------------------------------------------------ */

enum { T_INT, T_LONG, T_I64, T_SNG, T_DBL, T_FLT, T_STR, NTYPES };
static const char *tname[NTYPES] = {"INTEGER", "LONG", "_INTEGER64", "SINGLE", "DOUBLE", "_FLOAT", "STRING"};
static const char *tsuffix[NTYPES] = {"%", "&", "&&", "!", "#", "##", "$"};
static const char tletter[NTYPES] = {'i', 'l', 'q', 's', 'd', 'f', 't'};
#define VARS_PER_TYPE 2
#define NVARS (NTYPES * VARS_PER_TYPE)

static int is_float_t(int t) { return t == T_SNG || t == T_DBL || t == T_FLT; }

static char inits[NVARS][80];
static int var_type(int v) { return v / VARS_PER_TYPE; }
static void var_name(int v, char *out) { sprintf(out, "%c%d", tletter[var_type(v)], v % VARS_PER_TYPE + 1); }

/* ---- expression trees --------------------------------------------------- */

enum { K_LIT, K_SLIT, K_VAR, K_UN, K_BIN, K_CALL };
enum { R_ANY, R_DIVISOR, R_EXPONENT, R_CINT, R_CLNG, R_COUNT, R_START, R_CODE };

enum {
    O_POW, O_NEG, O_MUL, O_DIV, O_IDIV, O_MOD, O_ADD, O_SUB, O_EQ, O_NE, O_LT, O_GT, O_LE, O_GE,
    O_NOT, O_AND, O_OR, O_XOR, O_EQV, O_IMP, NOPS
};
static const char *opname[NOPS] = {"^", "-", "*", "/", "\\", "MOD", "+", "-", "=", "<>", "<", ">", "<=", ">=",
                                   "NOT", "AND", "OR", "XOR", "EQV", "IMP"};
static const int opprec[NOPS] = {13, 12, 11, 11, 10, 9, 8, 8, 7, 7, 7, 7, 7, 7, 6, 5, 4, 3, 2, 1};

typedef struct {
    const char *name;
    int nargs;    /* fixed arity */
    int ret_str;  /* returns a string */
    int arg_str[3];
    int arg_role[3];
    int area;
} Func;

static const Func funcs[] = {
    {"STR$", 1, 1, {0}, {R_ANY}, A_STR | A_FMT},
    {"LEN", 1, 0, {1}, {R_ANY}, A_STR},
    {"CINT", 1, 0, {0}, {R_CINT}, A_INT},
    {"CLNG", 1, 0, {0}, {R_CLNG}, A_INT},
    {"INT", 1, 0, {0}, {R_ANY}, A_INT | A_FMT},
    {"FIX", 1, 0, {0}, {R_ANY}, A_INT | A_FMT},
    {"LEFT$", 2, 1, {1, 0}, {R_ANY, R_COUNT}, A_STRFN},
    {"RIGHT$", 2, 1, {1, 0}, {R_ANY, R_COUNT}, A_STRFN},
    {"MID$", 2, 1, {1, 0}, {R_ANY, R_START}, A_STRFN},
    {"MID$", 3, 1, {1, 0, 0}, {R_ANY, R_START, R_COUNT}, A_STRFN},
    {"LTRIM$", 1, 1, {1}, {R_ANY}, A_STRFN},
    {"RTRIM$", 1, 1, {1}, {R_ANY}, A_STRFN},
    {"UCASE$", 1, 1, {1}, {R_ANY}, A_STRFN},
    {"LCASE$", 1, 1, {1}, {R_ANY}, A_STRFN},
    {"SPACE$", 1, 1, {0}, {R_COUNT}, A_STRFN},
    {"STRING$", 2, 1, {0, 0}, {R_COUNT, R_CODE}, A_STRFN},
    {"CHR$", 1, 1, {0}, {R_CODE}, A_STRFN},
    {"INSTR", 2, 0, {1, 1}, {R_ANY, R_ANY}, A_STRFN},
    {"INSTR", 3, 0, {0, 1, 1}, {R_START, R_ANY, R_ANY}, A_STRFN},
    {"VAL", 1, 0, {1}, {R_ANY}, A_STRFN},
    {"ABS", 1, 0, {0}, {R_ANY}, A_MATHFN},
    {"SGN", 1, 0, {0}, {R_ANY}, A_MATHFN},
};
#define NFUNCS ((int)(sizeof funcs / sizeof funcs[0]))

typedef struct Node {
    int kind, op, role, isstr;
    int var;       /* K_VAR */
    char lit[80];  /* K_LIT (numeric literal text) / K_SLIT (string contents) */
    int n;
    struct Node *c[3];
} Node;

static Node *node_new(int kind) {
    Node *n = calloc(1, sizeof *n);
    if (!n) {
        fprintf(stderr, "difftest: out of memory\n");
        exit(2);
    }
    n->kind = kind;
    return n;
}
static void node_free(Node *n) {
    if (!n) return;
    for (int i = 0; i < n->n; i++)
        if (n->c[i]) node_free(n->c[i]);
    free(n);
}
static Node *node_copy(const Node *n) {
    Node *m = node_new(n->kind);
    *m = *n;
    for (int i = 0; i < n->n; i++)
        m->c[i] = node_copy(n->c[i]);
    return m;
}

/* ---- literals ----------------------------------------------------------- */

/* Numeric value of a literal text, only to keep generated arguments in the
 * ranges that do not raise runtime errors (see the header comment). */
static double lit_value(const char *s) {
    char buf[80];
    size_t j = 0;
    for (size_t i = 0; s[i] && j < sizeof buf - 1; i++) {
        char c = s[i];
        if (c == '!' || c == '#' || c == '%' || c == '&') break;
        buf[j++] = (c == 'D' || c == 'd') ? 'E' : c;
    }
    buf[j] = 0;
    return strtod(buf, NULL);
}
static int lit_has_point_or_exp(const char *s) { return strpbrk(s, ".EeDd") != NULL; }

static int role_ok(int role, const char *lit, int onerr) {
    double v = lit_value(lit);
    double a = v < 0 ? -v : v;
    int integral = !lit_has_point_or_exp(lit);
    switch (role) {
    case R_DIVISOR: return integral ? v != 0 : a >= 1.5 && a < 1e15;
    case R_EXPONENT: return integral && v >= 0 && v <= 4;
    case R_CINT: return onerr || a <= 32767;
    case R_CLNG: return onerr || a <= 2147483647.0;
    case R_COUNT: return onerr || (integral && v >= 0 && v <= 40);
    case R_START: return onerr || (integral && v >= 1 && v <= 40);
    case R_CODE: return onerr || (integral && v >= 32 && v <= 126);
    default: return 1;
    }
}

static const char *int_bases[] = {"0", "1", "2", "3", "7", "10", "100", "127", "128", "255", "256", "1000",
                                  "32767", "32768", "65535", "65536", "100000", "2147483647", "2147483648",
                                  "4294967295", "4294967296", "1000000000000", "9223372036854775807"};
static const char *float_specials[] = {"0.1", ".5", "1.5", "2.5", "-2.5", "0.0", "-0.0", "1E+07", "9999999",
                                       "9999999.5", "1E+16", "1D+16", "999999999999999.9", "1234567.5",
                                       "0.00001", "1E-05", "1.192093E-07", "3.4E+38", "1.7976931348623157D+308",
                                       "2.2250738585072014D-308", "0.30000000000000004", "123456.7", "65536.5",
                                       "32767.5", "-32768.5", "2147483647.5", "4.940656458412465D-324"};

/* An integer literal that fits type t (the type a variable or suffix needs). */
static void gen_int_lit(Rng *r, char *out, int t, int allow_suffix) {
    int maxb = t == T_INT ? 14 : t == T_LONG ? 18 : 23;
    const char *b = int_bases[rint_(r, maxb)];
    long long v = strtoll(b, NULL, 10);
    if (v > 2 && v < 9223372036854775807LL - 2) v += rint_(r, 5) - 2;
    int neg = chance(r, 35);
    long long lim = t == T_INT ? 32767 : t == T_LONG ? 2147483647LL : 9223372036854775807LL;
    if (v > lim) v = lim;
    /* not the most negative _INTEGER64: qbooster rejects its literal 9223372036854775808 (not supported yet) */
    if (neg && v == lim && t != T_I64 && chance(r, 50)) {
        /* the most negative value of the type */
        sprintf(out, "-%lld", v);
        size_t len = strlen(out);
        int d = out[len - 1] - '0';
        out[len - 1] = (char)('0' + d + 1);
    } else {
        sprintf(out, "%s%lld", neg ? "-" : "", v);
    }
    if (allow_suffix && chance(r, 25)) {
        double a = lit_value(out);
        if (a < 0) a = -a;
        int st = a <= 32767 ? rint_(r, 3) : a <= 2147483647.0 ? 1 + rint_(r, 2) : 2;
        strcat(out, tsuffix[st]);
    }
}

static void gen_float_lit(Rng *r, char *out, int allow_suffix) {
    if (chance(r, 35)) {
        strcpy(out, float_specials[rint_(r, (int)(sizeof float_specials / sizeof float_specials[0]))]);
    } else {
        int nd = 1 + rint_(r, chance(r, 50) ? 7 : 18);
        char digits[24];
        for (int i = 0; i < nd; i++)
            digits[i] = (char)('0' + (i == 0 ? 1 + rint_(r, 9) : rint_(r, 10)));
        digits[nd] = 0;
        int point = rint_(r, nd + 1);
        char m[40];
        sprintf(m, "%s%.*s.%s", chance(r, 30) ? "-" : "", point, digits, digits + point);
        if (chance(r, 35)) {
            int dexp = chance(r, 30);
            int e = rint_(r, dexp ? 60 : 50) - (dexp ? 30 : 25);
            sprintf(out, "%s%c%c%02d", m, dexp ? 'D' : 'E', e < 0 ? '-' : '+', e < 0 ? -e : e);
        } else {
            strcpy(out, m);
        }
    }
    if (allow_suffix && !strpbrk(out, "EeDd") && chance(r, 30)) {
        static const char *fs[] = {"!", "#", "##"};
        strcat(out, fs[rint_(r, 3)]);
    }
}

static void gen_role_lit(Rng *r, char *out, int role, int onerr) {
    if (onerr && chance(r, 20)) {
        /* small out-of-range values: illegal function call, caught by the handler */
        static const char *bad[] = {"-1", "0", "256", "-2"};
        if (role == R_COUNT || role == R_START || role == R_CODE) {
            strcpy(out, bad[rint_(r, 4)]);
            if (role == R_COUNT && !strcmp(out, "0")) strcpy(out, "-1");
            return;
        }
    }
    switch (role) {
    case R_DIVISOR:
        if (chance(r, 70)) {
            static const char *d[] = {"1", "2", "3", "7", "10", "-1", "-2", "-3", "-7", "256", "32768", "65536", "-32768"};
            strcpy(out, d[rint_(r, 13)]);
        } else {
            static const char *d[] = {"1.5", "2.5", "-1.5", "-2.5", "3.4", "2.6", "7.5", "-7.5", "1.6!", "2.5#"};
            strcpy(out, d[rint_(r, 10)]);
        }
        return;
    case R_EXPONENT: sprintf(out, "%d", rint_(r, 5)); return;
    case R_COUNT: sprintf(out, "%d", rint_(r, 8)); return;
    case R_START: sprintf(out, "%d", 1 + rint_(r, 8)); return;
    case R_CODE: sprintf(out, "%d", 32 + rint_(r, 95)); return;
    case R_CINT:
    case R_CLNG: {
        static const char *c[] = {"0.5", "1.5", "2.5", "-0.5", "-1.5", "-2.5", "3.5", "32767.4", "-32768.4",
                                  "32766.5", "-32767.5", "12345.5", "0.49999997", "100000.5", "-2147483647.5",
                                  "2147483646.5", "1E+09", "-1.5E+09", "7.5!", "8.5#"};
        int n = role == R_CINT ? 13 : 20;
        strcpy(out, c[rint_(r, n)]);
        return;
    }
    default: strcpy(out, "1"); return;
    }
}

static const char *str_lits[] = {"", " ", "a", "abc", "  x  ", "Hello", "hello", "HELLO", "123", " -1.5",
                                 "1E+3", "&H10", "abcABCabc", "zz", "a b c", "2147483648"};

/* ---- generation --------------------------------------------------------- */

typedef struct {
    int mask;
    int pool[NTYPES]; /* numeric leaf types allowed in this probe */
    int npool;
} Ctx;

static Node *gen_num(Rng *r, Ctx *cx, int depth);
static Node *gen_str(Rng *r, Ctx *cx, int depth);

static Node *gen_leaf_num(Rng *r, Ctx *cx) {
    int t = cx->pool[rint_(r, cx->npool)];
    if (chance(r, 45)) {
        Node *n = node_new(K_VAR);
        n->var = t * VARS_PER_TYPE + rint_(r, VARS_PER_TYPE);
        return n;
    }
    Node *n = node_new(K_LIT);
    if (is_float_t(t))
        gen_float_lit(r, n->lit, 1);
    else
        gen_int_lit(r, n->lit, T_I64, 1);
    return n;
}

static Node *gen_role(Rng *r, Ctx *cx, int role, int depth) {
    int onerr = (cx->mask & A_ONERR) != 0;
    /* counts, positions and character codes stay small literals even with the
     * handler: an arbitrary count can ask for gigabytes (SPACE$); divisors
     * too: a qb64pe program that divides by zero hangs even under ON ERROR */
    int free_arg = role == R_EXPONENT || role == R_CINT || role == R_CLNG;
    if (role == R_ANY || (onerr && free_arg && chance(r, 60)))
        return gen_num(r, cx, depth);
    Node *n = node_new(K_LIT);
    gen_role_lit(r, n->lit, role, onerr);
    n->role = role;
    return n;
}

static Node *mk_bin(int op, Node *a, Node *b) {
    Node *n = node_new(K_BIN);
    n->op = op;
    n->n = 2;
    n->c[0] = a;
    n->c[1] = b;
    n->isstr = (op == O_ADD && a->isstr);
    return n;
}

static Node *gen_call(Rng *r, Ctx *cx, int want_str, int depth) {
    int cand[NFUNCS], nc = 0;
    for (int i = 0; i < NFUNCS; i++)
        if ((funcs[i].area & cx->mask) && funcs[i].ret_str == want_str)
            cand[nc++] = i;
    if (!nc) return NULL;
    int f = cand[rint_(r, nc)];
    Node *n = node_new(K_CALL);
    n->op = f;
    n->isstr = funcs[f].ret_str;
    n->n = funcs[f].nargs;
    for (int i = 0; i < n->n; i++) {
        if (funcs[f].arg_str[i])
            n->c[i] = gen_str(r, cx, depth - 1);
        else
            n->c[i] = gen_role(r, cx, funcs[f].arg_role[i], depth - 1);
        if (funcs[f].arg_role[i] != R_ANY) n->c[i]->role = funcs[f].arg_role[i];
    }
    return n;
}

static Node *gen_num(Rng *r, Ctx *cx, int depth) {
    if (depth <= 0 || chance(r, 25)) return gen_leaf_num(r, cx);
    int m = cx->mask;
    for (int tries = 0; tries < 8; tries++) {
        switch (rint_(r, 9)) {
        case 0:
        case 1: {
            static const int ar[] = {O_ADD, O_SUB, O_MUL};
            return mk_bin(ar[rint_(r, 3)], gen_num(r, cx, depth - 1), gen_num(r, cx, depth - 1));
        }
        case 2:
            if (!(m & (A_FMT | A_MIX))) break;
            return mk_bin(O_DIV, gen_num(r, cx, depth - 1), gen_role(r, cx, R_DIVISOR, 0));
        case 3:
            if (!(m & A_DIV)) break;
            {
                Node *d = gen_role(r, cx, R_DIVISOR, 0);
                d->role = R_DIVISOR;
                return mk_bin(chance(r, 50) ? O_IDIV : O_MOD, gen_num(r, cx, depth - 1), d);
            }
        case 4:
            if (!(m & A_POW)) break;
            {
                Node *e = gen_role(r, cx, R_EXPONENT, 0);
                e->role = R_EXPONENT;
                return mk_bin(O_POW, gen_num(r, cx, depth - 1), e);
            }
        case 5: {
            if (chance(r, 70) || !(m & A_LOGIC)) {
                Node *n = node_new(K_UN);
                n->op = O_NEG;
                n->n = 1;
                n->c[0] = gen_num(r, cx, depth - 1);
                return n;
            }
            Node *n = node_new(K_UN);
            n->op = O_NOT;
            n->n = 1;
            n->c[0] = gen_num(r, cx, depth - 1);
            return n;
        }
        case 6:
            if (!(m & A_LOGIC)) break;
            if ((m & A_STR) && chance(r, 25))
                return mk_bin(O_EQ + rint_(r, 6), gen_str(r, cx, depth - 1), gen_str(r, cx, depth - 1));
            return mk_bin(O_EQ + rint_(r, 6), gen_num(r, cx, depth - 1), gen_num(r, cx, depth - 1));
        case 7:
            if (!(m & A_LOGIC)) break;
            return mk_bin(O_AND + rint_(r, 5), gen_num(r, cx, depth - 1), gen_num(r, cx, depth - 1));
        case 8: {
            Node *n = gen_call(r, cx, 0, depth);
            if (n) return n;
            break;
        }
        }
    }
    return gen_leaf_num(r, cx);
}

static Node *gen_str(Rng *r, Ctx *cx, int depth) {
    if (depth <= 0 || chance(r, 35)) {
        if (chance(r, 40)) {
            Node *n = node_new(K_VAR);
            n->var = T_STR * VARS_PER_TYPE + rint_(r, VARS_PER_TYPE);
            n->isstr = 1;
            return n;
        }
        Node *n = node_new(K_SLIT);
        n->isstr = 1;
        strcpy(n->lit, str_lits[rint_(r, (int)(sizeof str_lits / sizeof str_lits[0]))]);
        return n;
    }
    if (chance(r, 40)) {
        Node *n = mk_bin(O_ADD, gen_str(r, cx, depth - 1), gen_str(r, cx, depth - 1));
        n->isstr = 1;
        return n;
    }
    Node *n = gen_call(r, cx, 1, depth);
    if (n) return n;
    return gen_str(r, cx, 0);
}

/* ---- probes ------------------------------------------------------------- */

enum { P_PRINT, P_STR, P_STORE, P_SPRINT };

typedef struct {
    int kind;
    int target; /* P_STORE: type of the scratch variable */
    Node *e;
} Probe;

static int pick_areas(Rng *r, int mask) {
    int bits[NAREAS], nb = 0;
    for (int i = 0; i < NAREAS; i++)
        if ((mask & areas[i].bit) && areas[i].bit != A_ONERR)
            bits[nb++] = areas[i].bit;
    if (!nb) return 0;
    return bits[rint_(r, nb)];
}

static Probe gen_probe(uint64_t seed, int idx, int mask) {
    Rng r = rng_for(seed, (uint64_t)idx);
    Probe p;
    memset(&p, 0, sizeof p);
    int focus = pick_areas(&r, mask);
    Ctx cx;
    cx.mask = mask;
    cx.npool = 0;
    int depth = 1 + rint_(&r, 4);
    if (focus == A_STR || focus == A_STRFN) {
        for (int t = T_INT; t <= T_DBL; t++)
            cx.pool[cx.npool++] = t;
        if (chance(&r, 50)) {
            p.kind = P_SPRINT;
            p.e = gen_str(&r, &cx, depth);
            if (!p.e->isstr) p.kind = P_PRINT;
        } else {
            Node *n = gen_call(&r, &cx, 0, depth);
            if (!n) n = gen_num(&r, &cx, depth);
            p.kind = P_PRINT;
            p.e = n;
        }
        return p;
    }
    if (focus == A_MIX || (mask & A_MIX && chance(&r, 25))) {
        for (int t = T_INT; t <= T_FLT; t++)
            cx.pool[cx.npool++] = t;
    } else if (focus == A_FMT) {
        cx.pool[cx.npool++] = T_SNG + rint_(&r, 3);
    } else if (focus == A_INT || focus == A_DIV) {
        cx.pool[cx.npool++] = T_INT + rint_(&r, 3);
        if (focus == A_DIV && chance(&r, 30)) cx.pool[cx.npool++] = T_SNG + rint_(&r, 3);
    } else {
        cx.pool[cx.npool++] = rint_(&r, 6);
    }
    p.e = gen_num(&r, &cx, depth);
    int k = rint_(&r, 10);
    if (k < 5)
        p.kind = P_PRINT;
    else if (k < 7 && (mask & (A_STR | A_FMT)))
        p.kind = P_STR;
    else {
        p.kind = P_STORE;
        p.target = rint_(&r, 6);
    }
    return p;
}

/* ---- emission ----------------------------------------------------------- */

typedef struct {
    char *s;
    size_t n, cap;
} Buf;
static void bput(Buf *b, const char *s) {
    size_t l = strlen(s);
    if (b->n + l + 1 > b->cap) {
        b->cap = (b->n + l + 1) * 2;
        b->s = realloc(b->s, b->cap);
        if (!b->s) {
            fprintf(stderr, "difftest: out of memory\n");
            exit(2);
        }
    }
    memcpy(b->s + b->n, s, l + 1);
    b->n += l;
}

static void emit(Buf *b, const Node *n, int used[NVARS]);
static void emit_operand(Buf *b, const Node *c, int parent_prec, int right, int used[NVARS]) {
    int paren = 0;
    if (c->kind == K_UN)
        paren = 1;
    else if (c->kind == K_LIT && c->lit[0] == '-')
        paren = 1;
    else if (c->kind == K_BIN && c->c[0]->isstr && !c->isstr)
        paren = 1; /* qb64pe rejects an unparenthesised string comparison as an operand */
    else if (c->kind == K_BIN)
        paren = right ? opprec[c->op] <= parent_prec : opprec[c->op] < parent_prec;
    if (paren) bput(b, "(");
    emit(b, c, used);
    if (paren) bput(b, ")");
}

static void emit(Buf *b, const Node *n, int used[NVARS]) {
    char name[16];
    switch (n->kind) {
    case K_LIT: bput(b, n->lit); return;
    case K_SLIT:
        bput(b, "\"");
        bput(b, n->lit);
        bput(b, "\"");
        return;
    case K_VAR:
        var_name(n->var, name);
        if (used) used[n->var] = 1;
        bput(b, name);
        return;
    case K_UN:
        bput(b, n->op == O_NOT ? "NOT " : "-");
        emit_operand(b, n->c[0], opprec[n->op], 1, used);
        return;
    case K_BIN:
        emit_operand(b, n->c[0], opprec[n->op], 0, used);
        bput(b, " ");
        bput(b, opname[n->op]);
        bput(b, " ");
        emit_operand(b, n->c[1], opprec[n->op], 1, used);
        return;
    case K_CALL:
        bput(b, funcs[n->op].name);
        bput(b, "(");
        for (int i = 0; i < n->n; i++) {
            if (i) bput(b, ", ");
            emit(b, n->c[i], used);
        }
        bput(b, ")");
        return;
    }
}

static const char scratch[6][4] = {"ri", "rl", "rq", "rs", "rd", "rf"};

static void emit_probe(Buf *b, const Probe *p, const char *label, int used[NVARS]) {
    char line[64];
    if (p->kind == P_STORE) {
        bput(b, scratch[p->target]);
        bput(b, " = ");
        emit(b, p->e, used);
        if (label)
            sprintf(line, ": PRINT \"%s:\"; %s\n", label, scratch[p->target]);
        else
            sprintf(line, "\nPRINT %s\n", scratch[p->target]);
        bput(b, line);
        return;
    }
    if (label)
        sprintf(line, "PRINT \"%s:\"; ", label);
    else
        strcpy(line, "PRINT ");
    bput(b, line);
    if (p->kind == P_STR) bput(b, "STR$(");
    emit(b, p->e, used);
    if (p->kind == P_STR) bput(b, ")");
    bput(b, "\n");
}

static void gen_inits(uint64_t seed) {
    Rng r = rng_for(seed, 0xFFFFFFFFULL);
    for (int v = 0; v < NVARS; v++) {
        int t = var_type(v);
        if (t == T_STR) {
            sprintf(inits[v], "\"%s\"", str_lits[rint_(&r, (int)(sizeof str_lits / sizeof str_lits[0]))]);
        } else if (is_float_t(t)) {
            gen_float_lit(&r, inits[v], 0);
            /* keep SINGLE initial values representable (no overflow to inf) */
            if (t == T_SNG && (strchr(inits[v], 'D') || lit_value(inits[v]) > 1e30 || lit_value(inits[v]) < -1e30))
                strcpy(inits[v], "1.5");
        } else {
            gen_int_lit(&r, inits[v], t, 0);
        }
    }
}

static void emit_header(Buf *b, const char *comment, int mask, int used[NVARS], int all) {
    char line[256];
    bput(b, comment);
    bput(b, "$CONSOLE:ONLY\n");
    for (int v = 0; v < NVARS; v++) {
        if (!all && !used[v]) continue;
        char name[16];
        var_name(v, name);
        sprintf(line, "DIM %s AS %s\n", name, tname[var_type(v)]);
        bput(b, line);
    }
    for (int v = 0; v < NVARS; v++) {
        if (!all && !used[v]) continue;
        char name[16];
        var_name(v, name);
        bput(b, name);
        bput(b, " = ");
        bput(b, inits[v]);
        bput(b, "\n");
    }
    if (mask & A_ONERR) bput(b, "ON ERROR GOTO handler\n");
}

static void emit_footer(Buf *b, int mask) {
    if (mask & A_ONERR) {
        bput(b, "SYSTEM\nhandler:\nPRINT \"error\"; ERR\nRESUME NEXT\n");
    } else {
        bput(b, "SYSTEM\n");
    }
}

static void emit_scratch_dims(Buf *b, const int scr[6]) {
    for (int t = 0; t < 6; t++) {
        if (!scr[t]) continue;
        char line[64];
        sprintf(line, "DIM %s AS %s\n", scratch[t], tname[t]);
        bput(b, line);
    }
}

/* ---- reduction ---------------------------------------------------------- */

/* A path is a comma-separated list of edits "NODE:ACTION", NODE a preorder
 * index (-1 for the probe itself). Actions: cJ replace by child J; z zero;
 * o one; t drop the last mantissa digit; s drop the type suffix; e drop the
 * exponent; n drop a leading minus; v replace a variable by its initial
 * value with the variable's type suffix; P make the probe a plain PRINT. */

static Node **find_slot(Node **root, int target, int *counter) {
    if (*counter == target) return root;
    (*counter)++;
    for (int i = 0; i < (*root)->n; i++) {
        Node **s = find_slot(&(*root)->c[i], target, counter);
        if (s) return s;
    }
    return NULL;
}
static int count_nodes(const Node *n) {
    int c = 1;
    for (int i = 0; i < n->n; i++)
        c += count_nodes(n->c[i]);
    return c;
}

static int lit_edit(char *lit, char action) {
    char buf[80];
    strcpy(buf, lit);
    size_t len = strlen(buf);
    size_t suf = len;
    while (suf > 0 && strchr("!#%&", buf[suf - 1]))
        suf--;
    size_t ex = strcspn(buf, "EeDd");
    if (ex > suf) ex = suf;
    switch (action) {
    case 's':
        if (suf == len) return 0;
        buf[suf] = 0;
        break;
    case 'e':
        if (ex == suf) return 0;
        memmove(buf + ex, buf + suf, len - suf + 1);
        break;
    case 'n':
        if (buf[0] != '-') return 0;
        memmove(buf, buf + 1, len);
        break;
    case 't': {
        size_t last = ex;
        while (last > 0 && !isdigit((unsigned char)buf[last - 1]))
            last--;
        if (last == 0) return 0;
        int ndig = 0;
        for (size_t i = 0; i < ex; i++)
            ndig += isdigit((unsigned char)buf[i]) != 0;
        if (ndig < 2) return 0;
        memmove(buf + last - 1, buf + last, strlen(buf + last) + 1);
        break;
    }
    case 'z': strcpy(buf, "0"); break;
    case 'o': strcpy(buf, "1"); break;
    default: return 0;
    }
    if (!strcmp(buf, lit)) return 0;
    if (!isdigit((unsigned char)buf[0]) && buf[0] != '.' && !(buf[0] == '-' && buf[1])) return 0;
    strcpy(lit, buf);
    return 1;
}

/* Apply one edit; return 0 if it does not apply or breaks a constraint. */
static int apply_edit(Probe *p, int node, const char *action, int mask) {
    if (node < 0) {
        if (strcmp(action, "P") || p->kind == P_PRINT || p->kind == P_SPRINT) return 0;
        p->kind = P_PRINT;
        return 1;
    }
    int counter = 0;
    Node **slot = find_slot(&p->e, node, &counter);
    if (!slot) return 0;
    Node *n = *slot;
    int onerr = (mask & A_ONERR) != 0;
    if (action[0] == 'c') {
        int j = atoi(action + 1);
        if (j >= n->n) return 0;
        Node *ch = n->c[j];
        if (ch->isstr != n->isstr) return 0;
        if (n->role != R_ANY && !(ch->kind == K_LIT && role_ok(n->role, ch->lit, onerr))) return 0;
        if (n->role != R_ANY && ch->kind != K_LIT && !onerr) return 0;
        n->c[j] = NULL;
        ch->role = n->role;
        *slot = ch;
        node_free(n);
        return 1;
    }
    if (action[0] == 'v') {
        if (n->kind != K_VAR) return 0;
        int t = var_type(n->var);
        n->kind = t == T_STR ? K_SLIT : K_LIT;
        if (t == T_STR) {
            size_t l = strlen(inits[n->var]);
            memcpy(n->lit, inits[n->var] + 1, l - 2);
            n->lit[l - 2] = 0;
        } else {
            sprintf(n->lit, "%s%s", inits[n->var], strpbrk(inits[n->var], "EeDd") ? "" : tsuffix[t]);
        }
        return 1;
    }
    if (n->kind != K_LIT) return 0;
    char lit[80];
    strcpy(lit, n->lit);
    if (!lit_edit(lit, action[0])) return 0;
    if (n->role != R_ANY && !role_ok(n->role, lit, onerr)) return 0;
    strcpy(n->lit, lit);
    return 1;
}

static int apply_path(Probe *p, const char *path, int mask) {
    if (!path || !*path) return 1;
    char buf[4096];
    snprintf(buf, sizeof buf, "%s", path);
    for (char *tok = strtok(buf, ","); tok; tok = strtok(NULL, ",")) {
        char *colon = strchr(tok, ':');
        if (!colon) return 0;
        *colon = 0;
        if (!apply_edit(p, atoi(tok), colon + 1, mask)) return 0;
    }
    return 1;
}

static Probe probe_copy(const Probe *p) {
    Probe q = *p;
    q.e = node_copy(p->e);
    return q;
}

/* ---- commands ----------------------------------------------------------- */

static int parse_mask(const char *s) {
    if (isdigit((unsigned char)s[0])) return (int)strtol(s, NULL, 0);
    int m = 0;
    char buf[256];
    snprintf(buf, sizeof buf, "%s", s);
    for (char *tok = strtok(buf, ","); tok; tok = strtok(NULL, ",")) {
        if (!strcmp(tok, "default")) {
            m |= DEFAULT_MASK;
            continue;
        }
        int found = 0;
        for (int i = 0; i < NAREAS; i++)
            if (!strcmp(tok, areas[i].name)) {
                m |= areas[i].bit;
                found = 1;
            }
        if (!found) {
            fprintf(stderr, "difftest: unknown area '%s' (see: difftest areas)\n", tok);
            exit(2);
        }
    }
    return m;
}

static int in_list(const char *list, int v) {
    if (!list) return 0;
    char buf[4096];
    snprintf(buf, sizeof buf, "%s", list);
    for (char *tok = strtok(buf, ","); tok; tok = strtok(NULL, ","))
        if (atoi(tok) == v) return 1;
    return 0;
}

static int cmd_gen(uint64_t seed, int mask, int nprobes, const char *exclude) {
    gen_inits(seed);
    Buf body = {0}, out = {0};
    char comment[160], label[16];
    for (int i = 0; i < nprobes; i++) {
        if (in_list(exclude, i)) continue;
        Probe p = gen_probe(seed, i, mask);
        sprintf(label, "p%d", i);
        emit_probe(&body, &p, label, NULL);
        node_free(p.e);
    }
    sprintf(comment, "' difftest gen %llu -m 0x%x -n %d%s%s\n", (unsigned long long)seed, mask, nprobes,
            exclude ? " -x " : "", exclude ? exclude : "");
    emit_header(&out, comment, mask, NULL, 1);
    int scr[6] = {1, 1, 1, 1, 1, 1};
    emit_scratch_dims(&out, scr);
    bput(&out, body.s ? body.s : "");
    emit_footer(&out, mask);
    fputs(out.s, stdout);
    free(body.s);
    free(out.s);
    return 0;
}

typedef struct {
    size_t len;
    int order;
    char path[4096];
    Probe p;
} Cand;

static int cand_cmp(const void *a, const void *b) {
    const Cand *x = a, *y = b;
    if (x->len != y->len) return x->len < y->len ? -1 : 1;
    return x->order - y->order;
}

static size_t probe_len(const Probe *p) {
    Buf b = {0};
    emit_probe(&b, p, "x", NULL);
    size_t n = b.n;
    free(b.s);
    return n;
}

/* Without -f: a program whose probe c0 is the probe at PATH and c1... are
 * its one-step simplifications, smallest first; "cK PATH" lines go to
 * stderr. With -f: the probe at PATH alone, unlabelled. */
static int cmd_reduce(uint64_t seed, int probe, int mask, const char *path, int final) {
    gen_inits(seed);
    Probe base = gen_probe(seed, probe, mask);
    if (!apply_path(&base, path, mask)) {
        fprintf(stderr, "difftest: path '%s' does not apply\n", path);
        return 2;
    }
    char comment[4300];
    snprintf(comment, sizeof comment, "' difftest reduce %llu %d -m 0x%x -p '%s'\n", (unsigned long long)seed, probe,
             mask, path);
    int used[NVARS] = {0}, scr[6] = {0};
    Buf body = {0}, out = {0};
    if (final) {
        emit_probe(&body, &base, NULL, used);
        if (base.kind == P_STORE) scr[base.target] = 1;
    } else {
        static const char *acts[] = {"c0", "c1", "c2", "z", "o", "t", "s", "e", "n", "v"};
        int nn = count_nodes(base.e), cap = (nn + 1) * 10 + 1, nc = 0;
        Cand *c = calloc((size_t)cap, sizeof *c);
        if (!c) return 2;
        for (int node = -1; node < nn; node++) {
            for (int a = 0; a < 10; a++) {
                if (node < 0 && a > 0) break;
                Probe q = probe_copy(&base);
                if (!apply_edit(&q, node, node < 0 ? "P" : acts[a], mask)) {
                    node_free(q.e);
                    continue;
                }
                snprintf(c[nc].path, sizeof c[nc].path, "%s%s%d:%s", path, *path ? "," : "", node,
                         node < 0 ? "P" : acts[a]);
                c[nc].p = q;
                c[nc].len = probe_len(&q);
                c[nc].order = nc;
                nc++;
            }
        }
        qsort(c, (size_t)nc, sizeof *c, cand_cmp);
        emit_probe(&body, &base, "c0", used);
        if (base.kind == P_STORE) scr[base.target] = 1;
        fprintf(stderr, "c0 %s\n", path);
        for (int i = 0; i < nc; i++) {
            char label[16];
            sprintf(label, "c%d", i + 1);
            emit_probe(&body, &c[i].p, label, used);
            if (c[i].p.kind == P_STORE) scr[c[i].p.target] = 1;
            fprintf(stderr, "%s %s\n", label, c[i].path);
            node_free(c[i].p.e);
        }
        free(c);
    }
    emit_header(&out, comment, mask, used, 0);
    emit_scratch_dims(&out, scr);
    bput(&out, body.s ? body.s : "");
    emit_footer(&out, mask);
    fputs(out.s, stdout);
    node_free(base.e);
    free(body.s);
    free(out.s);
    return 0;
}

/* ---- comparison --------------------------------------------------------- */

typedef struct {
    char label[32];
    Buf text;
} Rec;

static int label_of(const char *line, char *label) {
    if (line[0] != 'p' && line[0] != 'c') return 0;
    size_t i = 1;
    while (isdigit((unsigned char)line[i]))
        i++;
    if (i == 1 || line[i] != ':' || i >= 31) return 0;
    memcpy(label, line, i);
    label[i] = 0;
    return 1;
}

static Rec *read_recs(const char *path, int *nrec) {
    FILE *f = fopen(path, "rb");
    if (!f) {
        fprintf(stderr, "difftest: cannot open %s\n", path);
        exit(2);
    }
    int cap = 64, n = 0;
    Rec *r = calloc((size_t)cap, sizeof *r);
    strcpy(r[0].label, "head");
    n = 1;
    char line[8192];
    while (fgets(line, sizeof line, f)) {
        char label[32];
        if (label_of(line, label)) {
            if (n == cap) {
                cap *= 2;
                r = realloc(r, (size_t)cap * sizeof *r);
            }
            memset(&r[n], 0, sizeof r[n]);
            strcpy(r[n].label, label);
            n++;
        }
        bput(&r[n - 1].text, line);
    }
    fclose(f);
    *nrec = n;
    return r;
}

static int cmd_cmp(const char *a, const char *b) {
    int na, nb, ndiff = 0;
    Rec *ra = read_recs(a, &na), *rb = read_recs(b, &nb);
    for (int i = 0; i < na; i++) {
        const char *ta = ra[i].text.s ? ra[i].text.s : "";
        int found = 0;
        for (int j = 0; j < nb; j++) {
            if (strcmp(ra[i].label, rb[j].label)) continue;
            found = 1;
            if (strcmp(ta, rb[j].text.s ? rb[j].text.s : "")) {
                printf("%s\n", ra[i].label);
                ndiff++;
            }
            break;
        }
        if (!found && (strcmp(ra[i].label, "head") || *ta)) {
            printf("%s\n", ra[i].label);
            ndiff++;
        }
    }
    for (int j = 0; j < nb; j++) {
        int found = 0;
        for (int i = 0; i < na && !found; i++)
            found = !strcmp(ra[i].label, rb[j].label);
        if (!found) {
            printf("%s\n", rb[j].label);
            ndiff++;
        }
    }
    for (int i = 0; i < na; i++)
        free(ra[i].text.s);
    for (int j = 0; j < nb; j++)
        free(rb[j].text.s);
    free(ra);
    free(rb);
    return ndiff ? 1 : 0;
}

static void usage(void) {
    fprintf(stderr,
            "usage: difftest gen SEED [-m MASK] [-n PROBES] [-x P,P,...]\n"
            "       difftest reduce SEED PROBE [-m MASK] [-p PATH] [-f]\n"
            "       difftest cmp EXPECTED ACTUAL\n"
            "       difftest areas\n"
            "MASK is a number or a comma-separated list of area names (default: 'default').\n");
    exit(2);
}

int main(int argc, char **argv) {
    if (argc < 2) usage();
    const char *cmd = argv[1];
    if (!strcmp(cmd, "areas")) {
        for (int i = 0; i < NAREAS; i++)
            printf("%-7s 0x%03x %s %s\n", areas[i].name, areas[i].bit,
                   (DEFAULT_MASK & areas[i].bit) ? "on " : "off", areas[i].what);
        return 0;
    }
    if (!strcmp(cmd, "cmp")) {
        if (argc != 4) usage();
        return cmd_cmp(argv[2], argv[3]);
    }
    int pos = strcmp(cmd, "gen") ? 2 : 1;
    if (strcmp(cmd, "gen") && strcmp(cmd, "reduce")) usage();
    if (argc < 2 + pos) usage();
    uint64_t seed = strtoull(argv[2], NULL, 10);
    int probe = pos == 2 ? atoi(argv[3]) : 0;
    int mask = DEFAULT_MASK, nprobes = 200, final = 0;
    const char *exclude = NULL, *path = "";
    for (int i = 2 + pos; i < argc; i++) {
        if (!strcmp(argv[i], "-f")) {
            final = 1;
            continue;
        }
        if (i + 1 >= argc) usage();
        if (!strcmp(argv[i], "-m")) mask = parse_mask(argv[++i]);
        else if (!strcmp(argv[i], "-n")) nprobes = atoi(argv[++i]);
        else if (!strcmp(argv[i], "-x")) exclude = argv[++i];
        else if (!strcmp(argv[i], "-p")) path = argv[++i];
        else usage();
    }
    if (pos == 1) return cmd_gen(seed, mask, nprobes, exclude);
    return cmd_reduce(seed, probe, mask, path, final);
}
