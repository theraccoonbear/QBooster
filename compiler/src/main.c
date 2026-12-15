/* qbooster: translate a QB64 BASIC program to C99.
 *
 * usage: qbooster INPUT.bas [-o OUTPUT.c]   (default output: stdout) */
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
    fprintf(stderr, "usage: " QBOOSTER_TOOL_NAME " INPUT.bas [-o OUTPUT.c]\n");
    exit(2);
}

int main(int argc, char **argv) {
    const char *in = NULL, *out = NULL;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "-o")) {
            if (++i >= argc)
                usage();
            out = argv[i];
        } else if (argv[i][0] == '-' && argv[i][1]) {
            usage();
        } else if (!in) {
            in = argv[i];
        } else {
            usage();
        }
    }
    if (!in)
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
    return 0;
}
