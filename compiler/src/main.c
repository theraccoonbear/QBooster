/* qbooster: translate a QB64 BASIC program to C99.
 *
 * usage: qbooster [--watchdog] [--asyncify-list LIST] INPUT.bas [-o OUTPUT.c]
 *                                                    (default output: stdout)
 *        qbooster --asyncify-runtime
 *
 * --watchdog: a budget check on every loop back-edge, so that a host-driven
 * program yields from a loop that reads no input or time (ADR-1062).
 * --asyncify-list LIST: also write the program's ASYNCIFY_ONLY list to LIST,
 * the functions that can be on its stack when it yields (make TARGET=wasm
 * WASM=asyncify; ADR-1064); needs -o.
 * --asyncify-runtime: print the runtime's part of those lists and the runtime
 * functions that can yield (scripts/asyncify-check.sh). */
#include "asyncify.h"
#include "emit.h"
#include "lexer.h"
#include "names.h"
#include "parser.h"
#include "sema.h"
#include "util.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void usage(void) {
    fprintf(stderr, "usage: " QBOOSTER_TOOL_NAME " [--watchdog] [--asyncify-list LIST] INPUT.bas [-o OUTPUT.c]\n"
                    "       " QBOOSTER_TOOL_NAME " --asyncify-runtime\n");
    exit(2);
}

int main(int argc, char **argv) {
    const char *in = NULL, *out = NULL, *list = NULL;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "-o")) {
            if (++i >= argc)
                usage();
            out = argv[i];
        } else if (!strcmp(argv[i], "--watchdog")) {
            emit_set_watchdog(1);
        } else if (!strcmp(argv[i], "--asyncify-list")) {
            if (++i >= argc)
                usage();
            list = argv[i];
        } else if (!strcmp(argv[i], "--asyncify-runtime") && argc == 2) {
            asyncify_write_runtime(stdout);
            return 0;
        } else if (argv[i][0] == '-' && argv[i][1]) {
            usage();
        } else if (!in) {
            in = argv[i];
        } else {
            usage();
        }
    }
    if (!in || (list && !out))
        usage();
    TokenList toks = lex_program(in);
    Program *prog = parse_program(&toks);
    SemaResult sr = sema_program(prog);
    FILE *f = stdout;
    if (out) {
        f = fopen(out, "w");
        if (!f)
            fatal("cannot write %s", out);
    }
    const char *base = strrchr(in, '/');
    emit_program(f, prog, &sr, base ? base + 1 : in);
    if (out && fclose(f) != 0)
        fatal("error writing %s", out);
    if (list) {
        FILE *lf = fopen(list, "w");
        if (!lf)
            fatal("cannot write %s", list);
        asyncify_write_list(out, lf);
        if (fclose(lf) != 0)
            fatal("error writing %s", list);
    }
    return 0;
}
