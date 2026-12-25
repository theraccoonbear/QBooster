/* The constants qb64pe 4.5.0 defines before the first line of every program
 * (internal/support/include/beforefirstline.bi): _TRUE and _FALSE, the relations,
 * _STR_*, _ASC_* with _CHR_*, and _KEY_*. An integer one is an _INTEGER64 CONST and a
 * string one a STRING CONST, and any numeric suffix converts as it does on a CONST
 * (conformance/builtin_const_*). */
#include "builtin_consts.h"

#include <string.h>

#define INT(N, V) {N, V, BC_INT, NULL, 0}
#define STR(N, S) {N, 0, BC_STR, S, sizeof(S) - 1}
/* a control or punctuation character: _ASC_name is its code and _CHR_name its byte */
#define CH(N, V) {"_ASC_" N, V, BC_INT, NULL, 0}, {"_CHR_" N, V, BC_CHAR, NULL, 1}

static const BuiltinConst table[] = {
    INT("_TRUE", -1), INT("_FALSE", 0),
    INT("_LESS", -1), INT("_EQUAL", 0), INT("_GREATER", 1),

    STR("_STR_EMPTY", ""),
    STR("_STR_CRLF", "\r\n"), STR("_STR_LF", "\n"),
#ifdef _WIN32
    STR("_STR_NAT_EOL", "\r\n"),
#else
    STR("_STR_NAT_EOL", "\n"),
#endif

    CH("NUL", 0), CH("SOH", 1), CH("STX", 2), CH("ETX", 3), CH("EOT", 4), CH("ENQ", 5),
    CH("ACK", 6), CH("BEL", 7), CH("BS", 8), CH("HT", 9), CH("LF", 10), CH("VT", 11),
    CH("FF", 12), CH("CR", 13), CH("SO", 14), CH("SI", 15), CH("DLE", 16), CH("DC1", 17),
    CH("DC2", 18), CH("DC3", 19), CH("DC4", 20), CH("NAK", 21), CH("SYN", 22), CH("ETB", 23),
    CH("CAN", 24), CH("EM", 25), CH("SUB", 26), CH("ESC", 27), CH("FS", 28), CH("GS", 29),
    CH("RS", 30), CH("US", 31), CH("DEL", 127),

    CH("SPACE", 32), CH("EXCLAMATION", 33), CH("QUOTE", 34), CH("HASH", 35), CH("DOLLAR", 36),
    CH("PERCENT", 37), CH("AMPERSAND", 38), CH("APOSTROPHE", 39), CH("LEFTBRACKET", 40),
    CH("RIGHTBRACKET", 41), CH("ASTERISK", 42), CH("PLUS", 43), CH("COMMA", 44), CH("MINUS", 45),
    CH("FULLSTOP", 46), CH("FORWARDSLASH", 47), CH("COLON", 58), CH("SEMICOLON", 59),
    CH("LESSTHAN", 60), CH("EQUAL", 61), CH("GREATERTHAN", 62), CH("QUESTION", 63),
    CH("ATSIGN", 64), CH("LEFTSQUAREBRACKET", 91), CH("BACKSLASH", 92),
    CH("RIGHTSQUAREBRACKET", 93), CH("CARET", 94), CH("UNDERSCORE", 95), CH("GRAVE", 96),
    CH("LEFTCURLYBRACKET", 123), CH("VERTICALBAR", 124), CH("RIGHTCURLYBRACKET", 125),
    CH("TILDE", 126),

    INT("_KEY_LSHIFT", 100304), INT("_KEY_RSHIFT", 100303),
    INT("_KEY_LCTRL", 100306), INT("_KEY_RCTRL", 100305),
    INT("_KEY_LALT", 100308), INT("_KEY_RALT", 100307),
    INT("_KEY_LAPPLE", 100310), INT("_KEY_RAPPLE", 100309),
    INT("_KEY_F1", 15104), INT("_KEY_F2", 15360), INT("_KEY_F3", 15616), INT("_KEY_F4", 15872),
    INT("_KEY_F5", 16128), INT("_KEY_F6", 16384), INT("_KEY_F7", 16640), INT("_KEY_F8", 16896),
    INT("_KEY_F9", 17152), INT("_KEY_F10", 17408), INT("_KEY_F11", 34048), INT("_KEY_F12", 34304),
    INT("_KEY_INSERT", 20992), INT("_KEY_DELETE", 21248),
    INT("_KEY_HOME", 18176), INT("_KEY_END", 20224),
    INT("_KEY_PAGEUP", 18688), INT("_KEY_PAGEDOWN", 20736),
    INT("_KEY_LEFT", 19200), INT("_KEY_RIGHT", 19712), INT("_KEY_UP", 18432), INT("_KEY_DOWN", 20480),
    INT("_KEY_BACKSPACE", 8), INT("_KEY_TAB", 9), INT("_KEY_ENTER", 13), INT("_KEY_ESC", 27),
};

const BuiltinConst *bconst_lookup(const char *name) {
    if (name[0] != '_')
        return NULL;
    for (size_t i = 0; i < sizeof table / sizeof table[0]; i++)
        if (!strcmp(table[i].name, name))
            return &table[i];
    return NULL;
}
