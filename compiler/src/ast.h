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

typedef enum { EX_NUM, EX_STR, EX_VAR, EX_UNARY, EX_BINARY, EX_CALL } ExprKind;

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

typedef struct Var {
    char *name;   /* upper case, no suffix */
    QType type;
    char *cname;  /* C identifier */
    struct Var *next;
} Var;

typedef struct Expr {
    ExprKind kind;
    int line;
    /* EX_NUM / EX_STR */
    int is_int;
    int64_t ival;
    QType lit_type;
    char *ctext;      /* non-integer literal, C spelling */
    char *text;       /* string bytes; name for EX_VAR / EX_CALL */
    size_t len;
    char suffix[3];
    /* EX_UNARY / EX_BINARY */
    Op op;
    struct Expr *a, *b;
    /* EX_CALL */
    struct Expr **args;
    int nargs;
    /* annotations (sema) */
    Var *var;
    QType qt;
    CType ct;
    Conv conv_a, conv_b;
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
    char suffix[3];
    QType as_type; /* QT_NONE without AS */
    int line;
} DimDecl;

typedef enum { ST_PRINT, ST_ASSIGN, ST_DIM, ST_IF, ST_FOR, ST_END, ST_SYSTEM } StmtKind;

struct Stmt {
    StmtKind kind;
    int line;
    /* ST_PRINT */
    PrintItem *items;
    int nitems;
    /* ST_ASSIGN: target is an EX_VAR */
    Expr *target, *value;
    /* ST_DIM */
    DimDecl *decls;
    int ndecls;
    /* ST_IF: nconds condition/block pairs, then an optional else block */
    Expr **conds;
    Block *blocks;
    int nconds;
    Block *else_block;
    /* ST_FOR */
    Expr *var, *start, *limit, *step;
    Block *body;
    int uid;
    /* conversion for assignment-like stores */
    Conv conv_value;
};

typedef struct {
    Block main;
    int option_explicit;
    int console_only;
} Program;

void block_push(Block *b, Stmt *s);

#endif
