#include "types.h"

#include <string.h>

int qt_is_float(QType t) {
    return t == QT_SINGLE || t == QT_DOUBLE || t == QT_FLOAT;
}

int qt_is_int(QType t) {
    return t == QT_INTEGER || t == QT_LONG || t == QT_INT64;
}

int qt_bits(QType t) {
    switch (t) {
    case QT_INTEGER: return 16;
    case QT_LONG: return 32;
    case QT_INT64: return 64;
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
    case QT_UDT: return 'U';
    default: return 'X';
    }
}

CType qt_value_ctype(QType t) {
    switch (t) {
    case QT_INTEGER:
    case QT_LONG: return CT_INT;
    case QT_INT64: return CT_LLONG;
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
    return QT_NONE;
}
