/* Error handling builtins: ERR, ERL, _ERRORLINE, _INCLERRORLINE,
 * _INCLERRORFILE$, _ERRORMESSAGE$ and the ERROR statement
 * (runtime/core/qbrt_error.c; conformance/on_error.bas). ON ERROR and
 * RESUME are core statements (parser.c), since they jump to labels. */
#include "ext.h"

const Builtin err_funcs[] = {
    {"ERR", "err", "", QT_LONG, 1, NULL, NULL, 0},
    {"ERL", "erl", "", QT_DOUBLE, 1, NULL, NULL, 0},
    {"_ERRORLINE", "errorline", "", QT_LONG, 1, NULL, NULL, 0},
    {"_INCLERRORLINE", "inclerrorline", "", QT_LONG, 1, NULL, NULL, 0},
    {"_INCLERRORFILE$", "inclerrorfile", "", QT_STRING, 1, NULL, NULL, 0},
    {"_ERRORMESSAGE$", "errormessage", "l", QT_STRING, 1, NULL, NULL, 0},
    {0},
};

const StmtDef err_stmts[] = {
    {"ERROR", NULL, "error", "L", NULL, NULL, NULL},
    {0},
};
