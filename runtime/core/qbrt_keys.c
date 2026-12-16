/*
 * The keyboard: the _KEYHIT queue and the _KEYDOWN table, fed by the
 * platform's key events (docs/adr/1055-*.md).
 *
 * qb64pe 4.5.0 on Linux gets keys from its freeglut: a KeyPress or
 * KeyRelease is looked up with XLookupString, a key that gives a character
 * goes to GLUT_key_ascii, any other to GLUT_key_special (freeglut_main.c,
 * fgPlatformProcessSingleEvent), and both call libqb's keydown/keyup. Losing
 * the focus releases the modifier keys (qb64_os_event_linux). This file
 * stands in for that chain:
 *   - x11_lookup: what XLookupString gives for a USB HID usage under the
 *     X server's default "us" keymap, the one the blessed cases ran with:
 *     the character (with shift, Caps Lock on letters only, and control
 *     applied as Xlib does), or the freeglut GLUT_KEY_* of a special key.
 *     Control with alt (and no shift) turns F1-F12 into XF86Switch_VT_n,
 *     and shift turns the alt keys into Meta_L and Meta_R, which freeglut
 *     ignores, so with shift held an alt key is neither pressed nor released
 *     (win_keydown). Shift with Tab gives ISO_Left_Tab, likewise ignored
 *     (win_keys_shift).
 *   - key_ascii, key_special: ports of GLUT_key_ascii and GLUT_key_special
 *     (internal/c/libqb.cpp, the CORE_FREEGLUT, non-macOS paths).
 *   - keydown, keyup: the _KEYHIT and keyheld parts of libqb's keydown and
 *     keyup, which are all a Linux build reaches for these keys: the Windows
 *     key paths (Alt+F4, Break, Pause) never get a code from freeglut.
 *   - keyheld*, func__keyhit, func__keydown: ports of the libqb functions of
 *     those names.
 * Covered by win_keys_hit, win_keys_shift, win_keys_ctrl_alt, win_keys_caps
 * and win_keydown. Keys outside the main block, the arrows, the
 * Home/End/PgUp/PgDn/Delete block, F1-F12 and the modifiers report nothing
 * yet.
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License.
 */
#include "qbrt.h"
#include "../platform.h"

#include <string.h>

#define VK 100000
#define QBK 200000
#define QBK_CHR0 13
enum { QBVK_RSHIFT = 303, QBVK_LSHIFT, QBVK_RCTRL, QBVK_LCTRL, QBVK_RALT, QBVK_LALT, QBVK_MODE = 313 };

/* freeglut's GLUT_KEY_* values (freeglut_std.h, freeglut_ext.h) */
enum {
    GK_F1 = 0x0001, GK_F12 = 0x000C, GK_LEFT = 0x0064, GK_UP, GK_RIGHT, GK_DOWN, GK_PAGE_UP, GK_PAGE_DOWN,
    GK_HOME, GK_END, GK_SHIFT_L = 0x0070, GK_SHIFT_R, GK_CTRL_L, GK_CTRL_R, GK_ALT_L, GK_ALT_R
};

/* --- keyheld: the keys down (libqb keyheld, keyheld_add, keyheld_remove) */

static uint32_t held[256];
static int n_held;

static int keyheld(uint32_t x) {
    for (int i = 0; i < n_held; i++)
        if (held[i] == x)
            return 1;
    return 0;
}

static void keyheld_add(uint32_t x) {
    if (keyheld(x) || n_held == (int)(sizeof held / sizeof held[0]))
        return;
    held[n_held++] = x;
}

static void keyheld_remove(uint32_t x) {
    for (int i = 0; i < n_held; i++)
        if (held[i] == x) {
            memmove(&held[i], &held[i + 1], (size_t)(n_held - i - 1) * sizeof held[0]);
            n_held--;
            return;
        }
}

/* --- the _KEYHIT queue: libqb's cyclic buffer of 8192, the oldest code
 * dropped when it is full */

static int32_t keyhit[8192];
static int keyhit_next, keyhit_nextfree;

static void keyhit_add(int32_t x) {
    int z = (keyhit_nextfree + 1) & 0x1FFF;
    if (z == keyhit_next)
        keyhit_next = (keyhit_next + 1) & 0x1FFF;
    keyhit[keyhit_nextfree] = x;
    keyhit_nextfree = z;
}

static void keydown(uint32_t x) {
    if (!x)
        x = QBK + QBK_CHR0;
    keyheld_add(x);
    keyhit_add((int32_t)x);
}

static void keyup(uint32_t x) {
    if (!x)
        x = QBK + QBK_CHR0;
    keyheld_remove(x);
    keyhit_add(-(int32_t)x);
}

/* --- GLUT_key_ascii and GLUT_key_special. mod is glutGetModifiers():
 * shift 1, control 2, alt 4. */

static void key_ascii(int key, int mod, int down) {
    if (mod & 2) {
        if (key == 10)
            key = 13;
        else if (key >= 1 && key <= 26)
            key = (mod & 1) ? key - 1 + 65 : key - 1 + 97;
    }
    if (key == 127) {
        if (down)
            keydown(0x5300);
        else
            keyup(0x5300);
        return;
    }
    if (down)
        keydown((uint32_t)key);
    else
        keyup((uint32_t)key);
}

static void key_special(int key, int down) {
    static const uint32_t fkeys[12] = {0x3B00, 0x3C00, 0x3D00, 0x3E00, 0x3F00, 0x4000,
                                       0x4100, 0x4200, 0x4300, 0x4400, 0x8500, 0x8600};
    uint32_t vk = 0;
    if (key >= GK_F1 && key <= GK_F12)
        vk = fkeys[key - GK_F1];
    switch (key) {
    case GK_LEFT: vk = 0x4B00; break;
    case GK_UP: vk = 0x4800; break;
    case GK_RIGHT: vk = 0x4D00; break;
    case GK_DOWN: vk = 0x5000; break;
    case GK_PAGE_UP: vk = 0x4900; break;
    case GK_PAGE_DOWN: vk = 0x5100; break;
    case GK_HOME: vk = 0x4700; break;
    case GK_END: vk = 0x4F00; break;
    case GK_SHIFT_L: vk = VK + QBVK_LSHIFT; break;
    case GK_SHIFT_R: vk = VK + QBVK_RSHIFT; break;
    case GK_CTRL_L: vk = VK + QBVK_LCTRL; break;
    case GK_CTRL_R: vk = VK + QBVK_RCTRL; break;
    case GK_ALT_L: vk = VK + QBVK_LALT; break;
    case GK_ALT_R: vk = VK + QBVK_RALT; break;
    }
    if (!vk)
        return;
    if (down)
        keydown(vk);
    else
        keyup(vk);
}

/* --- XLookupString under the "us" keymap ----------------------------------
 * For HID usages 0x04-0x38: the character unshifted and shifted; 0 for none
 * (0x32, the non-US hash key, is not on a US keyboard). */
static const char main_block[][2] = {
    {'a', 'A'}, {'b', 'B'}, {'c', 'C'}, {'d', 'D'}, {'e', 'E'}, {'f', 'F'}, {'g', 'G'}, {'h', 'H'},
    {'i', 'I'}, {'j', 'J'}, {'k', 'K'}, {'l', 'L'}, {'m', 'M'}, {'n', 'N'}, {'o', 'O'}, {'p', 'P'},
    {'q', 'Q'}, {'r', 'R'}, {'s', 'S'}, {'t', 'T'}, {'u', 'U'}, {'v', 'V'}, {'w', 'W'}, {'x', 'X'},
    {'y', 'Y'}, {'z', 'Z'}, {'1', '!'}, {'2', '@'}, {'3', '#'}, {'4', '$'}, {'5', '%'}, {'6', '^'},
    {'7', '&'}, {'8', '*'}, {'9', '('}, {'0', ')'}, {13, 13}, {27, 27}, {8, 8}, {9, 0},
    {' ', ' '}, {'-', '_'}, {'=', '+'}, {'[', '{'}, {']', '}'}, {'\\', '|'}, {0, 0}, {';', ':'},
    {'\'', '"'}, {'`', '~'}, {',', '<'}, {'.', '>'}, {'/', '?'},
};

/* Xlib's control mapping of a character (XLookupString with ControlMask). */
static int x11_control(int c) {
    if ((c >= '@' && c < 0x7F) || c == ' ')
        return c & 0x1F;
    if (c == '2')
        return 0;
    if (c >= '3' && c <= '7')
        return c - ('3' - 0x1B);
    if (c == '8')
        return 0x7F;
    if (c == '/')
        return '_' & 0x1F;
    return c;
}

/* Sets *ch (>= 0) to the character the key gives, or *special to a
 * GLUT_KEY_* (> 0); neither when freeglut would report nothing. */
static void x11_lookup(int usage, int mods, int *ch, int *special) {
    int shift = (mods & QBRT_MOD_SHIFT) != 0;
    *ch = -1;
    *special = 0;
    if (usage >= 0x04 && usage <= 0x38) {
        int c;
        if (usage <= 0x1D && (mods & QBRT_MOD_CAPS))
            shift = !shift;
        c = (unsigned char)main_block[usage - 0x04][shift];
        if (!c)
            return;
        *ch = (mods & QBRT_MOD_CTRL) ? x11_control(c) : c;
        return;
    }
    if (usage == 0x4C) {
        *ch = 0x7F;
        return;
    }
    if (usage >= 0x3A && usage <= 0x45) {
        if ((mods & (QBRT_MOD_CTRL | QBRT_MOD_ALT | QBRT_MOD_SHIFT)) != (QBRT_MOD_CTRL | QBRT_MOD_ALT))
            *special = GK_F1 + (usage - 0x3A);
        return;
    }
    if ((usage == 0xE2 || usage == 0xE6) && shift)
        return;
    switch (usage) {
    case 0x4A: *special = GK_HOME; break;
    case 0x4B: *special = GK_PAGE_UP; break;
    case 0x4D: *special = GK_END; break;
    case 0x4E: *special = GK_PAGE_DOWN; break;
    case 0x4F: *special = GK_RIGHT; break;
    case 0x50: *special = GK_LEFT; break;
    case 0x51: *special = GK_DOWN; break;
    case 0x52: *special = GK_UP; break;
    case 0xE0: *special = GK_CTRL_L; break;
    case 0xE1: *special = GK_SHIFT_L; break;
    case 0xE2: *special = GK_ALT_L; break;
    case 0xE4: *special = GK_CTRL_R; break;
    case 0xE5: *special = GK_SHIFT_R; break;
    case 0xE6: *special = GK_ALT_R; break;
    }
}

static void key_event(int usage, int down, int mods) {
    int ch, special;
    x11_lookup(usage, mods, &ch, &special);
    if (ch >= 0) {
        int mod = 0;
        if (mods & QBRT_MOD_SHIFT)
            mod |= 1;
        if (mods & QBRT_MOD_CTRL)
            mod |= 2;
        if (mods & QBRT_MOD_ALT)
            mod |= 4;
        key_ascii(ch, mod, down);
    } else if (special) {
        key_special(special, down);
    }
}

/* qb64_os_event_linux, FocusOut */
static void focus_out(void) {
    for (uint32_t key = VK + QBVK_RSHIFT; key <= VK + QBVK_MODE; key++)
        if (keyheld(key))
            keyup(key);
}

static void input_pump(void) {
    qbrt_input_event ev;
    qbrt_yield(QBRT_YIELD_POLL);
    while (qbrt_plat_poll_input(&ev)) {
        if (ev.type == QBRT_EV_KEY)
            key_event(ev.code, ev.value != 0, ev.mods);
        else if (ev.type == QBRT_EV_FOCUS && ev.value == 0)
            focus_out();
    }
}

int32_t qbrt_keydown(int32_t code) {
    if (code <= 0) { /* func__keydown */
        qbrt_error(5);
        return 0;
    }
    input_pump();
    return keyheld((uint32_t)code) ? -1 : 0;
}

int32_t qbrt_keyhit(void) {
    int32_t x;
    input_pump();
    if (keyhit_next == keyhit_nextfree)
        return 0;
    x = keyhit[keyhit_next];
    keyhit_next = (keyhit_next + 1) & 0x1FFF;
    return x;
}
