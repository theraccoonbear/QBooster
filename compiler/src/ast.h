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
    OP_NOT, OP_NEG
} Op;

typedef enum {
    EX_NUM, EX_STR, EX_VAR, EX_UNARY, EX_BINARY, EX_CALL,
    EX_INDEX  /* array element: var, args (sema turns an EX_CALL into one) */
} ExprKind;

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

typedef struct Var {
    char *name;   /* upper case, no suffix */
    QType type;
    VarKind kind;
    int shared;   /* DIM SHARED: visible in every SUB and FUNCTION */
    int as_decl;  /* declared with AS (the name has no other type in its scope) */
    int fixlen;   /* STRING * n: n bytes of storage (a char array); 0 for other variables */
    char *cname;  /* C identifier */
    struct Expr *init;   /* VK_CONST: the value */
    int ndims;           /* array: number of dimensions (-1: a parameter's, set by its first use); 0 scalar */
    int is_static;       /* array with constant bounds, allocated once (docs/adr/0011-arrays.md) */
    struct Expr **bounds; /* static array: lower (NULL: 0) and upper bound per dimension */
    struct Proc *owner;  /* SUB/FUNCTION of a local, parameter, result or local CONST */
    struct Var *next;
} Var;

/* A label (or line number) in the module or in one SUB/FUNCTION. */
typedef struct Label {
    char *name;
    int line;
    int used;      /* a GOTO or RESUME jumps to it */
    int handler;   /* ON ERROR GOTO number (1-based), 0 if none */
    size_t data_pos; /* offset in the DATA stream where RESTORE to it reads */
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
    char *text;       /* string bytes; name for EX_VAR / EX_CALL */
    size_t len;
    char suffix[4];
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
    Conv *arg_conv;            /* per-argument conversions (user FUNCTION calls) */
    int *arg_ref;              /* per-argument: passed by reference */
    int passed;                /* builtin: bit mask of the optional arguments given */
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
    char suffix[4];
    QType as_type; /* QT_NONE without AS */
    int fixlen;    /* STRING * n: n (literal), else 0 */
    char *fixname; /* STRING * NAME: the CONST's name (sema resolves it to fixlen) */
    int line;
    int ndims;     /* array: number of dimensions; 0 scalar */
    Expr **bounds; /* array: lower (NULL: 0) and upper bound per dimension */
    struct Var *var; /* sema: the array */
} DimDecl;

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
    ST_PRINT, ST_ASSIGN, ST_DIM, ST_IF, ST_FOR, ST_END, ST_SYSTEM,
    ST_CALL,     /* SUB call */
    ST_LABEL, ST_GOTO,
    ST_DO,       /* DO/LOOP and WHILE/WEND */
    ST_SELECT,
    ST_EXIT,     /* EXIT DO/FOR/SUB/FUNCTION */
    ST_CONST,
    ST_ONERROR, ST_RESUME,
    ST_GOSUB,    /* label in st->label; st->uid is the return point number */
    ST_RETURN,   /* RETURN [label] */
    ST_EXT       /* a statement from a group's StmtDef table (ext.h) */
} StmtKind;

enum { EXIT_DO, EXIT_FOR, EXIT_SUB, EXIT_FUNCTION };

struct Stmt {
    StmtKind kind;
    int line;
    /* ST_PRINT (and PRINT #: file in a) */
    PrintItem *items;
    int nitems;
    /* ST_ASSIGN: target is an EX_VAR */
    Expr *target, *value;
    /* ST_DIM (REDIM: mode 1), ST_CONST (value per decl in args) */
    DimDecl *decls;
    int ndecls;
    int shared;
    int preserve;    /* REDIM _PRESERVE */
    /* every statement: the $DYNAMIC and OPTION BASE state it was written under */
    int dyn, base;
    /* sema: implicit arrays created by this statement under $DYNAMIC; allocated before it runs */
    struct Var **implicit;
    int nimplicit;
    /* ST_IF: nconds condition/block pairs, then an optional else block */
    Expr **conds;
    Block *blocks;
    int nconds;
    Block *else_block;
    /* ST_FOR */
    Expr *var, *start, *limit, *step;
    Block *body;
    int uid;
    int exit_used;   /* an EXIT jumps to this loop's end */
    /* ST_DO: cond_pos 0 none, 1 at DO, 2 at LOOP; until: UNTIL instead of WHILE */
    Expr *cond;
    int cond_pos, until;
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
    Label *lab;      /* sema: the label */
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
    int mode;        /* statement-specific */
    Expr *a, *b;     /* statement-specific */
    /* conversion for assignment-like stores */
    Conv conv_value;
};

typedef struct {
    char *name;
    char suffix[4];
    QType type;
    int line;
    int is_array;    /* name() */
    Var *var;
} Param;

typedef struct Proc {
    char *name;      /* upper case, no suffix */
    int is_func;
    QType ret;       /* FUNCTION result type */
    Param *params;
    int nparams;
    Block body;
    int line;
    char *cname;
    /* sema */
    Var *locals;     /* parameters, result and locals, in order */
    Var *result;     /* FUNCTION result variable */
    Label *labels;
    int exit_used;
    int has_return;  /* a RETURN in it: its GOSUB return points are emitted */
    struct Proc *next;
} Proc;

typedef struct {
    Block main;
    Proc *procs;
    int option_explicit;
    int console_only;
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
} Program;

void block_push(Block *b, Stmt *s);

#endif
