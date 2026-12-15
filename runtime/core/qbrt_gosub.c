/* The GOSUB return stack (libqb: return_point[], next_return_point,
 * more_return_points()). One stack for the whole program: a RETURN in a
 * SUB pops the point its caller's GOSUB pushed and fails with error 3 there
 * (conformance/gosub_errors.bas). */
#include "qbrt.h"

#include <stdlib.h>

static uint32_t *points;
static uint32_t npoints, cap;

void qbrt_gosub_push(uint32_t point) {
    if (npoints == cap) {
        cap = cap ? cap * 2 : 1024;
        uint32_t *grown = realloc(points, (size_t)cap * sizeof *points);
        if (!grown)
            qbrt_unimplemented("out of memory in GOSUB");
        points = grown;
    }
    points[npoints++] = point;
}

int qbrt_gosub_pop(uint32_t *point) {
    if (!npoints)
        return 0;
    *point = points[--npoints];
    return 1;
}
