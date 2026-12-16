#ifndef QBOOSTER_LEXER_H
#define QBOOSTER_LEXER_H

#include <stddef.h>
#include <stdint.h>

#include "types.h"

typedef enum {
    TK_EOF = 0,
    TK_EOL,     /* end of a source line */
    TK_COLON,   /* statement separator */
    TK_IDENT,   /* name or keyword: text is upper case, suffix separate */
    TK_NUMBER,  /* numeric literal */
    TK_STRING,  /* string literal: text holds the bytes, len their count */
    TK_OP,      /* + - * / \ ^ = < > <= >= <> */
    TK_COMMA,
    TK_SEMI,
    TK_LPAREN,
    TK_RPAREN,
    TK_META,    /* $METACOMMAND (also '$ in a comment): text upper case, raw as written */
    TK_HASH,    /* '#' before a file number */
    TK_DATA,    /* the rest of a DATA statement: text/len are its data stream (qb64pe's layout) */
    TK_DOT      /* '.' between a name (or ')') and a TYPE element's name */
} TokKind;

typedef struct {
    TokKind kind;
    int line;       /* location: see LOC() in util.h */
    int line_start; /* first token of a source line (labels) */
    char *text;     /* identifier (upper case), operator, string bytes, meta */
    char *raw;      /* metacommand text as written */
    size_t len;     /* string literal length */
    char suffix[4]; /* identifier/number type suffix, "" if none */
    /* numbers */
    int is_int;     /* written without '.' or exponent */
    int64_t ival;   /* value of an integer literal */
    int big;        /* integer literal above INT64_MAX: 1, above UINT64_MAX: 2 (ival: its value mod 2^64) */
    QType lit_type; /* type qb64pe gives the literal */
    char *ctext;    /* C spelling of a non-integer literal */
} Token;

typedef struct {
    Token *toks;
    int n;
} TokenList;

/* Lexes the program in path (source file 0), splicing in '$INCLUDE files
 * and applying $IF/$ELSEIF/$ELSE/$END IF and $LET. */
TokenList lex_program(const char *path);

#endif
