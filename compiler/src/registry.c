/* Builtin function and statement tables of the feature groups (ext.h). */
#include "ext.h"

#include <ctype.h>
#include <stddef.h>
#include <string.h>

#define GROUP(g) extern const Builtin g##_funcs[]; extern const StmtDef g##_stmts[];
#include "groups.def"
#undef GROUP

static const Builtin *const func_tables[] = {
#define GROUP(g) g##_funcs,
#include "groups.def"
#undef GROUP
    NULL};

static const StmtDef *const stmt_tables[] = {
#define GROUP(g) g##_stmts,
#include "groups.def"
#undef GROUP
    NULL};

const Builtin *bi_lookup(const char *name) {
    for (int t = 0; func_tables[t]; t++)
        for (const Builtin *b = func_tables[t]; b->name; b++)
            if (!strcmp(b->name, name))
                return b;
    return NULL;
}

const StmtDef *stmt_lookup(const char *kw, const char *next_kw) {
    const StmtDef *single = NULL;
    for (int t = 0; stmt_tables[t]; t++)
        for (const StmtDef *d = stmt_tables[t]; d->kw; d++) {
            if (strcmp(d->kw, kw))
                continue;
            if (d->kw2) {
                if (next_kw && !strcmp(d->kw2, next_kw))
                    return d;
            } else if (!single) {
                single = d;
            }
        }
    return single;
}

int kinds_min(const char *kinds) {
    int n = 0;
    for (const char *k = kinds; *k; k++)
        if (isupper((unsigned char)*k))
            n++;
    return n;
}

int kinds_max(const char *kinds) {
    return (int)strlen(kinds);
}
