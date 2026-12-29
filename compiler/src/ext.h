/* ext.h - how a feature group adds builtin functions and statements.
 *
 * A group lives in its own file (bi_<group>.c) and defines two tables,
 * <group>_funcs[] and <group>_stmts[], each ended by an all-zero entry. The
 * group is listed once in groups.def. Nothing else needs editing: the
 * parser, sema and emitter look builtins and statement keywords up in the
 * tables (registry.c) and call back into the group through the hooks below.
 *
 * Simple entries need no code at all: a function described by its runtime
 * name, parameter kinds and result type is typed and emitted generically,
 * and so is a statement that is a runtime call with comma-separated
 * arguments. Hooks override any step.
 *
 * Parameter kinds (Builtin.args, StmtDef.args), one letter per parameter:
 *   S  string             L  LONG (int32_t)        Q  _INTEGER64 (int64_t)
 *   R  SINGLE (float)     D  DOUBLE (double)       F  _FLOAT (long double)
 *   N  any number, as is
 * A float converted to L or Q is rounded with qbr() first, as qb64pe does.
 * A lower-case letter marks an optional parameter. When a call gives fewer
 * arguments than there are parameters, optional parameters are skipped
 * from the left (INSTR([start,] s, find) and MID$(s, start[, len]) both
 * work). An omitted argument is passed as 0 (or ""), and a final int32_t
 * argument carries a bit per optional parameter (in order) that was given:
 * the "passed" convention of libqb. */
#ifndef QBOOSTER_EXT_H
#define QBOOSTER_EXT_H

#include "ast.h"
#include "lexer.h"
#include "util.h"

typedef struct Parser Parser;
typedef struct Sema Sema;
typedef struct Emitter Emitter;

typedef struct Builtin {
    const char *name;  /* upper case, with its $ if it has one: "LEFT$" */
    const char *rt;    /* runtime function, without the runtime prefix */
    const char *args;  /* parameter kinds */
    QType ret;         /* QB type of the result */
    int bare;          /* may be used without an argument list (RND, TIMER, ERR) */
    void (*type)(Sema *s, Expr *e);    /* replaces the generic typing */
    void (*emit)(StrBuf *b, Expr *e);  /* replaces the generic call */
    CType ct;          /* C type of the result when it is not the QB type's (0: the QB type's) */
} Builtin;

typedef struct StmtDef {
    const char *kw;    /* first keyword, with its $ if it has one */
    const char *kw2;   /* second keyword ("LINE" "INPUT"), "=" for a statement written
                          KW = value (DATE$, TIME$), or NULL */
    const char *rt;    /* generic: runtime function called with the arguments */
    const char *args;  /* generic: parameter kinds */
    Stmt *(*parse)(Parser *p, const struct StmtDef *d, int line);
    void (*sema)(Sema *s, Stmt *st);
    void (*emit)(Emitter *E, Stmt *st);
} StmtDef;

/* ---- registry (registry.c) ---------------------------------------------- */

const Builtin *bi_lookup(const char *name);
/* qb64pe's reference text for a builtin function that needs arguments, or NULL. */
const char *bi_reference(const char *name);
const StmtDef *stmt_lookup(const char *kw, const char *next_kw);
/* Parameter count limits of a kinds string. */
int kinds_min(const char *kinds);
int kinds_max(const char *kinds);

/* GET and PUT with coordinates (bi_gfx.c): the file forms' hooks in
 * bi_file.c parse here when the statement opens with ( or STEP, and hand
 * over a statement whose mode has GETPUT_GFX. */
#define GETPUT_GFX (1 << 16)
Stmt *gfx_getput_parse(Parser *p, const StmtDef *d, int line);
void gfx_getput_sema(Sema *s, Stmt *st);
void gfx_getput_emit(Emitter *E, Stmt *st);

/* ---- parser hooks (parser.c) ---------------------------------------------- */

Token *px_cur(Parser *p);
Token *px_peek(Parser *p, int off);
Token *px_advance(Parser *p);
int px_is_kw(Token *t, const char *kw);
int px_accept_kw(Parser *p, const char *kw);
void px_expect_kw(Parser *p, const char *kw);
int px_accept(Parser *p, TokKind k);
void px_expect(Parser *p, TokKind k, const char *what);
int px_at_end(Parser *p);                 /* end of the statement */
void px_expect_end(Parser *p);
Expr *px_expr(Parser *p);
Expr *px_variable(Parser *p);             /* a variable name (EX_VAR) */
QType px_as_type(Parser *p);              /* the type after AS: BYTE, _UNSIGNED LONG, ... (not STRING * n, not a TYPE) */
const char *px_tok_desc(Token *t);
Stmt *px_new_stmt(StmtKind k, int line);
void px_add_arg(Stmt *s, Expr *e);
/* Appends to the program's DATA stream (the stream is in source order). */
void px_data_add(Parser *p, const char *bytes, size_t n);
/* Arguments separated by commas up to the end of the statement; an empty
 * position (",,") is a NULL argument. */
void px_args(Parser *p, Stmt *s);

/* ---- sema hooks (sema.c) --------------------------------------------------- */

void sx_expr(Sema *s, Expr *e);
void sx_need_num(Expr *e, const char *what);
void sx_need_str(Expr *e, const char *what);
/* Types the arguments against kinds and normalises them to one entry per
 * parameter (NULL for an omitted optional one). Returns the passed mask. */
int sx_args(Sema *s, Expr ***args, int *nargs, const char *kinds, const char *what, int line);
/* Resolves a variable that is written to (READ, LINE INPUT #, MID$ statement). */
void sx_target(Sema *s, Expr *e);
/* The same, where bare_msg is qb64pe's message for the name of a builtin function that may
 * be used without arguments (sx_target: "Expected variable"). */
void sx_target_as(Sema *s, Expr *e, const char *bare_msg);
/* A variable, array element or element used in place (SWAP); a literal, an
 * expression, a CONST or a FUNCTION call is msg. */
void sx_ref(Sema *s, Expr *e, const char *msg);
int sx_in_proc(Sema *s);
/* DATA: the offset in the data stream where a RESTORE label reads (labels
 * of any scope), and a note that the program reads DATA (so it is emitted). */
size_t sx_data_label(Sema *s, const char *name, int line);
void sx_uses_data(Sema *s);
/* Resolves an array name written without parentheses (UBOUND(a), ERASE a)
 * and sets e->var to the array. */
Var *sx_array(Sema *s, Expr *e, const char *what);
/* The same, but a name that is no array yet becomes an implicit one
 * (LBOUND, UBOUND; not under OPTION _EXPLICIT). */
Var *sx_array_implicit(Sema *s, Expr *e, const char *what);
/* The predefined TYPE _MEM (runtime/core/qbrt_mem.h), and a note that the
 * SUB or FUNCTION being typed needs its scope lock (sf_mem_lock in qb64pe). */
Udt *sx_mem_udt(Sema *s);
void sx_use_mem_lock(Sema *s);
/* Resolves an array element of a TYPE written without parentheses
 * (UBOUND(p.coords)): types the TYPE value and sets e->field. */
Field *sx_field_array(Sema *s, Expr *e, const char *what);
/* Resolves base.element without checking its subscripts: types the TYPE value and sets e->field. */
Field *sx_field(Sema *s, Expr *e);
/* The size of a TYPE's values in qb64pe: its elements' bytes one after another with no
 * padding, _FLOAT 32 and STRING * n n each (conformance/len_type_var, random_types). Only
 * meaningful for a TYPE without a variable-length STRING (u->has_strings). */
int64_t sx_udt_bytes(const Udt *u);
/* qb64pe's Type_PromoteArithmeticType as _MIN, _MAX, _CLAMP and _IIF use it (bi_math.c). */
QType qt_promote_arith(QType a, QType b);

/* ---- emit hooks (emit.c) ------------------------------------------------------ */

void ex_expr(StrBuf *b, Expr *e);
/* STR$ of a numeric expression (the formatter of its QB type). */
void ex_str_of(StrBuf *b, Expr *x);
/* The expression converted to a parameter kind (S L Q R D F N). */
void ex_as(StrBuf *b, Expr *e, char kind);
/* e under the conversion c of an assignment (CV_QBR ...), as emit_conv does */
void ex_conv(StrBuf *b, Conv c, Expr *e);
/* qbrt_<fn>(args converted to kinds, passed-mask if kinds has optionals) */
void ex_rt_call(StrBuf *b, const char *fn, Expr **args, int nargs, const char *kinds, int passed);
/* The C lvalue of a variable (numeric: the value; string: the qbrt_str *). */
void ex_lvalue(StrBuf *b, Expr *var);
/* The char * to the bytes of a STRING * n target (Expr.fixlen). */
void ex_fixstr_ptr(StrBuf *b, Expr *e);
/* A qbrt_str * a runtime call writes a string target through: the variable,
 * or for STRING * n a temporary taken back when the statement ends. */
void ex_string_target(StrBuf *b, Expr *e);
/* Stores the C expression value into a numeric target in qb64pe's order: an
 * array element's offset first, the value only if no error is pending; a
 * TYPE element's value first, then its subscript checks. */
void ex_num_store(StrBuf *b, Expr *e, const char *value);
/* The store into an array element whose offset an earlier statement computed into the C
 * variable off (ex_arr_offset), only if no error is pending (console INPUT). */
void ex_elem_store(StrBuf *b, Expr *e, const char *off, const char *value);
/* The operands of a statement, in the order in which qb64pe evaluates them; elem: one whose address
 * the statement takes, else its value. ex_hold writes a line that evaluates them up to the last one
 * that calls a FUNCTION or a builtin that changes state (all: every one), and they then emit as what
 * it stored: the statement's own text calls nothing that matters and takes the addresses last
 * (docs/adr/1822-element-address-last.md). It writes nothing and returns 0 when the order of the
 * operands makes no difference. What it stored lasts until the statement ends.
 * Every emit hook gets its operands ordered already: value, cond, b, a, args from last to first, target.
 * A hook that needs another order calls ex_hold, and its sema hook sets own_order. */
int ex_calls(Expr *e);  /* evaluating e calls a FUNCTION */
int ex_effect(Expr *e); /* ... a FUNCTION or a builtin that changes state */
typedef struct {
    Expr *e;   /* may be NULL */
    int elem;
    int times; /* more than 1: qb64pe evaluates it so often; the last result stays */
} ExHold;
int ex_hold(Emitter *E, const ExHold *items, int n, int all);
/* The same inside an expression, up to ex_hold_in_end: writes "(t = operand, ... ", closed there by
 * ')', or nothing when no operand calls. */
typedef struct {
    int held, over, open;
} ExMark;
ExMark ex_hold_in(StrBuf *b, const ExHold *items, int n);
void ex_hold_in_end(StrBuf *b, ExMark m);
/* A qbrt_array * to an array variable's descriptor. */
void ex_array(StrBuf *b, Var *arr);
/* The element number (0-based, storage order, subscripts checked) of an array element expression. */
void ex_arr_offset(StrBuf *b, Expr *elem);
/* The value number (0-based, subscripts checked) in an array element of a TYPE, element(i, j). */
void ex_field_index(StrBuf *b, Expr *e);
/* ERASE (and REDIM) of a whole array element of a TYPE: its values zeroed in place. */
void ex_member_clear(Emitter *E, Expr *e);
#if defined(__GNUC__)
__attribute__((format(QB_PRINTF_FORMAT, 2, 3)))
#endif
void ex_line(Emitter *E, const char *fmt, ...);

#endif
