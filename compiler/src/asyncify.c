/* The ASYNCIFY_ONLY list of a translated program (docs/adr/1064-*.md).
 *
 * Under Asyncify only the listed functions can be unwound and rewound, so the
 * list must hold every function that can be on the program's stack when it
 * yields, and nothing else needs instrumenting. That is: the runtime's entry
 * into the program and the runtime functions on the way to the yield, the
 * runtime functions generated code calls that can yield, and the program's
 * own functions that call any of those, directly or through each other (QB
 * has no function pointers). One indirect call is added: with an ON ERROR
 * handler, qbrt_check re-enters the module code (the error entry) under any
 * procedure, so when the module code can yield, qbrt_check and every caller
 * of it can too.
 *
 * The program's call graph is read back from the C emit_program wrote: a
 * definition starts at column 0 and ends at a "}" line, and a call is a name
 * followed by "(" in its body outside literals and comments. */
#include "asyncify.h"
#include "names.h"
#include "util.h"

#include <ctype.h>
#include <stdlib.h>
#include <string.h>

/* Runtime functions generated code calls that can reach the yield, each with
 * the runtime functions between it and the yield. Kept in step with the
 * runtime by scripts/asyncify-check.sh (Binaryen's analysis of the runtime). */
typedef struct {
    const char *api;
    const char *path[10];
} RtYield;

static const RtYield rt_yields[] = {
    {RT("display"), {RT("yield")}},
    {RT("timer"), {RT("yield")}},
    {RT("sndrawlen"), {RT("yield")}},
    {RT("exit_get"), {RT("yield")}},
    {RT("lib_curl_multi_perform"), {RT("yield")}},
    {RT("watchdog"), {RT("yield")}},
    {RT("delay"), {RT("wait_ns"), RT("yield")}},
    {RT("limit"), {RT("wait_ns"), RT("yield")}},
    {RT("play"), {"resume_voices", "psg_play", "psg_get", RT("timer"), "psg_await", RT("delay"), RT("wait_ns"), RT("yield")}},
    {RT("play_func"), {"psg_get", RT("timer"), RT("yield")}},
    {RT("wave"), {"psg_get", RT("timer"), RT("yield")}},
    {RT("sound"), {"resume_voices", "psg_get", RT("timer"), "psg_sound", "psg_await", RT("delay"), RT("wait_ns"), RT("yield")}},
    {RT("sleep"), {RT("wait_ns"), RT("sleep_break_clear"), RT("sleep_break"), RT("input_pump"), RT("yield")}},
    {RT("end"), {RT("wait_input"), RT("inkey"), RT("input_pump"), RT("wait_ns"), RT("yield")}},
    {RT("console_input"), {RT("wait_input"), RT("gfx_input_end"), RT("gfx_autodisplay_off"), RT("inkey"), RT("input_pump"), RT("wait_ns"), RT("yield")}},
    {RT("shell"), {"shell_run", RT("wait_ns"), RT("yield")}},
    {RT("shell_hidden"), {"shell_run", RT("wait_ns"), RT("yield")}},
    {RT("shell_func"), {"shell_run", RT("wait_ns"), RT("yield")}},
    {RT("shellhide_func"), {"shell_run", RT("wait_ns"), RT("yield")}},
    {RT("keydown"), {RT("input_pump"), RT("yield")}},
    {RT("keyhit"), {RT("input_pump"), RT("yield")}},
    {RT("inkey"), {RT("input_pump"), RT("yield")}},
    {RT("input_keys"), {RT("inkey"), RT("input_pump"), RT("wait_ns"), RT("yield")}},
    {RT("keyclear"), {RT("input_pump"), RT("yield")}},
    {RT("mouseinput"), {RT("input_pump"), RT("yield")}},
    {RT("mousebutton"), {RT("input_pump"), RT("yield")}},
    {RT("mousewheel"), {RT("input_pump"), RT("yield")}},
    {RT("mousex"), {RT("mouse_pos"), RT("input_pump"), RT("yield")}},
    {RT("mousey"), {RT("mouse_pos"), RT("input_pump"), RT("yield")}},
    {RT("resize_get"), {RT("input_pump"), RT("yield")}},
    {RT("resizewidth"), {RT("input_pump"), RT("yield")}},
    {RT("resizeheight"), {RT("input_pump"), RT("yield")}},
    {RT("scaledwidth"), {RT("input_pump"), RT("yield")}},
    {RT("scaledheight"), {RT("input_pump"), RT("yield")}},
    {RT("device"), {"devices_init", RT("input_pump"), RT("yield")}},
    {RT("deviceinput"), {"devices_init", RT("input_pump"), RT("yield")}},
    {RT("devices"), {"devices_init", RT("input_pump"), RT("yield")}},
    {RT("lastaxis"), {"devices_init", RT("input_pump"), RT("yield")}},
    {RT("lastbutton"), {"devices_init", RT("input_pump"), RT("yield")}},
    {RT("lastwheel"), {"devices_init", RT("input_pump"), RT("yield")}},
    {RT("messagebox"), {"box", RT("wait_ns"), RT("yield")}},
    {RT("messagebox_get"), {"box", RT("wait_ns"), RT("yield")}},
    {RT("notifypopup"), {RT("wait_ns"), RT("yield")}},
    {RT("inputbox"), {RT("wait_ns"), RT("yield")}},
    {RT("openfiledialog"), {"file_dialog", RT("wait_ns"), RT("yield")}},
    {RT("savefiledialog"), {"file_dialog", RT("wait_ns"), RT("yield")}},
    {RT("selectfolderdialog"), {RT("wait_ns"), RT("yield")}},
    {RT("colorchooserdialog"), {RT("wait_ns"), RT("yield")}},
};

/* On the program's stack in every program: the entry the JS half calls
 * (runtime/backends/emscripten/ctx.c), program_entry in qbrt_host.c (through
 * a pointer), and the implicit END after the program. */
static const char *const rt_base[] = {
    RT("em_program"), "program_entry", RT("end"), RT("wait_input"), RT("inkey"), RT("input_pump"), RT("wait_ns"), RT("yield"),
};

#define RT_CHECK RT("check")
#define RT_SET_ERROR_ENTRY RT("set_error_entry")

typedef struct {
    char *name;
    char **calls;
    int ncalls, cap;
    int yields;
} Func;

static Func *funcs;
static int nfuncs, capfuncs;

static Func *find_func(const char *name) {
    for (int i = 0; i < nfuncs; i++)
        if (!strcmp(funcs[i].name, name))
            return &funcs[i];
    return NULL;
}

static void add_call(Func *f, const char *s, size_t n) {
    for (int i = 0; i < f->ncalls; i++)
        if (strlen(f->calls[i]) == n && !strncmp(f->calls[i], s, n))
            return;
    if (f->ncalls == f->cap) {
        f->cap = f->cap ? f->cap * 2 : 8;
        f->calls = xrealloc(f->calls, (size_t)f->cap * sizeof *f->calls);
    }
    f->calls[f->ncalls++] = xstrndup(s, n);
}

static int is_ident_start(int c) {
    return isalpha(c) || c == '_';
}

static int is_ident(int c) {
    return isalnum(c) || c == '_';
}

/* A definition line: at column 0, a name followed by "(", ending in "{",
 * and no "=" before the "(" (which would make it an initialised object). */
static char *definition_name(const char *line, size_t len) {
    size_t end = len;
    while (end > 0 && (line[end - 1] == ' ' || line[end - 1] == '\r'))
        end--;
    if (!end || line[end - 1] != '{' || !is_ident_start((unsigned char)line[0]))
        return NULL;
    const char *paren = memchr(line, '(', end);
    if (!paren || memchr(line, '=', (size_t)(paren - line)))
        return NULL;
    const char *e = paren;
    while (e > line && e[-1] == ' ')
        e--;
    const char *b = e;
    while (b > line && is_ident((unsigned char)b[-1]))
        b--;
    return b < e ? xstrndup(b, (size_t)(e - b)) : NULL;
}

/* Record the calls in one line of a body; comment carries a block comment
 * across lines. Returns the error entry if the line sets one. */
static void scan_body_line(Func *f, const char *s, size_t n, int *comment, char **error_entry) {
    size_t i = 0;
    while (i < n) {
        if (*comment) {
            if (s[i] == '*' && i + 1 < n && s[i + 1] == '/') {
                *comment = 0;
                i += 2;
            } else {
                i++;
            }
        } else if (s[i] == '/' && i + 1 < n && s[i + 1] == '*') {
            *comment = 1;
            i += 2;
        } else if (s[i] == '/' && i + 1 < n && s[i + 1] == '/') {
            return;
        } else if (s[i] == '"' || s[i] == '\'') {
            char q = s[i++];
            while (i < n && s[i] != q)
                i += s[i] == '\\' ? 2 : 1;
            i++;
        } else if (is_ident_start((unsigned char)s[i]) && (i == 0 || !is_ident((unsigned char)s[i - 1]))) {
            size_t b = i;
            while (i < n && is_ident((unsigned char)s[i]))
                i++;
            size_t j = i;
            while (j < n && s[j] == ' ')
                j++;
            if (j < n && s[j] == '(') {
                add_call(f, s + b, i - b);
                if (i - b == strlen(RT_SET_ERROR_ENTRY) && !strncmp(s + b, RT_SET_ERROR_ENTRY, i - b)) {
                    size_t a = j + 1, e;
                    while (a < n && s[a] == ' ')
                        a++;
                    for (e = a; e < n && is_ident((unsigned char)s[e]); e++)
                        ;
                    if (e > a) {
                        free(*error_entry);
                        *error_entry = xstrndup(s + a, e - a);
                    }
                }
            }
        } else {
            i++;
        }
    }
}

static const RtYield *rt_yield(const char *name) {
    for (size_t i = 0; i < sizeof rt_yields / sizeof rt_yields[0]; i++)
        if (!strcmp(rt_yields[i].api, name))
            return &rt_yields[i];
    return NULL;
}

/* A call to name can reach the yield. */
static int call_yields(const char *name, int check_yields) {
    Func *g = find_func(name);
    if (g)
        return g->yields;
    if (check_yields && !strcmp(name, RT_CHECK))
        return 1;
    return rt_yield(name) != NULL;
}

typedef struct {
    const char **names;
    int n, cap;
} NameSet;

static void ns_add(NameSet *s, const char *name) {
    for (int i = 0; i < s->n; i++)
        if (!strcmp(s->names[i], name))
            return;
    if (s->n == s->cap) {
        s->cap = s->cap ? s->cap * 2 : 32;
        s->names = xrealloc(s->names, (size_t)s->cap * sizeof *s->names);
    }
    s->names[s->n++] = name;
}

static int cmp_name(const void *a, const void *b) {
    return strcmp(*(const char *const *)a, *(const char *const *)b);
}

static void ns_write(NameSet *s, FILE *out) {
    qsort(s->names, (size_t)s->n, sizeof *s->names, cmp_name);
    for (int i = 0; i < s->n; i++)
        fprintf(out, "%s\n", s->names[i]);
}

static void add_rt(NameSet *s, const RtYield *y) {
    ns_add(s, y->api);
    for (size_t k = 0; k < sizeof y->path / sizeof y->path[0] && y->path[k]; k++)
        ns_add(s, y->path[k]);
}

void asyncify_write_list(const char *text, size_t len, FILE *out) {
    size_t pos = 0;
    char *error_entry = NULL;
    Func *cur = NULL;
    int comment = 0;
    while (pos < len) {
        const char *line = text + pos;
        const char *nl = memchr(line, '\n', len - pos);
        size_t n = nl ? (size_t)(nl - line) : len - pos;
        pos += n + (nl ? 1 : 0);
        if (!cur) {
            char *name = definition_name(line, n);
            if (name) {
                if (nfuncs == capfuncs) {
                    capfuncs = capfuncs ? capfuncs * 2 : 64;
                    funcs = xrealloc(funcs, (size_t)capfuncs * sizeof *funcs);
                }
                memset(&funcs[nfuncs], 0, sizeof funcs[nfuncs]);
                funcs[nfuncs].name = name;
                cur = &funcs[nfuncs++];
                comment = 0;
            }
        } else if (n >= 1 && line[0] == '}' && (n == 1 || line[1] == '\r')) {
            cur = NULL;
        } else {
            scan_body_line(cur, line, n, &comment, &error_entry);
        }
    }
    /* the fixed point: a function yields if it calls one that does; once the
     * error entry yields, qbrt_check does too */
    int check_yields = 0, changed = 1;
    while (changed) {
        changed = 0;
        for (int i = 0; i < nfuncs; i++) {
            if (funcs[i].yields)
                continue;
            for (int k = 0; k < funcs[i].ncalls; k++) {
                if (call_yields(funcs[i].calls[k], check_yields)) {
                    funcs[i].yields = changed = 1;
                    break;
                }
            }
        }
        if (!check_yields && error_entry) {
            Func *e = find_func(error_entry);
            if (e && e->yields)
                check_yields = changed = 1;
        }
    }
    NameSet s = {0};
    for (size_t i = 0; i < sizeof rt_base / sizeof rt_base[0]; i++)
        ns_add(&s, rt_base[i]);
    for (int i = 0; i < nfuncs; i++) {
        if (!funcs[i].yields)
            continue;
        ns_add(&s, funcs[i].name);
        for (int k = 0; k < funcs[i].ncalls; k++) {
            const RtYield *y = rt_yield(funcs[i].calls[k]);
            if (y && !find_func(y->api))
                add_rt(&s, y);
            else if (check_yields && !strcmp(funcs[i].calls[k], RT_CHECK))
                ns_add(&s, RT_CHECK);
        }
    }
    ns_write(&s, out);
    free(s.names);
    free(error_entry);
}

void asyncify_write_runtime(FILE *out) {
    NameSet s = {0};
    for (size_t i = 0; i < sizeof rt_base / sizeof rt_base[0]; i++)
        ns_add(&s, rt_base[i]);
    for (size_t i = 0; i < sizeof rt_yields / sizeof rt_yields[0]; i++)
        add_rt(&s, &rt_yields[i]);
    ns_write(&s, out);
    free(s.names);
}
