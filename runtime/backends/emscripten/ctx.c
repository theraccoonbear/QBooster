/* The context of a host-driven program under Emscripten (platform.h section 9,
 * docs/adr/1062-*.md, 1064-*.md): the C half shared by the JSPI and Asyncify mechanisms
 * (ctx_jspi.js, ctx_asyncify.js, linked with --js-library by make
 * TARGET=wasm WASM=jspi|asyncify).
 *
 * The program runs on a stack of its own in linear memory, which the JS half
 * switches to on resume and back from on yield: C locals whose address is
 * taken (TYPE locals, compound-literal arguments) live there, and the host's
 * frames must not overwrite them while the program is suspended. The JS half
 * enters the program through qbrt_em_program(), resumes and suspends it, and
 * ends it from any depth by throwing (qbrt_plat_ctx_exit), so no frame has to
 * be unwound for the program to finish. */
#include "../../platform.h"

#include <emscripten.h>
#include <stdlib.h>

/* The Asyncify mechanism's unwind buffer: the wasm locals of every frame
 * between qbrt_em_program and the yield; unused by JSPI. */
#define UNWIND_BYTES ((size_t)1 << 20)

/* The JS half's setup: the program's stack (lo below hi) and the unwind buffer. */
void qbrt_em_ctx_setup(void *lo, void *hi, void *unwind, size_t unwind_bytes);

static void (*program_entry)(void);

/* The bottom of the program's stack: the JS half calls it once to start the
 * program (and, under Asyncify, again to rewind into it). */
EMSCRIPTEN_KEEPALIVE void qbrt_em_program(void) {
    program_entry();
}

int qbrt_plat_ctx_start(void (*entry)(void), size_t stack_bytes) {
    unsigned char *stack = malloc(stack_bytes);
    void *unwind = malloc(UNWIND_BYTES);
    if (!stack || !unwind) {
        free(stack);
        free(unwind);
        return -1;
    }
    program_entry = entry;
    /* 16-byte aligned top, as the wasm stack pointer must be */
    qbrt_em_ctx_setup(stack, (void *)((size_t)(stack + stack_bytes) & ~(size_t)15), unwind, UNWIND_BYTES);
    return 0;
}

void qbrt_plat_ctx_join(void) {
}

/* One thread: the program already runs on the host's thread, so a host call
 * is a plain call (docs/adr/1222-*.md). */
void qbrt_plat_ctx_call(void (*fn)(void *), void *arg) {
    fn(arg);
}
