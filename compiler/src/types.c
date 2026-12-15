#include "types.h"

#include <string.h>

int qt_is_float(QType t) {
    return t == QT_SINGLE || t == QT_DOUBLE || t == QT_FLOAT;
}

int qt_is_int(QType t) {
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
    return t == QT_UBYTE || t == QT_UINTEGER || t == QT_ULONG || t == QT_UINT64 || t == QT_UOFFSET;
}

int qt_is_offset(QType t) {
    return t == QT_OFFSET || t == QT_UOFFSET;
}

int ct_is_int(CType t) {
    return t == CT_INT || t == CT_UINT || t == CT_LLONG || t == CT_ULLONG;
}

int qt_bits(QType t) {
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

const char *qt_ctype(QType t) {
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
