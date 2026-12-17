/* Program environment: COMMAND$, ENVIRON$, the ENVIRON statement, _OS$
 * _STARTDIR$ and _CWD$; SHELL, SHELL _HIDE, SHELL() and _SHELLHIDE()
 * (runtime/core/qbrt_file.c; conformance/environ.bas, cwd.bas, shell_stmt.bas). */
#include "ext.h"

static Stmt *parse_shell_dontwait(Parser *p, const StmtDef *d, int line) {
    (void)p;
    (void)d;
    fatal_at(line, "SHELL _DONTWAIT is not supported yet");
}

static Stmt *parse_shell_hide(Parser *p, const StmtDef *d, int line) {
    if (px_is_kw(px_cur(p), "_DONTWAIT"))
        parse_shell_dontwait(p, d, line);
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = d;
    px_args(p, s);
    return s;
}

const Builtin env_funcs[] = {
    {"SHELL", "shell_func", "S", QT_INT64, 0, NULL, NULL, 0},
    {"_SHELLHIDE", "shellhide_func", "S", QT_INT64, 0, NULL, NULL, 0},
    {"COMMAND$", "command", "l", QT_STRING, 1, NULL, NULL, 0},
    {"_COMMANDCOUNT", "commandcount", "", QT_LONG, 1, NULL, NULL, 0},
    {"ENVIRON$", "environ", "S", QT_STRING, 0, NULL, NULL, 0},
    {"_OS$", "os", "", QT_STRING, 1, NULL, NULL, 0},
    {"_STARTDIR$", "startdir", "", QT_STRING, 1, NULL, NULL, 0},
    {"_CWD$", "cwd", "", QT_STRING, 1, NULL, NULL, 0},
    {0},
};

const StmtDef env_stmts[] = {
    {"ENVIRON", NULL, "environ_set", "S", NULL, NULL, NULL},
    {"SHELL", "_HIDE", "shell_hidden", "s", parse_shell_hide, NULL, NULL},
    {"SHELL", "_DONTWAIT", NULL, NULL, parse_shell_dontwait, NULL, NULL},
    {"SHELL", NULL, "shell", "s", NULL, NULL, NULL},
    {0},
};
