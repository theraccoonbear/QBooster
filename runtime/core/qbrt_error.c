/* Runtime errors.
 *
 * Stub: qb64pe reports an unhandled error and, in a console program, asks
 * "Continue? y/n" on stdin, which loops forever at end of input. This
 * runtime fails fast instead (message on stderr, exit status 1) until
 * ON ERROR / RESUME are implemented and the exact qb64pe behaviour is
 * captured by conformance cases. */
#include "qbrt.h"
#include "../platform.h"

#include <stdio.h>
#include <stdlib.h>

void qbrt_error(int code) {
    qbrt_plat_shutdown();
    fprintf(stderr, "Runtime error %d\n", code);
    exit(1);
}

/* A form the runtime does not implement yet: fail fast rather than behave
 * differently from qb64pe. */
void qbrt_unimplemented(const char *what) {
    qbrt_plat_shutdown();
    fprintf(stderr, "qbrt: not implemented: %s\n", what);
    exit(1);
}
