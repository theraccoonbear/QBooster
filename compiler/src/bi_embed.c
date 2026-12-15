/* _EMBEDDED$("HANDLE"): the bytes of a file named by a $EMBED line
 * (compiler/src/embed.c, ADR-0012; conformance/embed_basic.bas,
 * conformance/errors/embed_*.bas). qb64pe requires the handle to be a string
 * literal and matches it case-sensitively against the $EMBED handles at
 * compile time (source/qb64pe.bas, the "_EMBEDDED" special case). The bytes
 * are emitted as a C array, only for the handles that are used. */
#include "embed.h"
#include "ext.h"
#include "names.h"

static void type_embedded(Sema *s, Expr *e) {
    (void)s;
    if (e->nargs != 1 || !e->args[0])
        fatal_at(e->line, "_EMBEDDED$ takes one argument");
    Expr *h = e->args[0];
    if (h->kind != EX_STR)
        fatal_at(e->line, "Embed-Handle must be a single literal string in quotes, not a variable");
    const Embed *em = embed_use(e->line, h->text);
    e->ival = em - embed_at(0);
    e->qt = QT_STRING;
    e->ct = CT_STR;
}

static void emit_embedded(StrBuf *b, Expr *e) {
    const Embed *em = embed_at((int)e->ival);
    sb_printf(b, RT("str_lit") "((const char *)qb_embed_%d, %zu)", (int)e->ival, em->len);
}

const Builtin embed_funcs[] = {
    {"_EMBEDDED$", "embedded", "S", QT_STRING, 0, type_embedded, emit_embedded, 0},
    {0},
};

const StmtDef embed_stmts[] = {
    {0},
};
