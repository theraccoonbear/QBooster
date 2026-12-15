#ifndef QBOOSTER_PARSER_H
#define QBOOSTER_PARSER_H

#include "ast.h"
#include "lexer.h"

Program *parse_program(TokenList *toks);

#endif
