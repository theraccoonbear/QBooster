/* STRING * n storage: a fixed run of n bytes inside a variable, array
 * element or TYPE field. */
#include "qbrt.h"

#include <stdlib.h>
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

/* A STRING * n variable passed to a SUB or FUNCTION: the callee works on a
 * temporary copy and the variable takes it back, truncated or padded, when the
 * statement ends (conformance/fixstr_forms.bas: the callee still sees the
 * longer string, the variable holds its first n bytes). The records are in
 * the order of their temporaries, so qbrt_tmp_free_to() finds the ones above
 * its mark at the end of the list. */
typedef struct {
    qbrt_str *tmp;
    char *buf;
    int32_t n;
    size_t index; /* position of tmp on the temporary stack */
} FixRef;

static FixRef *refs;
static size_t nrefs, cap_refs;

qbrt_str *qbrt_fixstr_ref(char *buf, int32_t n) {
    qbrt_str *t = qbrt_str_lit(buf, n);
    if (nrefs == cap_refs) {
        cap_refs = cap_refs ? cap_refs * 2 : 16;
        FixRef *grown = realloc(refs, cap_refs * sizeof *refs);
        if (!grown)
            abort();
        refs = grown;
    }
    refs[nrefs].tmp = t;
    refs[nrefs].buf = buf;
    refs[nrefs].n = n;
    refs[nrefs].index = qbrt_tmp_mark() - 1;
    nrefs++;
    return t;
}

void qbrt_fixstr_flush(size_t mark) {
    while (nrefs && refs[nrefs - 1].index >= mark) {
        nrefs--;
        qbrt_fixstr_set(refs[nrefs].buf, refs[nrefs].n, refs[nrefs].tmp);
    }
}
