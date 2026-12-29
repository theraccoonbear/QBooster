/* scripts/alloc-count-test.sh: how often REDIM _PRESERVE of a string array (runtime/core/qbrt_array.c) asks
 * the allocator for memory. That file and qbrt_string.c are compiled into this program with their realloc
 * and calloc (they use no malloc) counted. */
#include "qbrt.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static long calls;
#define realloc(p, n) (calls++, realloc(p, n))
#define calloc(n, size) (calls++, calloc(n, size))
#include "../../core/qbrt_string.c"
#include "../../core/qbrt_array.c"
#undef realloc
#undef calloc

#define ELEMENTS 20000
#define ROUNDS 100

void qbrt_program(void) {
    qbrt_array a;
    int64_t bounds[2] = {1, ELEMENTS};
    qbrt_arr_init(&a, 1, sizeof(qbrt_str *), 1);
    qbrt_arr_redim(&a, bounds);
    for (int64_t i = 0; i < ELEMENTS; i++) {
        qbrt_str_set(((qbrt_str **)a.data)[i], qbrt_space(100));
        qbrt_tmp_cleanup();
    }
    printf("DIM: %s\n", calls > 0 ? "allocates" : "nothing counted");
    calls = 0;
    for (int r = 0; r < ROUNDS; r++) {
        bounds[1]++;
        qbrt_arr_redim_preserve(&a, bounds);
    }
    /* each step: the array itself and, unless a released string is at hand, a string and its text */
    printf("%d steps of one element: %s\n", ROUNDS, calls <= 3 * ROUNDS ? "at most 3 calls each" : "more");
    if (calls > 3 * ROUNDS)
        printf("calls: %ld\n", calls);
    qbrt_arr_free(&a);
    fflush(stdout);
    qbrt_system(0);
}
