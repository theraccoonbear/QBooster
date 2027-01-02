/*
 * _MESSAGEBOX, _INPUTBOX$, _OPENFILEDIALOG$, _SAVEFILEDIALOG$,
 * _SELECTFOLDERDIALOG$, _COLORCHOOSERDIALOG and _NOTIFYPOPUP
 * (docs/adr/1710-*.md).
 *
 * The backend shows the dialog and gives the answer; what an argument means
 * and which answers count follow qb64pe 4.5.0 (gui.cpp and its
 * tinyfiledialogs). A dialog that is cancelled, or that cannot be shown, gives
 * 0 or "". The program waits in qbrt_wait_ns, so its window goes on and a
 * host-driven program yields.
 */
#include "../platform.h"
#include "qbrt.h"

#include <ctype.h>
#include <stdlib.h>
#include <string.h>

#define POLL_NS 9000000u

static const qbrt_dialog blank = {0, "", "", "", 0, NULL, 0, "", 0, 0, 0, 0, 0};

static qbrt_dialog_answer dialog_ask(const qbrt_dialog *d) {
    qbrt_dialog_answer a = {0, 0, NULL};
    if (qbrt_plat_dialog_start(d))
        while (!qbrt_plat_dialog_poll(&a))
            qbrt_wait_ns(POLL_NS);
    return a;
}

static void *need(void *p) {
    if (!p)
        abort();
    return p;
}

/* An argument as libqb passes it on: a C string, so cut at its first NUL. */
static char *arg_text(const qbrt_str *s) {
    char *t = need(malloc((size_t)s->len + 1));
    if (s->len)
        memcpy(t, s->chr, (size_t)s->len);
    t[s->len] = 0;
    return t;
}

static int arg_is(const char *arg, const char *word) {
    for (; *arg && tolower((unsigned char)*arg) == *word; arg++, word++)
        ;
    return !*arg && !*word;
}

static int icon_of(const char *arg) {
    return arg_is(arg, "warning") ? QBRT_ICON_WARNING : arg_is(arg, "error") ? QBRT_ICON_ERROR : arg_is(arg, "question") ? QBRT_ICON_QUESTION : QBRT_ICON_INFO;
}

static int32_t box(qbrt_str *title, qbrt_str *text, const char *type, qbrt_str *icon, int button) {
    qbrt_dialog d = blank;
    char *t = arg_text(title), *m = arg_text(text), *i = arg_text(icon);
    int32_t r;
    d.kind = QBRT_DIALOG_MESSAGE;
    d.title = t;
    d.text = m;
    d.icon = icon_of(i);
    d.buttons = arg_is(type, "okcancel")      ? QBRT_BUTTONS_OKCANCEL
                : arg_is(type, "yesno")       ? QBRT_BUTTONS_YESNO
                : arg_is(type, "yesnocancel") ? QBRT_BUTTONS_YESNOCANCEL
                                              : QBRT_BUTTONS_OK;
    d.button = button;
    r = dialog_ask(&d).button;
    free(t);
    free(m);
    free(i);
    return r;
}

/* _MESSAGEBOX [title$][, message$][, icon$] */
void qbrt_messagebox(qbrt_str *title, qbrt_str *text, qbrt_str *icon, int32_t passed) {
    (void)passed;
    box(title, text, "ok", icon, 1);
}

/* passed: 16 = button */
int32_t qbrt_messagebox_get(qbrt_str *title, qbrt_str *text, qbrt_str *type, qbrt_str *icon, int32_t button, int32_t passed) {
    char *ty = arg_text(type);
    int32_t r = box(title, text, ty, icon, passed & 16 ? button : 1);
    free(ty);
    return r;
}

void qbrt_notifypopup(qbrt_str *title, qbrt_str *text, qbrt_str *icon, int32_t passed) {
    qbrt_dialog d = blank;
    char *t = arg_text(title), *m = arg_text(text), *i = arg_text(icon);
    (void)passed;
    d.kind = QBRT_DIALOG_NOTIFY;
    d.title = t;
    d.text = m;
    d.icon = icon_of(i);
    free(dialog_ask(&d).text);
    free(t);
    free(m);
    free(i);
}

static qbrt_str *result(char *text) {
    qbrt_str *r = qbrt_str_lit(text ? text : "", text ? (int32_t)strlen(text) : 0);
    free(text);
    return r;
}

/* passed: 4 = initial, which asks for a password when it is "" */
qbrt_str *qbrt_inputbox(qbrt_str *title, qbrt_str *text, qbrt_str *initial, int32_t passed) {
    qbrt_dialog d = blank;
    char *t = arg_text(title), *m = arg_text(text), *v = arg_text(initial), *got;
    d.kind = QBRT_DIALOG_INPUT;
    d.title = t;
    d.text = m;
    d.initial = v;
    d.password = (passed & 4) && !initial->len;
    got = dialog_ask(&d).text;
    free(t);
    free(m);
    free(v);
    return result(got);
}

/* tinyfiledialogs' fileExists: fopen() can read it, which a directory passes too. */
static int can_open(const char *path) {
    int kind = *path ? qbrt_plat_path_kind(path) : 0, h;
    if (kind != 1)
        return kind != 0;
    h = qbrt_plat_file_open(path, QBRT_FILE_READ);
    if (h < 0)
        return 0;
    qbrt_plat_file_close(h);
    return 1;
}

static int is_dir(const char *path) {
    void *dir = *path ? qbrt_plat_dir_open(path) : NULL;
    if (!dir)
        return 0;
    qbrt_plat_dir_close(dir);
    return 1;
}

/* Several names are separated by |; the ones that cannot be opened are dropped.
 * When that is all of them what is before the last | stays, back to the | before
 * it, so "" for |a and a||b: measured from qb64pe with two, three and four names
 * and with an empty one at each place ("several, ..." in
 * conformance/dialog-tools/answers.bas). */
static void keep_readable(char *names) {
    char *out = names, *p = names, *before_last = names;
    while (p) {
        char *bar = strchr(p, '|'), *next = bar ? bar + 1 : NULL;
        if (bar) {
            *bar = 0;
            before_last = p;
        }
        if (can_open(p)) {
            size_t n = strlen(p);
            if (out != names)
                *out++ = '|';
            memmove(out, p, n);
            out += n;
        }
        p = next;
    }
    if (out != names)
        *out = 0;
    else
        memmove(names, before_last, strlen(before_last) + 1);
}

/* A name to save under: in a directory that exists, with none of the
 * characters tinyfiledialogs' filenameValid refuses. */
static int can_save(char *path) {
    char *cut = strrchr(path, '/'), *name = path;
    int ok = 1;
    if (!cut)
        cut = strrchr(path, '\\');
    if (cut) {
        char c = *cut;
        *cut = 0;
        ok = !*path || is_dir(path);
        *cut = c;
        name = cut + 1;
    }
    return ok && *name && !strpbrk(name, "\\/:*?\"<>|");
}

/* The patterns are separated by |, empty ones left out (gui_tokenize). */
static qbrt_str *file_dialog(int kind, qbrt_str *title, qbrt_str *path, qbrt_str *patterns, qbrt_str *name, int multiple) {
    qbrt_dialog d = blank;
    char *t = arg_text(title), *v = arg_text(path), *pat = arg_text(patterns), *nm = arg_text(name), *p = pat, *got;
    const char **list = need(malloc(((size_t)patterns->len / 2 + 1) * sizeof *list));
    while (*p) {
        size_t n = strcspn(p, "|");
        char end = p[n];
        if (n)
            list[d.n_patterns++] = p;
        p[n] = 0;
        p += n + (end != 0);
    }
    d.kind = kind;
    d.title = t;
    d.initial = v;
    d.patterns = list;
    d.filter_name = nm;
    d.multiple = multiple;
    got = dialog_ask(&d).text;
    if (got && multiple && strchr(got, '|'))
        keep_readable(got);
    else if (got && !(kind == QBRT_DIALOG_OPEN ? can_open(got) : can_save(got)))
        *got = 0;
    free(t);
    free(v);
    free(pat);
    free(nm);
    free(list);
    return result(got);
}

/* passed: 16 = multiple */
qbrt_str *qbrt_openfiledialog(qbrt_str *title, qbrt_str *path, qbrt_str *patterns, qbrt_str *name, int32_t multiple, int32_t passed) {
    (void)passed;
    return file_dialog(QBRT_DIALOG_OPEN, title, path, patterns, name, multiple != 0);
}

qbrt_str *qbrt_savefiledialog(qbrt_str *title, qbrt_str *path, qbrt_str *patterns, qbrt_str *name, int32_t passed) {
    (void)passed;
    return file_dialog(QBRT_DIALOG_SAVE, title, path, patterns, name, 0);
}

qbrt_str *qbrt_selectfolderdialog(qbrt_str *title, qbrt_str *path, int32_t passed) {
    qbrt_dialog d = blank;
    char *t = arg_text(title), *v = arg_text(path), *got;
    (void)passed;
    d.kind = QBRT_DIALOG_FOLDER;
    d.title = t;
    d.initial = v;
    got = dialog_ask(&d).text;
    if (got && !is_dir(got))
        *got = 0;
    free(t);
    free(v);
    return result(got);
}

uint32_t qbrt_colorchooserdialog(qbrt_str *title, int64_t colour, int32_t passed) {
    qbrt_dialog d = blank;
    char *t = arg_text(title);
    qbrt_dialog_answer a;
    (void)passed;
    d.kind = QBRT_DIALOG_COLOUR;
    d.title = t;
    d.colour = (uint32_t)colour & 0xFFFFFFu;
    a = dialog_ask(&d);
    free(t);
    return a.colour;
}
