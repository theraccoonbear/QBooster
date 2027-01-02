/* Abstract syntax tree. The parser builds it; sema annotates types and
 * conversions; the emitter writes C from it. */
#ifndef QBOOSTER_AST_H
#define QBOOSTER_AST_H

#include <stddef.h>
#include <stdint.h>

#include "types.h"

typedef enum {
    OP_NONE = 0,
    OP_ADD, OP_SUB, OP_MUL, OP_DIV, OP_IDIV, OP_MOD, OP_POW,
    OP_EQ, OP_NE, OP_LT, OP_GT, OP_LE, OP_GE,
    OP_AND, OP_OR, OP_XOR, OP_EQV, OP_IMP,
    OP_ANDALSO, OP_ORELSE, /* short-circuit: -(a && b), -(a || b) */
    OP_NOT, OP_NEG,
    OP_NEGATE, /* _NEGATE, logical not: -(!a) */
    OP_ROOT /* CONST only, always folded */
} Op;

typedef enum {
    EX_NUM, EX_STR, EX_VAR, EX_UNARY, EX_BINARY, EX_CALL,
    EX_INDEX, /* array element: var, args (sema turns an EX_CALL into one) */
    EX_FIELD  /* a.text, an element of a TYPE value; args: subscripts of an array element */
} ExprKind;

#define AST_MAX_DIMS 8 /* QBRT_ARR_MAXDIMS */

/* How an integer \ or MOD is written: checked by the runtime, as plain C,
 * or, by a constant -1, as a wrapping negation and 0. */
typedef enum { DIV_CHECKED = 0, DIV_PLAIN, DIV_MINUS1 } DivForm;

/* Conversion sema asks the emitter to wrap around an operand. */
typedef enum {
    CV_NONE = 0,
    CV_QBR,          /* qbrt_qbr(): float -> int64, ties to even */
    CV_QBR_F2L,      /* qbrt_qbr_float_to_long(): via float -> int32 */
    CV_QBR_D2L,      /* qbrt_qbr_double_to_long(): via double -> int32 */
    CV_LDOUBLE,      /* (long double) */
    CV_FLOAT,        /* (float) */
    CV_DOUBLE        /* (double) */
} Conv;

typedef enum {
    VK_GLOBAL,  /* module-level variable (C file-scope) */
    VK_LOCAL,   /* SUB/FUNCTION local (C automatic) */
    VK_PARAM,   /* SUB/FUNCTION parameter: a pointer (by reference) */
    VK_RESULT,  /* a FUNCTION's result variable */
    VK_CONST    /* CONST: a file-scope variable set once at program start */
} VarKind;

struct Expr;
struct Proc;
struct Udt;

/* A CONST's value as qb64pe's CONST prepass stores it: one slot of four is set, the rest stay 0 or
 * empty, so a redefinition compares against the slot of the new constant's kind (sema.c). */
enum { CK_STR, CK_INT, CK_UINT, CK_FLT };

typedef struct ConstVal {
    int cls;     /* the slot in use: 0 string, 1 signed, 2 unsigned, 3 float */
    int64_t i;
    uint64_t u;
    long double f;
    int tiny;    /* float: f is 0 from an underflowing literal of this sign (see ceval) */
    char *s;
    size_t len;
} ConstVal;

typedef struct Var {
    char *name;   /* upper case, no suffix */
    QType type;
    VarKind kind;
    int shared;   /* DIM SHARED: visible in every SUB and FUNCTION */
    int as_decl;  /* declared with AS (the name has no other type in its scope) */
    int fixlen;   /* STRING * n: n bytes of storage (a char array) per value; 0 for other variables */
    int deffix;   /* typed by _DEFINE ... AS STRING * n (not AS, not a suffix): n; a variable of its own beside NAME$; a parameter's LEN is n, its storage a string */
    char *cname;  /* C identifier */
    struct Expr *init;   /* VK_CONST: the value */
    ConstVal *cv;        /* VK_CONST: the folded value, NULL if it is not a simple constant expression */
    int ndims;           /* array: number of dimensions (-1: a parameter's, set by its first use); 0 scalar */
    int is_static;       /* array with constant bounds, allocated once (docs/adr/0011-arrays.md) */
    struct Expr **bounds; /* static array: lower (NULL: 0) and upper bound per dimension */
    struct Udt *udt;     /* QT_UDT: the TYPE */
    int persist;         /* STATIC local: kept across calls (C static storage) */
    int varptr;          /* VARPTR$ names it */
    int open;            /* STATIC name(): an array that a DIM or REDIM of the procedure allocates */
    struct Proc *opened_in; /* a SHARED array that STATIC name() of this procedure names */
    int passed;          /* array: a statement passes it whole, as name(), to a SUB or FUNCTION */
    struct Proc *owner;  /* SUB/FUNCTION of a local, parameter, result or local CONST */
    struct Var *next;
} Var;

/* A label (or line number) in the module or in one SUB/FUNCTION. */
typedef struct Label {
    char *name;
    int line;
    int used;      /* a GOTO or RESUME jumps to it */
    int err_target; /* RETURN label (ADR-1087) or ON GOTO/GOSUB can jump to it with an error pending, handled there */
    int handler;   /* ON ERROR GOTO number (1-based), 0 if none */
    size_t data_pos; /* offset in the DATA stream where RESTORE to it reads */
    int emitted;     /* the emitter has written it: a GOTO to it now jumps backward */
    struct Label *next;
} Label;

struct Proc;
struct Builtin;

typedef struct Expr {
    ExprKind kind;
    int line;
    int paren;        /* written in parentheses (passed by value) */
    /* EX_NUM / EX_STR */
    int is_int;
    int64_t ival;
    QType lit_type;
    char *ctext;      /* non-integer literal, C spelling */
    int big;          /* integer literal above INT64_MAX: 1, above UINT64_MAX: 2 (see parse_atom) */
    int wide;         /* such a literal qbooster cannot type (qb64pe's C++ reads it as __int128): 1, negated: 2 */
    const char *littext; /* such a literal as written */
    int negated;      /* integer literal written after a unary minus (see negate in parser.c) */
    char *text;       /* string bytes; name for EX_VAR / EX_CALL */
    size_t len;
    char suffix[8];
    QType deft;       /* EX_VAR / EX_CALL: the type DEFxxx or _DEFINE gives the name here (QT_NONE: SINGLE) */
    /* EX_UNARY / EX_BINARY */
    Op op;
    struct Expr *a, *b;
    /* EX_CALL; also an EX_VAR that sema finds to be a call */
    struct Expr **args;
    int nargs;
    /* annotations (sema) */
    Var *var;
    const struct Builtin *bi;  /* builtin function */
    struct Proc *proc;         /* user FUNCTION */
    QType qt;
    CType ct;
    Conv conv_a, conv_b;
    int round_result;          /* EX_BINARY: qbr() of the result (_OFFSET * float, _OFFSET /) */
    DivForm div_form;          /* EX_BINARY \ and MOD: how the division is written (sema.c div_form) */
    Conv *arg_conv;            /* per-argument conversions (user FUNCTION calls) */
    int *arg_ref;              /* per-argument: passed by reference */
    int passed;                /* builtin: bit mask of the optional arguments given */
    int has_args;              /* EX_FIELD, and a call in an expression: written with parentheses */
    /* EX_FIELD */
    struct Field *field;       /* sema: the element */
    struct Udt *udt;           /* sema: the TYPE of a QT_UDT value */
    int fixlen;                /* sema: a STRING * n variable, array element or element: n */
    QType as_type;             /* _MEMGET(m, off, type): the type named last */
    /* emitter: the C temporary holding this operand when it is evaluated
     * ahead of its siblings (docs/adr/1129-operand-evaluation-order.md) */
    char *evtmp;
    /* emitter: a subscript evaluated and checked ahead of the statement that takes the element's
     * address, and the C temporary holding it, counted from 0 (docs/adr/1822-element-address-last.md) */
    int held;
    char *subtmp;
} Expr;

typedef struct Stmt Stmt;

typedef struct {
    Stmt **v;
    int n, cap;
} Block;

typedef struct {
    Expr *e;
    int sep; /* 0, ';' or ',' following the item */
} PrintItem;

typedef struct {
    char *name;
    char suffix[8];
    QType deft;    /* the type DEFxxx or _DEFINE gives the name here (QT_NONE: SINGLE) */
    QType as_type; /* QT_NONE without AS */
    int fixlen;    /* STRING * n: n (literal), else 0 */
    char *fixname; /* STRING * NAME: the CONST's name (sema resolves it to fixlen) */
    char *udt_name; /* AS a TYPE (as_type QT_UDT) */
    struct Udt *udt; /* sema */
    int line;
    int ndims;     /* array: number of dimensions; 0 scalar */
    Expr **bounds; /* array: lower (NULL: 0) and upper bound per dimension */
    struct Var *var; /* sema: the array */
    struct Expr *member; /* REDIM of an array element of a TYPE: the element, without subscripts */
} DimDecl;

/* An element of a TYPE. Array elements have constant bounds; the first
 * subscript varies fastest, as in arrays. */
typedef struct Field {
    char *name;
    QType type;
    struct Udt *udt;              /* QT_UDT: the nested TYPE */
    int ndims;                    /* 0 for a scalar */
    int64_t lb[AST_MAX_DIMS], n[AST_MAX_DIMS];
    int64_t count;                /* number of values (1 for a scalar) */
    int fixlen;                   /* STRING * n: n bytes per value */
    char *cname;
} Field;

/* TYPE ... END TYPE (docs/adr/0017-types-and-static.md) */
typedef struct Udt {
    char *name;      /* upper case */
    int line;
    DimDecl *decls;  /* the elements as written */
    int ndecls;
    /* sema */
    Field *fields;
    int nfields;
    int resolved;
    int resolving;   /* sema is resolving it: a TYPE that needs itself is used before its definition */
    int has_strings; /* a STRING anywhere inside: init, free and copy are not plain memory */
    int builtin;     /* _MEM: defined by the runtime (qbrt_mem), no C struct is emitted */
    int fileio;      /* GET/PUT of a value: 1 packed into bytes (PUT), 2 unpacked (GET); emit makes those functions */
    int layout;      /* _MEM or _OFFSET relies on the C struct being qb64pe's packed layout: emit asserts its size */
    char *cname;
    struct Udt *next;
} Udt;

/* One CASE clause item: a value, a range (TO) or a comparison (IS op). */
typedef struct {
    int kind;   /* 0 value, 1 range, 2 IS */
    Op op;      /* for IS */
    Expr *a, *b;
    Expr *c1, *c2;  /* sema: the comparisons with the selector */
} CaseItem;

typedef struct {
    CaseItem *items;
    int nitems;    /* 0 for CASE ELSE */
    Block body;
    int line;
} CaseClause;

struct StmtDef;

typedef enum {
    ST_PRINT, ST_ASSIGN, ST_DIM, ST_IF, ST_FOR, ST_END, ST_SYSTEM, ST_STOP,
    ST_CALL,     /* SUB call */
    ST_LABEL, ST_GOTO,
    ST_DO,       /* DO/LOOP and WHILE/WEND */
    ST_SELECT,
    ST_EXIT,     /* EXIT DO/FOR/SUB/FUNCTION, and _CONTINUE (EXIT_CONTINUE) */
    ST_CONST,
    ST_ONERROR, ST_RESUME,
    ST_GOSUB,    /* label in st->label; st->uid is the return point number */
    ST_RETURN,   /* RETURN [label] */
    ST_ON,       /* ON value GOTO/GOSUB labels: one ST_GOTO/ST_GOSUB per label in targets */
    ST_TYPE,     /* TYPE ... END TYPE: udt */
    ST_SHARED,   /* SHARED in a SUB or FUNCTION: decls (ndims -1 for name()) */
    ST_EXT      /* a statement from a group's StmtDef table (ext.h) */
} StmtKind;

enum { EXIT_DO, EXIT_FOR, EXIT_SUB, EXIT_FUNCTION, EXIT_CONTINUE };

struct Stmt {
    StmtKind kind;
    int line;
    /* ST_PRINT (and PRINT #: file in a); with USING, ufmt is the format
     * and the items from ufirst on are its values */
    PrintItem *items;
    int nitems;
    Expr *ufmt;
    int ufirst;
    /* ST_ASSIGN: target is an EX_VAR */
    Expr *target, *value;
    /* ST_DIM (REDIM: mode 1; STATIC: static_decl), ST_CONST (value per decl in args) */
    DimDecl *decls;
    int ndecls;
    int shared;
    int preserve;    /* REDIM _PRESERVE */
    /* every statement: the $DYNAMIC and OPTION BASE state it was written under */
    int dyn, base;
    /* sema: implicit arrays created by this statement under $DYNAMIC; allocated before it runs */
    struct Var **implicit;
    int nimplicit;
    int static_decl;
    QType as_type;   /* ST_EXT: the type after AS (_MEMPUT, _MEMFILL) */
    Udt *udt;        /* ST_TYPE */
    /* ST_IF: nconds condition/block pairs, then an optional else block */
    Expr **conds;
    int *cond_lines; /* the IF's and each ELSEIF's line */
    Block *blocks;
    int nconds;
    Block *else_block;
    /* ST_FOR */
    Expr *var, *start, *limit, *step;
    Block *body;     /* ST_FOR, ST_DO; ST_SELECT: labels before the first CASE, or NULL */
    int uid;
    int exit_used;   /* an EXIT jumps to this loop's end */
    int continue_used; /* a _CONTINUE jumps to this loop's next iteration */
    /* ST_DO: cond_pos 0 none, 1 at DO, 2 at LOOP; until: UNTIL instead of WHILE */
    Expr *cond;
    int cond_pos, until;
    int loop_line;   /* ST_DO of DO ... LOOP: the LOOP line */
    /* ST_CALL / ST_EXT / ST_CONST: name and arguments */
    char *name;
    Expr **args;
    int nargs;
    struct Proc *proc;
    Conv *arg_conv;
    int *arg_ref;
    /* ST_LABEL / ST_GOTO / ST_ONERROR / ST_RESUME: label name ("" for none) */
    char *label;
    int resume_next;
    int resume_retry; /* RESUME or RESUME 0: run the failing statement again */
    Stmt **targets; /* ST_ON; mode 1 for GOSUB */
    int ntargets;
    Label *lab;     /* sema: the label */
    int in_proc;     /* the statement is inside a SUB/FUNCTION */
    /* ST_SELECT */
    Expr *sel;
    Var *sel_var;    /* sema: the selector's temporary */
    CaseClause *cases;
    int ncases;
    /* ST_EXIT: EXIT_*; target loop */
    int exit_kind;
    Stmt *target_loop;
    /* ST_EXT */
    const struct StmtDef *def;
    int mode;        /* statement-specific; ST_SELECT: 1 for SELECT EVERYCASE */
    Expr *a, *b;     /* statement-specific */
    int own_order;   /* sema: the emit hook orders the operands itself (hold_stmt in emit.c) */
    /* conversion for assignment-like stores */
    Conv conv_value;
};

typedef struct {
    char *name;
    char suffix[8];
    QType type;
    int line;
    int is_array;    /* name() */
    char *udt_name;  /* AS a TYPE (type QT_UDT) */
    Udt *udt;        /* sema */
    Var *var;
    int byval;       /* BYVAL (DECLARE LIBRARY only) */
    int deffix;      /* a name typed by _DEFINE ... AS STRING * n or declared AS STRING * n: n (type is QT_STRING) */
    char *fixname;   /* AS STRING * NAME (a CONST): resolved into deffix by sema (param_fix) */
} Param;

typedef struct Proc {
    char *name;      /* upper case, no suffix */
    int is_func;
    int all_static;  /* SUB ... STATIC: every local is kept across calls */
    QType ret;       /* FUNCTION result type */
    int retfix;      /* the name is typed by _DEFINE ... AS STRING * n: n (ret is QT_STRING); the result is n bytes */
    Param *params;
    int nparams;
    Block body;
    int line;
    char *cname;
    /* declared in DECLARE LIBRARY: no body; calls go to the runtime's shim (libshim.h) */
    char *lib;       /* the library name, or NULL */
    int lib_unnamed; /* declared in a DECLARE LIBRARY without a name (lib is "") */
    char *lib_cname; /* the C name: the ALIAS, else the SUB or FUNCTION name */
    int lib_alias;   /* lib_cname came from ALIAS (matched exactly) */
    char *lib_rt;    /* runtime function, without the runtime prefix and "lib_" */
    /* sema */
    Var *locals;    /* parameters, result and locals, in order */
    struct Var **shares; /* module variables its SHARED statements name, from there on */
    char *share_as;  /* per share: named with AS, so its name needs no suffix here */
    int nshares;
    Var *result;     /* FUNCTION result variable */
    Label *labels;
    int exit_used;
    int has_return;  /* a RETURN in it: its GOSUB return points are emitted */
    int uses_mem_lock; /* _MEM(variable) in it: it has a scope lock (sf_mem_lock) */
    struct Proc *next;
} Proc;

typedef struct {
    Block main;
    Proc *procs;
    Udt *udts;       /* TYPEs, in order of definition */
    int option_explicit;
    int console_only; /* $CONSOLE:ONLY, $CONSOLE or $ASSERTS:CONSOLE: the program has a console */
    int windowed;     /* $CONSOLE, $ASSERTS:CONSOLE, or no $CONSOLE at all: it has a window (docs/adr/1041-*.md) */
    int asserts;      /* $ASSERTS or $ASSERTS:CONSOLE: _ASSERT checks its condition */
    int screen_hide;  /* $SCREENHIDE */
    int resize;       /* $RESIZE: 0 OFF (or none), 1 ON, 2 STRETCH, 3 SMOOTH; the last one wins */
    /* sema */
    Var *globals;    /* module variables and every CONST, in order */
    Label *labels;   /* module-level labels */
    int nhandlers;   /* labels used by ON ERROR GOTO */
    Stmt **gosubs;   /* every GOSUB; its uid is the return point number, 1.. */
    int ngosubs;
    int main_has_return;
    /* DATA: the program's data stream in source order (lexer.c lex_data) */
    char *data;
    size_t ndata, data_cap;
    int uses_data;   /* sema: a READ or RESTORE exists, so the emitter writes the stream */
    int has_retry;   /* a RESUME (retry) exists: error checks can jump back to their statement */
} Program;

void block_push(Block *b, Stmt *s);

#endif
