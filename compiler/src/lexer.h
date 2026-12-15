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
    TK_META     /* $METACOMMAND (also '$ in a comment): text is upper case */
} TokKind;

typedef struct {
    TokKind kind;
    int line;
    char *text;     /* identifier (upper case), operator, string bytes, meta */
    size_t len;     /* string literal length */
    char suffix[3]; /* identifier/number type suffix, "" if none */
    /* numbers */
    int is_int;     /* written without '.' or exponent */
    int64_t ival;   /* value of an integer literal */
    QType lit_type; /* type qb64pe gives the literal */
    char *ctext;    /* C spelling of a non-integer literal */
} Token;

typedef struct {
    Token *toks;
    int n;
} TokenList;

TokenList lex_source(const char *src, size_t len);

#endif
