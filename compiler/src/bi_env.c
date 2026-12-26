/* Program environment: COMMAND$, ENVIRON$, the ENVIRON statement, _OS$
 * _STARTDIR$ and _CWD$; SHELL, SHELL _HIDE, SHELL _DONTWAIT, SHELL() and _SHELLHIDE()
 * (runtime/core/qbrt_file.c; conformance/environ.bas, cwd.bas, shell_stmt.bas). */
#include "ext.h"

/* SHELL [_HIDE] _DONTWAIT cmd$ and SHELL _DONTWAIT _HIDE cmd$ (sub_shell3 and sub_shell4 in
 * libqb/src/shell.cpp: the three spellings with both words are one call). With _HIDE the
 * command is required, as for SHELL _HIDE (runtime error 5); without it, qb64pe on Linux
 * crashes (conformance/errors/shell_dontwait_bare), so it is a translation error. */
static const StmtDef shell_dontwait_def = {"SHELL", "_DONTWAIT", "shell_dontwait", "s", NULL, NULL, NULL};
static const StmtDef shell_dontwait_hide_def = {"SHELL", "_DONTWAIT", "shell_dontwait_hidden", "s", NULL, NULL, NULL};

static Stmt *shell_dontwait_args(Parser *p, int line, int hide) {
    if (!hide && px_at_end(p))
        fatal_at(line, "SHELL _DONTWAIT needs a command: qb64pe's own does not (it crashes on Linux)");
    Stmt *s = px_new_stmt(ST_EXT, line);
    s->def = hide ? &shell_dontwait_hide_def : &shell_dontwait_def;
    px_args(p, s);
    return s;
}

static Stmt *parse_shell_dontwait(Parser *p, const StmtDef *d, int line) {
    (void)d;
    int hide = px_accept_kw(p, "_HIDE");
    return shell_dontwait_args(p, line, hide);
}

static Stmt *parse_shell_hide(Parser *p, const StmtDef *d, int line) {
    if (px_accept_kw(p, "_DONTWAIT"))
        return shell_dontwait_args(p, line, 1);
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
    {"SHELL", "_DONTWAIT", "shell_dontwait", "s", parse_shell_dontwait, NULL, NULL},
    {"SHELL", NULL, "shell", "s", NULL, NULL, NULL},
    {0},
};
