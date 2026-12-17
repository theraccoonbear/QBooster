#include "types.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int qt_is_float(QType t) {
    return t == QT_SINGLE || t == QT_DOUBLE || t == QT_FLOAT;
}

int qt_is_bit(QType t) {
    return (t > QT_BIT && t <= QT_BIT + 64) || (t > QT_UBIT && t <= QT_UBIT + 64);
}

int qt_bit_width(QType t) {
    return !qt_is_bit(t) ? 0 : t > QT_UBIT ? (int)(t - QT_UBIT) : (int)(t - QT_BIT);
}

QType qt_bit(int n, int is_unsigned) {
    return (QType)((is_unsigned ? QT_UBIT : QT_BIT) + n);
}

int qt_is_int(QType t) {
    if (qt_is_bit(t))
        return 1;
    switch (t) {
    case QT_INTEGER:
    case QT_LONG:
    case QT_INT64:
    case QT_BYTE:
    case QT_UBYTE:
    case QT_UINTEGER:
    case QT_ULONG:
    case QT_UINT64:
    case QT_OFFSET:
    case QT_UOFFSET: return 1;
    default: return 0;
    }
}

int qt_is_unsigned(QType t) {
    return t == QT_UBYTE || t == QT_UINTEGER || t == QT_ULONG || t == QT_UINT64 || t == QT_UOFFSET ||
           (qt_is_bit(t) && t > QT_UBIT);
}

int qt_is_offset(QType t) {
    return t == QT_OFFSET || t == QT_UOFFSET;
}

int ct_is_int(CType t) {
    return t == CT_INT || t == CT_UINT || t == CT_LLONG || t == CT_ULLONG;
}

int qt_bits(QType t) {
    if (qt_is_bit(t))
        return qt_bit_width(t);
    switch (t) {
    case QT_BYTE:
    case QT_UBYTE: return 8;
    case QT_INTEGER:
    case QT_UINTEGER: return 16;
    case QT_LONG:
    case QT_ULONG: return 32;
    case QT_INT64:
    case QT_UINT64:
    case QT_OFFSET:
    case QT_UOFFSET: return 64;
    case QT_SINGLE: return 32;
    case QT_DOUBLE: return 64;
    case QT_FLOAT: return 256;
    default: return 0;
    }
}

const char *qt_name(QType t) {
    if (qt_is_bit(t)) {
        static char buf[4][32];
        static int k;
        k = (k + 1) & 3;
        int n = qt_bit_width(t);
        snprintf(buf[k], sizeof buf[k], "%s_BIT", qt_is_unsigned(t) ? "_UNSIGNED " : "");
        if (n > 1)
            snprintf(buf[k] + strlen(buf[k]), sizeof buf[k] - strlen(buf[k]), " * %d", n);
        return buf[k];
    }
    switch (t) {
    case QT_INTEGER: return "INTEGER";
    case QT_LONG: return "LONG";
    case QT_INT64: return "_INTEGER64";
    case QT_SINGLE: return "SINGLE";
    case QT_DOUBLE: return "DOUBLE";
    case QT_FLOAT: return "_FLOAT";
    case QT_STRING: return "STRING";
    case QT_BYTE: return "_BYTE";
    case QT_UBYTE: return "_UNSIGNED _BYTE";
    case QT_UINTEGER: return "_UNSIGNED INTEGER";
    case QT_ULONG: return "_UNSIGNED LONG";
    case QT_UINT64: return "_UNSIGNED _INTEGER64";
    case QT_OFFSET: return "_OFFSET";
    case QT_UOFFSET: return "_UNSIGNED _OFFSET";
    case QT_UDT: return "a TYPE";
    default: return "?";
    }
}

/* A _BIT * n variable is an int32 or uint32 up to 32 bits, else an int64 or uint64, as
 * qb64pe declares it (conformance/bit_*). */
const char *qt_ctype(QType t) {
    if (qt_is_bit(t))
        return qt_bit_width(t) <= 32 ? (qt_is_unsigned(t) ? "uint32_t" : "int32_t")
                                     : (qt_is_unsigned(t) ? "uint64_t" : "int64_t");
    switch (t) {
    case QT_INTEGER: return "int16_t";
    case QT_LONG: return "int32_t";
    case QT_INT64: return "int64_t";
    case QT_SINGLE: return "float";
    case QT_DOUBLE: return "double";
    case QT_FLOAT: return "long double";
    case QT_BYTE: return "int8_t";
    case QT_UBYTE: return "uint8_t";
    case QT_UINTEGER: return "uint16_t";
    case QT_ULONG: return "uint32_t";
    case QT_UINT64: return "uint64_t";
    case QT_OFFSET: return "int64_t";
    case QT_UOFFSET: return "uint64_t";
    default: return "?";
    }
}

char qt_code(QType t) {
    if (qt_is_bit(t))
        return qt_is_unsigned(t) ? 'v' : 'b'; /* the width follows in names (sema.c) */
    switch (t) {
    case QT_INTEGER: return 'I';
    case QT_LONG: return 'L';
    case QT_INT64: return 'Q';
    case QT_SINGLE: return 'S';
    case QT_DOUBLE: return 'D';
    case QT_FLOAT: return 'F';
    case QT_STRING: return 'T';
    case QT_BYTE: return 'B';
    case QT_UBYTE: return 'C';
    case QT_UINTEGER: return 'J';
    case QT_ULONG: return 'M';
    case QT_UINT64: return 'U';
    case QT_OFFSET: return 'O';
    case QT_UOFFSET: return 'P';
    case QT_UDT: return 'R';
    default: return 'X';
    }
}

CType qt_value_ctype(QType t) {
    if (qt_is_bit(t))
        return qt_bit_width(t) <= 32 ? (qt_is_unsigned(t) ? CT_UINT : CT_INT)
                                     : (qt_is_unsigned(t) ? CT_ULLONG : CT_LLONG);
    switch (t) {
    case QT_BYTE:
    case QT_UBYTE:
    case QT_INTEGER:
    case QT_UINTEGER:
    case QT_LONG: return CT_INT;
    case QT_ULONG: return CT_UINT;
    case QT_INT64:
    case QT_OFFSET: return CT_LLONG;
    case QT_UINT64:
    case QT_UOFFSET: return CT_ULLONG;
    case QT_SINGLE: return CT_FLOAT;
    case QT_DOUBLE: return CT_DOUBLE;
    case QT_FLOAT: return CT_LDOUBLE;
    default: return CT_STR;
    }
}

QType qt_from_suffix(const char *s) {
    if (!*s) return QT_NONE;
    if (s[0] == '`' || (s[0] == '~' && s[1] == '`')) {
        const char *d = s + (s[0] == '~' ? 2 : 1);
        int n = *d ? atoi(d) : 1;
        return n >= 1 && n <= 64 ? qt_bit(n, s[0] == '~') : QT_NONE;
    }
    if (!strcmp(s, "%")) return QT_INTEGER;
    if (!strcmp(s, "&")) return QT_LONG;
    if (!strcmp(s, "&&")) return QT_INT64;
    if (!strcmp(s, "!")) return QT_SINGLE;
    if (!strcmp(s, "#")) return QT_DOUBLE;
    if (!strcmp(s, "##")) return QT_FLOAT;
    if (!strcmp(s, "$")) return QT_STRING;
    if (!strcmp(s, "%%")) return QT_BYTE;
    if (!strcmp(s, "~%%")) return QT_UBYTE;
    if (!strcmp(s, "~%")) return QT_UINTEGER;
    if (!strcmp(s, "~&")) return QT_ULONG;
    if (!strcmp(s, "~&&")) return QT_UINT64;
    if (!strcmp(s, "%&")) return QT_OFFSET;
    if (!strcmp(s, "~%&")) return QT_UOFFSET;
    return QT_NONE;
}

QType qt_from_name(const char *u) {
    if (!strcmp(u, "INTEGER")) return QT_INTEGER;
    if (!strcmp(u, "LONG")) return QT_LONG;
    if (!strcmp(u, "_INTEGER64")) return QT_INT64;
    if (!strcmp(u, "SINGLE")) return QT_SINGLE;
    if (!strcmp(u, "DOUBLE")) return QT_DOUBLE;
    if (!strcmp(u, "_FLOAT")) return QT_FLOAT;
    if (!strcmp(u, "STRING")) return QT_STRING;
    if (!strcmp(u, "_BYTE")) return QT_BYTE;
    if (!strcmp(u, "_OFFSET")) return QT_OFFSET;
    return QT_NONE;
}

QType qt_unsigned_of(QType t) {
    switch (t) {
    case QT_BYTE: return QT_UBYTE;
    case QT_INTEGER: return QT_UINTEGER;
    case QT_LONG: return QT_ULONG;
    case QT_INT64: return QT_UINT64;
    case QT_OFFSET: return QT_UOFFSET;
    default: return QT_NONE;
    }
}
