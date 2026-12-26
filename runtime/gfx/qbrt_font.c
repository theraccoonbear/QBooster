/*
 * Fonts: _MAPUNICODE, _FONTWIDTH, _FONTHEIGHT, _LOADFONT and _FREEFONT.
 *
 * Port of codepage437_to_unicode16, sub__mapunicode, func__mapunicode,
 * func__fontwidth, func__fontheight, the argument checks of func__loadfont
 * and sub__freefont in QB64-PE 4.5.0 internal/c/libqb.cpp.
 *
 * The built-in fonts 8, 14 and 16 (and the 40-column 9, 15 and 17) are the
 * only fonts. A font file that can be read is not loaded: qb64pe renders it
 * with FreeType, which the runtime does not have (#336), so _LOADFONT of one
 * reports "not implemented". Everything that needs no font file matches
 * qb64pe: an empty name, a missing or unreadable file and a bad size give
 * the failure results, and no handle of 32 or more is ever valid.
 *
 * The code page table is what qb64pe uses to turn a CP437 character into
 * Unicode when it draws a character with a loaded font and when it turns a
 * typed Unicode character back into a key. Neither exists here yet, so the
 * table is readable and settable (_MAPUNICODE) and nothing else reads it;
 * the built-in fonts draw the character by its CP437 code.
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License:
 *
 * Permission is hereby granted, free of charge, to any person obtaining a
 * copy of this software and associated documentation files (the
 * "Software"), to deal in the Software without restriction, including
 * without limitation the rights to use, copy, modify, merge, publish,
 * distribute, sublicense, and/or sell copies of the Software, and to permit
 * persons to whom the Software is furnished to do so, subject to the
 * following conditions: The above copyright notice and this permission
 * notice shall be included in all copies or substantial portions of the
 * Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
 */
#include "qbrt_gfx_internal.h"
#include "../core/qbrt.h"

#include <ctype.h>
#include <stdlib.h>
#include <string.h>

/* libqb's INVALID_FONT_HANDLE */
#define INVALID_FONT_HANDLE 0

/* libqb's codepage437_to_unicode16 */
static uint16_t cp437_to_unicode[256] = {
    0x0000, 0x263A, 0x263B, 0x2665, 0x2666, 0x2663, 0x2660, 0x2022, 0x25D8, 0x25CB, 0x25D9, 0x2642, 0x2640, 0x266A, 0x266B, 0x263C,
    0x25BA, 0x25C4, 0x2195, 0x203C, 0x00B6, 0x00A7, 0x25AC, 0x21A8, 0x2191, 0x2193, 0x2192, 0x2190, 0x221F, 0x2194, 0x25B2, 0x25BC,
    0x0020, 0x0021, 0x0022, 0x0023, 0x0024, 0x0025, 0x0026, 0x0027, 0x0028, 0x0029, 0x002A, 0x002B, 0x002C, 0x002D, 0x002E, 0x002F,
    0x0030, 0x0031, 0x0032, 0x0033, 0x0034, 0x0035, 0x0036, 0x0037, 0x0038, 0x0039, 0x003A, 0x003B, 0x003C, 0x003D, 0x003E, 0x003F,
    0x0040, 0x0041, 0x0042, 0x0043, 0x0044, 0x0045, 0x0046, 0x0047, 0x0048, 0x0049, 0x004A, 0x004B, 0x004C, 0x004D, 0x004E, 0x004F,
    0x0050, 0x0051, 0x0052, 0x0053, 0x0054, 0x0055, 0x0056, 0x0057, 0x0058, 0x0059, 0x005A, 0x005B, 0x005C, 0x005D, 0x005E, 0x005F,
    0x0060, 0x0061, 0x0062, 0x0063, 0x0064, 0x0065, 0x0066, 0x0067, 0x0068, 0x0069, 0x006A, 0x006B, 0x006C, 0x006D, 0x006E, 0x006F,
    0x0070, 0x0071, 0x0072, 0x0073, 0x0074, 0x0075, 0x0076, 0x0077, 0x0078, 0x0079, 0x007A, 0x007B, 0x007C, 0x007D, 0x007E, 0x2302,
    0x00C7, 0x00FC, 0x00E9, 0x00E2, 0x00E4, 0x00E0, 0x00E5, 0x00E7, 0x00EA, 0x00EB, 0x00E8, 0x00EF, 0x00EE, 0x00EC, 0x00C4, 0x00C5,
    0x00C9, 0x00E6, 0x00C6, 0x00F4, 0x00F6, 0x00F2, 0x00FB, 0x00F9, 0x00FF, 0x00D6, 0x00DC, 0x00A2, 0x00A3, 0x00A5, 0x20A7, 0x0192,
    0x00E1, 0x00ED, 0x00F3, 0x00FA, 0x00F1, 0x00D1, 0x00AA, 0x00BA, 0x00BF, 0x2310, 0x00AC, 0x00BD, 0x00BC, 0x00A1, 0x00AB, 0x00BB,
    0x2591, 0x2592, 0x2593, 0x2502, 0x2524, 0x2561, 0x2562, 0x2556, 0x2555, 0x2563, 0x2551, 0x2557, 0x255D, 0x255C, 0x255B, 0x2510,
    0x2514, 0x2534, 0x252C, 0x251C, 0x2500, 0x253C, 0x255E, 0x255F, 0x255A, 0x2554, 0x2569, 0x2566, 0x2560, 0x2550, 0x256C, 0x2567,
    0x2568, 0x2564, 0x2565, 0x2559, 0x2558, 0x2552, 0x2553, 0x256B, 0x256A, 0x2518, 0x250C, 0x2588, 0x2584, 0x258C, 0x2590, 0x2580,
    0x03B1, 0x00DF, 0x0393, 0x03C0, 0x03A3, 0x03C3, 0x00B5, 0x03C4, 0x03A6, 0x0398, 0x03A9, 0x03B4, 0x221E, 0x03C6, 0x03B5, 0x2229,
    0x2261, 0x00B1, 0x2265, 0x2264, 0x2320, 0x2321, 0x00F7, 0x2248, 0x00B0, 0x2219, 0x00B7, 0x221A, 0x207F, 0x00B2, 0x25A0, 0x00A0
};

/* sub__mapunicode */
void qbrt_mapunicode(int32_t unicode, int32_t ascii) {
    if (qbrt_new_error)
        return;
    if (unicode < 0 || unicode > 65535) {
        qbrt_error(5);
        return;
    }
    if (ascii < 0 || ascii > 255) {
        qbrt_error(5);
        return;
    }
    cp437_to_unicode[ascii] = (uint16_t)unicode;
}

/* func__mapunicode */
int32_t qbrt_mapunicode_get(int32_t ascii) {
    if (qbrt_new_error)
        return 0;
    if (ascii < 0 || ascii > 255) {
        qbrt_error(5);
        return 0;
    }
    return cp437_to_unicode[ascii];
}

/* func__fontwidth, func__fontheight: with a handle only 8, 14 and 16 are
 * valid here (no font of 32 or more exists); without one the write page's. */
static int32_t font_of(int32_t f, int32_t passed) {
    qbrt_gfx_init();
    if (!passed)
        return (int32_t)qbrt_gfx_wp()->font;
    if (f == 8 || f == 14 || f == 16)
        return f;
    qbrt_error(258);
    return -1;
}

int32_t qbrt_fontwidth(int32_t f, int32_t passed) {
    if (qbrt_new_error)
        return 0;
    f = font_of(f, passed);
    return f < 0 ? 0 : qbrt_gfx_fontwidth((uint32_t)f);
}

int32_t qbrt_fontheight(int32_t f, int32_t passed) {
    if (qbrt_new_error)
        return 0;
    f = font_of(f, passed);
    return f < 0 ? 0 : qbrt_gfx_fontheight((uint32_t)f);
}

/* func__loadfont: the requirements string's flags are read but only MEMORY
 * matters before the font data itself would be parsed. passed: 1 = the
 * requirements, 2 = the font index. */
int32_t qbrt_loadfont(qbrt_str *name, int32_t size, qbrt_str *req, int32_t index, int32_t passed) {
    int memory = 0;
    unsigned char *file = NULL;
    size_t len = 0;
    (void)index;
    if (qbrt_new_error || !name->len)
        return INVALID_FONT_HANDLE;
    if (size < 1) {
        qbrt_error(5);
        return INVALID_FONT_HANDLE;
    }
    if ((passed & 1) && req->len) {
        int32_t i, k;
        static const char word[] = "MEMORY";
        for (i = 0; i + 6 <= req->len && !memory; i++) {
            for (k = 0; k < 6; k++)
                if (toupper((unsigned char)req->chr[i + k]) != word[k])
                    break;
            memory = k == 6;
        }
    }
    if (!memory) {
        char *path = qbrt_gfx_fixed_path(name);
        file = qbrt_gfx_read_file(path, &len);
        free(path);
        free(file);
        /* an empty file has no font in it (conformance/gfx_loadfont_free) */
        if (!file || !len)
            return INVALID_FONT_HANDLE;
    }
    qbrt_unimplemented("_LOADFONT of a readable font file (font rendering, #336)");
    return INVALID_FONT_HANDLE;
}

/* sub__freefont: no handle of 32 or more names a loaded font */
void qbrt_freefont(int32_t f) {
    (void)f;
    if (qbrt_new_error)
        return;
    qbrt_error(258);
}
