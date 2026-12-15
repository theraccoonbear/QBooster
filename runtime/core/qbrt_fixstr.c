/* STRING * n storage: a fixed run of n bytes inside a variable, array
 * element or TYPE field. */
#include "qbrt.h"

#include <string.h>

void qbrt_fixstr_init(char *buf, int32_t n) {
    memset(buf, 0, (size_t)n);
}

void qbrt_fixstr_set(char *buf, int32_t n, qbrt_str *src) {
    int32_t k = src->len < n ? src->len : n;
    if (k > 0)
        memmove(buf, src->chr, (size_t)k); /* src may be the same variable */
    if (k < n)
        memset(buf + k, ' ', (size_t)(n - k));
}

qbrt_str *qbrt_fixstr_get(const char *buf, int32_t n) {
    return qbrt_str_lit(buf, n);
}
