/* qbooster: translate a QB64 BASIC program to C99.
 *
 * usage: qbooster [--watchdog] [--qbasic-sound] [--split-size BYTES] [--asyncify-list LIST] INPUT.bas [-o OUTPUT.c]
 *                                                    (default output: stdout)
 *        qbooster --asyncify-runtime
 *
 * --watchdog: a budget check on every loop back-edge, so that a host-driven
 * program yields from a loop that reads no input or time (ADR-1062).
 * --qbasic-sound: after PLAY "MB", SOUND and PLAY wait while the queue is full, as
 * in a DOS build; without it the queue has no limit, as in qb64pe (ADR-1914).
 * --split-size BYTES: a program whose SUBs and FUNCTIONs come to more than
 * BYTES of C is written as several files that compile separately, each part
 * holding up to BYTES of them (ADR-1309); 0 writes one file. The default is
 * EMIT_SPLIT_SIZE. Only with -o, and only when OUTPUT's name holds no '"' or
 * '\\' (the parts include each other by name).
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
    fprintf(stderr, "usage: " QBOOSTER_TOOL_NAME
                    " [--watchdog] [--qbasic-sound] [--split-size BYTES] [--asyncify-list LIST] INPUT.bas [-o OUTPUT.c]\n"
                    "       " QBOOSTER_TOOL_NAME " --asyncify-runtime\n");
    exit(2);
}

static void write_file(const char *path, const StrBuf *text) {
    FILE *f = fopen(path, "w");
    if (!f)
        fatal("cannot write %s", path);
    if (text->len)
        fwrite(text->s, 1, text->len, f);
    if (fclose(f) != 0)
        fatal("error writing %s", path);
}

int main(int argc, char **argv) {
    const char *in = NULL, *out = NULL, *list = NULL;
    size_t split_size = EMIT_SPLIT_SIZE;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "-o")) {
            if (++i >= argc)
                usage();
            out = argv[i];
        } else if (!strcmp(argv[i], "--watchdog")) {
            emit_set_watchdog(1);
        } else if (!strcmp(argv[i], "--qbasic-sound")) {
            emit_set_qbasic_sound(1);
        } else if (!strcmp(argv[i], "--split-size")) {
            if (++i >= argc || !argv[i][0] || strspn(argv[i], "0123456789") != strlen(argv[i]))
                usage();
            split_size = (size_t)strtoull(argv[i], NULL, 10);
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
    const char *base = strrchr(in, '/');
    /* the stem: OUTPUT less a final ".c"; the parts are named from it */
    char *stem = NULL;
    const char *name = NULL;
    if (out) {
        size_t n = strlen(out);
        stem = xstrndup(out, n > 2 && !strcmp(out + n - 2, ".c") ? n - 2 : n);
        name = strrchr(stem, '/');
        name = name ? name + 1 : stem;
        if (!*name || strpbrk(name, "\"\\\n"))
            name = NULL;
    }
    EmitOutput o;
    emit_program(&o, prog, &sr, base ? base + 1 : in, name, split_size);
    StrBuf all; /* every file, for the Asyncify list */
    sb_init(&all);
    for (int i = 0; i < o.n; i++) {
        if (list && o.files[i].text.len)
            sb_puts(&all, o.files[i].text.s);
        if (!o.files[i].suffix) {
            if (out) {
                write_file(out, &o.files[i].text);
            } else if (o.files[i].text.len) {
                fwrite(o.files[i].text.s, 1, o.files[i].text.len, stdout);
            }
            continue;
        }
        StrBuf path;
        sb_init(&path);
        sb_printf(&path, "%s%s", stem, o.files[i].suffix);
        write_file(path.s, &o.files[i].text);
        sb_free(&path);
    }
    if (!out && fflush(stdout) != 0)
        fatal("error writing the output");
    if (list) {
        FILE *lf = fopen(list, "w");
        if (!lf)
            fatal("cannot write %s", list);
        asyncify_write_list(all.s ? all.s : "", all.len, lf);
        if (fclose(lf) != 0)
            fatal("error writing %s", list);
    }
    sb_free(&all);
    return 0;
}
