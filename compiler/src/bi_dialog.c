/* The dialogs: _MESSAGEBOX (statement and function), _NOTIFYPOPUP,
 * _INPUTBOX$, _OPENFILEDIALOG$, _SAVEFILEDIALOG$, _SELECTFOLDERDIALOG$ and
 * _COLORCHOOSERDIALOG (docs/adr/1710-*.md). Every argument is optional and one
 * in the middle can be left out, so the arguments are matched by position. The
 * messages are qb64pe's (conformance/errors/dialog_*). */
#include "ext.h"
#include "names.h"
#include "util.h"

#include <string.h>

static const char *nth(int k) {
    static const char *const names[] = {"1st", "2nd", "3rd", "4th", "5th"};
    return names[k];
}

/* args to one entry per parameter; returns the mask of the ones given */
static int match_args(Sema *s, Expr ***pargs, int *pn, const char *kinds, const char *what, int line) {
    int max = kinds_max(kinds), passed = 0;
    Expr **out = xcalloc((size_t)max, sizeof *out);
    for (int k = 0; k < max && k < *pn; k++) {
        Expr *a = (*pargs)[k];
        if (!a)
            continue;
        sx_expr(s, a);
        if (kinds[k] == 's' && a->qt != QT_STRING)
            fatal_at(line, "%s %s argument requires a string", nth(k), what);
        if (kinds[k] != 's' && a->qt == QT_UDT)
            fatal_at(line, "User defined types in expressions are invalid");
        if (kinds[k] != 's' && a->qt == QT_STRING)
            fatal_at(line, "%s %s argument requires a number", nth(k), what);
        passed |= 1 << k;
        out[k] = a;
    }
    *pargs = out;
    *pn = max;
    return passed;
}

static const char *function_syntax(const char *name) {
    static const char *const refs[] = {
        "_MESSAGEBOX&([title$][, message$][, dialogType$][, iconType$][, defaultButton&])",
        "_INPUTBOX$([title$][, message$][, defaultInput$])",
        "_OPENFILEDIALOG$([title$][, defaultPathAndFile$][, filterPatterns$][, singleFilterDescription$][, allowMultipleSelects&])",
        "_SAVEFILEDIALOG$([title$][, defaultPathAndFile$][, filterPatterns$][, singleFilterDescription$])",
        "_SELECTFOLDERDIALOG$([title$][, defaultPath$])",
        "_COLORCHOOSERDIALOG&([title$][, defaultRGB&])",
    };
    for (size_t i = 0; i < sizeof refs / sizeof *refs; i++)
        if (!strncmp(refs[i], name, strlen(name)))
            return refs[i];
    return name;
}

static void type_dialog(Sema *s, Expr *e) {
    if (e->nargs > kinds_max(e->bi->args))
        fatal_at(e->line, "Incorrect number of arguments - Reference: %s", function_syntax(e->bi->name));
    if (e->nargs > 1 && !e->args[e->nargs - 1])
        fatal_at(e->line, "Invalid expression");
    e->passed = match_args(s, &e->args, &e->nargs, e->bi->args, "function", e->line);
    e->qt = e->bi->ret;
    e->ct = qt_value_ctype(e->bi->ret);
}

/* KEYWORD [title$][, message$][, icon$]: the last comma needs an argument
 * after it, the first does not */
static Stmt *parse_dialog(Parser *p, const StmtDef *d, int line) {
    Stmt *st = px_new_stmt(ST_EXT, line);
    int max = kinds_max(d->args), n = 0;
    st->def = d;
    if (px_at_end(p))
        return st;
    for (;;) {
        int given = !px_at_end(p) && px_cur(p)->kind != TK_COMMA;
        if (!given && n == max - 1)
            break;
        px_add_arg(st, given ? px_expr(p) : NULL);
        n++;
        if (px_at_end(p))
            return st;
        if (n == max || px_cur(p)->kind != TK_COMMA)
            break;
        px_advance(p);
    }
    fatal_at(line, "Syntax error - Reference: %s [title$][, message$][, iconType$]", d->kw);
    return st;
}

static void sema_dialog(Sema *s, Stmt *st) { st->mode = match_args(s, &st->args, &st->nargs, st->def->args, "sub", st->line); }

const Builtin dialog_funcs[] = {
    {"_MESSAGEBOX", "messagebox_get", "ssssl", QT_LONG, 1, type_dialog, NULL, 0},
    {"_INPUTBOX$", "inputbox", "sss", QT_STRING, 1, type_dialog, NULL, 0},
    {"_OPENFILEDIALOG$", "openfiledialog", "ssssl", QT_STRING, 1, type_dialog, NULL, 0},
    {"_SAVEFILEDIALOG$", "savefiledialog", "ssss", QT_STRING, 1, type_dialog, NULL, 0},
    {"_SELECTFOLDERDIALOG$", "selectfolderdialog", "ss", QT_STRING, 1, type_dialog, NULL, 0},
    {"_COLORCHOOSERDIALOG", "colorchooserdialog", "sq", QT_ULONG, 1, type_dialog, NULL, 0},
    {0},
};

const StmtDef dialog_stmts[] = {
    {"_MESSAGEBOX", NULL, "messagebox", "sss", parse_dialog, sema_dialog, NULL},
    {"_NOTIFYPOPUP", NULL, "notifypopup", "sss", parse_dialog, sema_dialog, NULL},
    {0},
};
