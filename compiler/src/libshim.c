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

/* The declarations an unnamed DECLARE LIBRARY block may hold (ADR-1592): C
 * functions that libqb links into every qb64pe program and that qb64pe.bas
 * itself declares. lib is unused. */
static const LibFn unnamed_fns[] = {
    {"", "getpid", "L"},                 /* source/qb64pe.bas */
    {"", "set_foreground_window", "vO"}, /* source/ide/ide_methods.bas: libqb.cpp, a no-op off Windows */
    {"", "logical_drives", "L"},         /* source/ide/ide_methods.bas: qbx.cpp, 0 off Windows */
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

static const LibFn *find_fn(const Proc *pr) {
    const LibFn *table = pr->lib_unnamed ? unnamed_fns : lib_fns;
    for (const LibFn *f = table; f->lib; f++)
        if ((pr->lib_unnamed || !strcmp(f->lib, pr->lib)) && same_name(f->cname, pr->lib_cname, pr->lib_alias))
            return f;
    return NULL;
}

void libshim_unnamed_check(Proc **procs, int n, int line) {
    int first_bad = -1, allowed = 0;
    for (int i = 0; i < n; i++) {
        procs[i]->lib_unnamed = 1;
        if (find_fn(procs[i]))
            allowed++;
        else if (first_bad < 0)
            first_bad = i;
    }
    if (first_bad < 0 && n)
        return;
    if (!allowed)
        fatal_at(line, "DECLARE LIBRARY without a library name is not supported: native library bindings are excluded (ADR-1317)");
    Proc *bad = procs[first_bad];
    fatal_at(bad->line,
             "DECLARE LIBRARY without a library name: %s %s is not allowed; only getpid, set_foreground_window and "
             "logical_drives are (ADR-1592)",
             bad->is_func ? "FUNCTION" : "SUB", bad->lib_cname);
}

void libshim_resolve(Proc *pr, int line) {
    const char *what = pr->is_func ? "FUNCTION" : "SUB";
    const LibFn *fn = find_fn(pr);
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
    if (!ok || strcmp(sig, fn->sig)) {
        if (pr->lib_unnamed)
            fatal_at(line, "DECLARE LIBRARY without a library name: %s %s does not match the parameters of the runtime's %s",
                     what, pr->name, fn->cname);
        fatal_at(line, "DECLARE LIBRARY \"%s\": %s %s does not match the parameters of the runtime's %s", pr->lib,
                 what, pr->name, fn->cname);
    }
    pr->lib_rt = xstrdup(fn->cname);
}
