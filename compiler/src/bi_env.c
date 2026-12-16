/* Program environment: COMMAND$, ENVIRON$, the ENVIRON statement, _OS$
 * _STARTDIR$ and _CWD$ (runtime/core/qbrt_file.c; conformance/environ.bas, cwd.bas). */
#include "ext.h"

const Builtin env_funcs[] = {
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
    {0},
};
