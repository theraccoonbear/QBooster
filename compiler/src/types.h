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
    QT_BYTE,    /* _BYTE, suffix %% */
    QT_UBYTE,   /* _UNSIGNED _BYTE, suffix ~%% */
    QT_UINTEGER,/* _UNSIGNED INTEGER, suffix ~% */
    QT_ULONG,   /* _UNSIGNED LONG, suffix ~& */
    QT_UINT64,  /* _UNSIGNED _INTEGER64, suffix ~&& */
    QT_OFFSET,  /* _OFFSET, suffix %& (64-bit: ADR-0014) */
    QT_UOFFSET, /* _UNSIGNED _OFFSET, suffix ~%& */
    QT_UDT,     /* a TYPE; which one is in the Var's or Expr's udt */
    /* _BIT * n and _UNSIGNED _BIT * n, n from 1 to 64: QT_BIT + n and QT_UBIT + n
     * (suffixes `n and ~`n; qt_bit(), qt_is_bit(), qt_bit_width()) */
    QT_BIT = 0x100,
    QT_UBIT = 0x200,
    /* _DEFINE ... AS STRING * n names a QT_STRING typed by its letter, which qb64pe's symbol $n
     * keeps apart from `$`: the pseudo type QT_DEFFIX + n stands for it in a default type
     * (Expr.deft, DimDecl.deft, Param.type, Proc.ret) and in variable lookups, and is decoded
     * to QT_STRING with Var.deffix = n when a Var is made (deft_fixlen(), deft_type()) */
    QT_DEFFIX = 0x40000000
} QType;

#define QB_DEFFIX_MAX 999999999
static inline QType deft_fix(int n) { return (QType)(QT_DEFFIX + n); }
static inline int deft_fixlen(QType t) { return t > QT_DEFFIX ? (int)(t - QT_DEFFIX) : 0; }
static inline QType deft_type(QType t) { return t > QT_DEFFIX ? QT_STRING : t; }

/* C type of an emitted expression after C's usual promotions. qb64pe emits
 * C++ whose arithmetic happens in these types, so qbooster tracks them to pick
 * the same library calls (floorf vs floor vs floorl, ...). Ordered by rank:
 * the larger of two integer C types is the one C's usual arithmetic
 * conversions give (int, unsigned int, long long, unsigned long long). */
typedef enum { CT_INT = 1, CT_UINT, CT_LLONG, CT_ULLONG, CT_FLOAT, CT_DOUBLE, CT_LDOUBLE, CT_STR } CType;

int qt_is_float(QType t);
int qt_is_int(QType t);
int qt_is_unsigned(QType t);
int qt_is_offset(QType t);
int ct_is_int(CType t);
int qt_bits(QType t);           /* 16, 32, 64, 32, 64, 256 as qb64pe counts; _BYTE 8 */
const char *qt_name(QType t);   /* "INTEGER", ... */
const char *qt_ctype(QType t);  /* C storage type of a variable */
char qt_code(QType t);          /* one letter used in mangled names */
CType qt_value_ctype(QType t);  /* C type of a variable's value in an expression */
QType qt_from_suffix(const char *suffix); /* "" -> QT_NONE */
QType qt_from_name(const char *upper);    /* "INTEGER" -> QT_INTEGER, else QT_NONE */
QType qt_unsigned_of(QType t);            /* _UNSIGNED t, or QT_NONE */
QType qt_bit(int n, int is_unsigned);     /* _BIT * n, n from 1 to 64 */
int qt_is_bit(QType t);
int qt_bit_width(QType t);                /* n of _BIT * n, else 0 */

#endif
