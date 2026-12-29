/* scripts/alloc-count-test.sh: how often runtime/core/qbrt_string.c asks the allocator for memory. The
 * file is compiled into this program, with its realloc (it uses no malloc or calloc) counted. */
#include "qbrt.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static long calls;
#define realloc(p, n) (calls++, realloc(p, n))
#include "../../core/qbrt_string.c"
#undef realloc

#define ELEMENTS 1001
#define ROUNDS 100

void qbrt_program(void) {
    static qbrt_str *s[ELEMENTS];
    long first = 0;
    for (int r = 0; r < ROUNDS; r++) {
        for (int i = 0; i < ELEMENTS; i++)
            s[i] = qbrt_str_new_var();
        for (int i = 0; i < ELEMENTS; i++)
            qbrt_str_free(s[i]);
        if (r == 0) {
            first = calls;
            calls = 0;
        }
    }
    printf("round 1: %s\n", first > 0 ? "allocates" : "nothing counted");
    printf("rounds 2 to %d: %ld\n", ROUNDS, calls);
    fflush(stdout);
    qbrt_system(0);
}
