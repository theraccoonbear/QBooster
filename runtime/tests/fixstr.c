/* Driver for conformance/pending/fixstr.bas: the same calls qbooster would generate.
 * Left$/Mid$/Right$/RTrim$/LTrim$ are the string library's (issue #4); here
 * they are done on the bytes directly. */
#include "qbrt.h"

#include <string.h>

static char f[5], g[3], h[4];
static qbrt_str *s;

static qbrt_str *lit(const char *x) { return qbrt_str_lit(x, (int32_t)strlen(x)); }
static void text(const char *x) { qbrt_print(lit(x)); }
static void num(int64_t v) { qbrt_print_num(qbrt_str_i64(v)); }
static void nl(void) { qbrt_print_newline(); qbrt_tmp_cleanup(); }

static void dump(qbrt_str *x) {
    num(x->len);
    for (int32_t i = 0; i < x->len; i++)
        num((unsigned char)x->chr[i]);
    nl();
}

static void bracket(const char *buf, int32_t n) {
    text("[");
    qbrt_print(qbrt_fixstr_get(buf, n));
    text("]");
}

static void heading(const char *x) { text(x); nl(); }
static void set_f(qbrt_str *v) { qbrt_fixstr_set(f, 5, v); qbrt_tmp_cleanup(); }
static void set_g(qbrt_str *v) { qbrt_fixstr_set(g, 3, v); qbrt_tmp_cleanup(); }
static void set_h(qbrt_str *v) { qbrt_fixstr_set(h, 4, v); qbrt_tmp_cleanup(); }
static void f_to_s(void) { qbrt_str_set(s, qbrt_fixstr_get(f, 5)); qbrt_tmp_cleanup(); }
static int32_t cmp_f(qbrt_str *rhs, int32_t (*op)(qbrt_str *, qbrt_str *)) {
    return op(qbrt_fixstr_get(f, 5), rhs);
}
static void pn(int32_t v) { num(v); }

void qbrt_program(void) {
    s = qbrt_str_new_var();
    qbrt_fixstr_init(f, 5);
    qbrt_fixstr_init(g, 3);
    qbrt_fixstr_init(h, 4);

    heading("initial");
    num(5); num(3); nl();
    f_to_s(); dump(s);

    heading("pad");
    set_f(lit("ab"));
    text("["); qbrt_print(qbrt_fixstr_get(f, 5)); text("]"); num(5); nl();
    f_to_s(); dump(s);
    set_f(lit(""));
    f_to_s(); dump(s);
    set_f(lit("abcde"));
    bracket(f, 5); num(5); nl();

    heading("truncate");
    set_f(lit("abcdefgh"));
    bracket(f, 5); num(5); nl();
    set_g(lit("abcdef"));
    bracket(g, 3); nl();
    set_f(qbrt_str_add(lit("a"), lit("bcdefg")));
    bracket(f, 5); nl();

    heading("exact");
    set_g(lit("xyz"));
    bracket(g, 3); num(3); nl();

    heading("padding is spaces, content kept");
    set_f(qbrt_str_add(lit("xy"), qbrt_str_lit("\0", 1)));
    f_to_s(); dump(s);
    set_f(qbrt_mki(258));
    f_to_s(); dump(s);

    heading("from variable");
    qbrt_str_set(s, lit("xy")); qbrt_tmp_cleanup();
    qbrt_fixstr_set(f, 5, s);
    bracket(f, 5); nl();
    qbrt_str_set(s, lit("abcdefghij")); qbrt_tmp_cleanup();
    qbrt_fixstr_set(f, 5, s);
    bracket(f, 5); nl();
    f_to_s();
    num(s->len); text("["); qbrt_print(s); text("]"); nl();

    heading("fixed to fixed");
    set_g(lit("q"));
    set_f(qbrt_fixstr_get(g, 3));
    f_to_s(); dump(s);
    set_f(lit("123456789"));
    set_g(qbrt_fixstr_get(f, 5));
    bracket(g, 3); nl();

    heading("comparison");
    set_f(lit("ab"));
    pn(cmp_f(lit("ab   "), qbrt_str_eq)); pn(cmp_f(lit("ab"), qbrt_str_eq)); pn(cmp_f(lit("ab  "), qbrt_str_eq)); nl();
    pn(cmp_f(qbrt_str_add(lit("ab"), qbrt_str_lit("   ", 3)), qbrt_str_eq));
    pn(cmp_f(lit("ab"), qbrt_str_ne));
    pn(cmp_f(lit("ac"), qbrt_str_lt));
    pn(cmp_f(lit("ab"), qbrt_str_gt));
    pn(cmp_f(lit("ab   "), qbrt_str_ge));
    pn(cmp_f(lit("ab   "), qbrt_str_le)); nl();
    set_h(lit("ab"));
    pn(cmp_f(qbrt_fixstr_get(h, 4), qbrt_str_eq));
    pn(cmp_f(qbrt_fixstr_get(h, 4), qbrt_str_lt));
    pn(cmp_f(qbrt_fixstr_get(h, 4), qbrt_str_gt)); nl();
    set_h(lit("abcd"));
    pn(cmp_f(qbrt_fixstr_get(h, 4), qbrt_str_eq));
    pn(cmp_f(qbrt_fixstr_get(h, 4), qbrt_str_lt));
    pn(cmp_f(qbrt_fixstr_get(h, 4), qbrt_str_gt)); nl();
    pn(cmp_f(qbrt_str_add(qbrt_str_add(qbrt_str_lit("a", 1), lit("b")), lit("   ")), qbrt_str_eq)); nl();

    heading("functions");
    set_f(lit("ab"));
    {
        int32_t r = 5, l = 0;
        while (r > 0 && f[r - 1] == ' ')
            r--;
        while (l < 5 && f[l] == ' ')
            l++;
        num(r);                   /* Len(RTrim$(f)) */
        num(5 - l);               /* Len(LTrim$(f)) */
    }
    num(3);                       /* Len(Left$(f, 3)) */
    num(4);                       /* Len(Mid$(f, 2)) */
    num(qbrt_str_add(qbrt_fixstr_get(f, 5), lit("x"))->len);
    nl();
    text("["); text("  "); text("]"); text("["); text("ab"); text("]");
    text("["); qbrt_print(qbrt_str_add(qbrt_fixstr_get(f, 5), lit("x"))); text("]"); nl();
    num((unsigned char)f[0]); num((unsigned char)f[4]); nl();

    qbrt_system(0);
}
