/* The runtime's DECLARE LIBRARY shims (libshim.h).
 *
 * A signature is the result ('v' for a SUB) followed by one letter per
 * parameter: I INTEGER, L LONG, Q _INTEGER64, O _OFFSET, R SINGLE, D DOUBLE,
 * S STRING; upper case BYVAL, lower case by reference (a STRING is always by
 * reference). */
#include "libshim.h"

#include <ctype.h>
#include <string.h>

#include "util.h"

typedef struct {
    const char *lib;
    const char *cname;
    const char *sig;
} LibFn;

static const LibFn lib_fns[] = {
    /* SSS's src/sys/curl_qb64.h: no network (#48; a real one is #59) */
    {"curl_qb64", "curl_easy_init", "O"},
    {"curl_qb64", "curl_easy_cleanup", "vO"},
    {"curl_qb64", "curl_multi_init", "O"},
    {"curl_qb64", "curl_multi_perform", "vOl"},
    {"curl_qb64", "curl_multi_remove_handle", "vOO"},
    {"curl_qb64", "qb64_curl_response_code", "LO"},
    {"curl_qb64", "qb64_resp_body_length", "L"},
    {"curl_qb64", "qb64_resp_hdrs_length", "L"},
    {"curl_qb64", "qb64_get_body", "vsL"},
    {"curl_qb64", "qb64_get_hdrs", "vsL"},
    {"curl_qb64", "qb64_curl_last_curlcode", "LO"},
    {"curl_qb64", "qb64_curl_error_str", "vLsL"},
    {"curl_qb64", "qb64_http_post", "LOOsLsLsL"},
    {"curl_qb64", "qb64_http_get", "LOOsLsL"},
    {"curl_qb64", "qb64_http_cleanup_slist", "v"},
    /* conformance/declare_library_shim.h */
    {"declare_library_shim", "dls_add", "LLL"},
    {"declare_library_shim", "dls_bump", "vl"},
    {"declare_library_shim", "dls_fill", "vsL"},
    {"declare_library_shim", "dls_scale", "QQD"},
    {"declare_library_shim", "dls_handle", "O"},
    {"declare_library_shim", "dls_half", "RR"},
    {"declare_library_shim", "dls_negate", "vi"},
    {"declare_library_shim", "dls_tick", "v"},
    {"declare_library_shim", "dls_ticks", "L"},
    {0},
};

static char type_letter(QType t) {
    switch (t) {
    case QT_INTEGER: return 'I';
    case QT_LONG: return 'L';
    case QT_INT64: return 'Q';
    case QT_OFFSET: return 'O';
    case QT_SINGLE: return 'R';
    case QT_DOUBLE: return 'D';
    case QT_STRING: return 'S';
    default: return 0;
    }
}

static int same_name(const char *a, const char *b, int exact) {
    if (exact)
        return !strcmp(a, b);
    for (; *a && *b; a++, b++)
        if (toupper((unsigned char)*a) != toupper((unsigned char)*b))
            return 0;
    return *a == *b;
}

void libshim_check_library(const char *lib, int line) {
    for (const LibFn *f = lib_fns; f->lib; f++)
        if (!strcmp(f->lib, lib))
            return;
    fatal_at(line, "DECLARE LIBRARY \"%s\": the runtime has no library of that name; native library bindings are excluded (ADR-1317)", lib);
}

void libshim_resolve(Proc *pr, int line) {
    const char *what = pr->is_func ? "FUNCTION" : "SUB";
    const LibFn *fn = NULL;
    for (const LibFn *f = lib_fns; f->lib; f++) {
        if (!strcmp(f->lib, pr->lib) && same_name(f->cname, pr->lib_cname, pr->lib_alias)) {
            fn = f;
            break;
        }
    }
    if (!fn)
        fatal_at(line, "DECLARE LIBRARY \"%s\": the runtime's library has no %s", pr->lib, pr->lib_cname);
    char sig[64];
    size_t n = 0;
    sig[n++] = pr->is_func ? type_letter(pr->ret) : 'v';
    int ok = sig[0] != 0 && sig[0] != 'S';
    for (int i = 0; ok && i < pr->nparams && n < sizeof sig - 1; i++) {
        Param *pa = &pr->params[i];
        char c = pa->is_array ? 0 : type_letter(pa->type);
        if (!c || (c == 'S' && pa->byval))
            ok = 0;
        else
            sig[n++] = pa->byval ? c : (char)tolower((unsigned char)c);
    }
    sig[n] = 0;
    if (!ok || strcmp(sig, fn->sig))
        fatal_at(line, "DECLARE LIBRARY \"%s\": %s %s does not match the parameters of the runtime's %s", pr->lib,
                 what, pr->name, fn->cname);
    pr->lib_rt = xstrdup(fn->cname);
}
