/* QB types and the C types of emitted expressions. */
#ifndef QBOOSTER_TYPES_H
#define QBOOSTER_TYPES_H

/* QB-level type of a value. The formatter used by PRINT/STR$ and the
 * conversions qb64pe applies depend on it. */
typedef enum {
    QT_NONE = 0,
    QT_INTEGER, /* 16-bit, suffix %  */
    QT_LONG,    /* 32-bit, suffix &  */
    QT_INT64,   /* _INTEGER64, suffix && */
    QT_SINGLE,  /* suffix !, the default */
    QT_DOUBLE,  /* suffix #  */
    QT_FLOAT,   /* _FLOAT (long double), suffix ## */
    QT_STRING,  /* suffix $  */
    QT_UDT      /* a TYPE; which one is in the Var's or Expr's udt */
} QType;

/* C type of an emitted expression after C's usual promotions. qb64pe emits
 * C++ whose arithmetic happens in these types, so qbooster tracks them to pick
 * the same library calls (floorf vs floor vs floorl, ...). Ordered by rank. */
typedef enum { CT_INT = 1, CT_LLONG, CT_FLOAT, CT_DOUBLE, CT_LDOUBLE, CT_STR } CType;

int qt_is_float(QType t);
int qt_is_int(QType t);
int qt_bits(QType t);           /* 16, 32, 64, 32, 64, 256 as qb64pe counts */
const char *qt_name(QType t);   /* "INTEGER", ... */
const char *qt_ctype(QType t);  /* C storage type of a variable */
char qt_code(QType t);          /* one letter used in mangled names */
CType qt_value_ctype(QType t);  /* C type of a variable's value in an expression */
QType qt_from_suffix(const char *suffix); /* "" -> QT_NONE */
QType qt_from_name(const char *upper);    /* "INTEGER" -> QT_INTEGER, else QT_NONE */

#endif
