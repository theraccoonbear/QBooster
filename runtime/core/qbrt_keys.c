/*
 * The keyboard: the _KEYHIT queue, the _KEYDOWN table and the INKEY$
 * buffer, fed by the platform's key events (docs/adr/1055-*.md); the input
 * pump that also hands mouse events to qbrt_mouse.c.
 *
 * qb64pe 4.5.0 on Linux gets keys from its freeglut: a KeyPress or
 * KeyRelease is looked up with XLookupString, a key that gives a character
 * goes to GLUT_key_ascii, any other to GLUT_key_special (freeglut_main.c,
 * fgPlatformProcessSingleEvent), and both call libqb's keydown/keyup. Losing
 * the focus releases the modifier keys (qb64_os_event_linux). This file
 * stands in for that chain:
 *   - x11_lookup: what XLookupString gives for a USB HID usage under the
 *     X server's default "us" keymap with the "keypad" symbols, the one the
 *     blessed cases ran with: the character (with shift, Caps Lock on
 *     letters only, the keypad's digits only with Num Lock on and no shift,
 *     and control applied as Xlib does except on the keypad's operators,
 *     whose key type consumes control), or the freeglut GLUT_KEY_* of a
 *     special key. The key left of z (pc105) gives < and >. Print, Scroll
 *     Lock, Pause, the Super keys and Menu give nothing freeglut reports
 *     (win_keyboard_*). Control with alt (and no shift) turns F1-F12 into
 *     XF86Switch_VT_n, and shift turns the alt keys into Meta_L and Meta_R,
 *     which freeglut ignores, so with shift held an alt key is neither
 *     pressed nor released (win_keydown). Shift with Tab gives ISO_Left_Tab,
 *     likewise ignored (win_keys_shift). Num Lock, Caps Lock, keypad 5 and
 *     the keypad's Delete (Num Lock off) give keys GLUT_key_special has no
 *     code for (win_keypad).
 *   - key_ascii, key_special: ports of GLUT_key_ascii and GLUT_key_special
 *     (internal/c/libqb.cpp, the CORE_FREEGLUT, non-macOS paths).
 *   - keydown, keyup: libqb's keydown and keyup as far as a Linux build
 *     reaches them: the held list, Alt+Enter (win_alt_enter), the _KEYHIT
 *     buffer, the INKEY$ buffer through scancode_lookup and the insert mode
 *     Insert toggles. The keypad VK codes, Break, Pause and ON KEY are never
 *     reached from freeglut's codes or not implemented.
 *   - keyheld*, func__keyhit, func__keydown, qbs_inkey, sub__keyclear:
 *     ports of the libqb functions of those names.
 * Covered by win_keys_hit, win_keys_shift, win_keys_ctrl_alt, win_keys_caps,
 * win_keydown, win_inkey, win_keypad, win_keyclear, win_alt_enter,
 * keyclear_range and win_keyboard_* (every key of a pc105 keyboard with no
 * modifier, shift, control and alt).
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License.
 */
#include "qbrt.h"
#include "../platform.h"

#include <stdlib.h>
#include <string.h>

#define VK 100000
#define QBK 200000
#define QBK_CHR0 13
#define QBK_INSERT_MODE 12
enum { QBVK_RSHIFT = 303, QBVK_LSHIFT, QBVK_RCTRL, QBVK_LCTRL, QBVK_RALT, QBVK_LALT, QBVK_MODE = 313 };

/* freeglut's GLUT_KEY_* values (freeglut_std.h, freeglut_ext.h) */
enum {
    GK_F1 = 0x0001, GK_F12 = 0x000C, GK_LEFT = 0x0064, GK_UP, GK_RIGHT, GK_DOWN, GK_PAGE_UP, GK_PAGE_DOWN,
    GK_HOME, GK_END, GK_INSERT, GK_SHIFT_L = 0x0070, GK_SHIFT_R, GK_CTRL_L, GK_CTRL_R, GK_ALT_L, GK_ALT_R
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

/* --- the INKEY$ buffer: the BIOS keyboard buffer libqb keeps at cmem
 * 0x41A-0x43D, 16 two-byte slots from offset 30 to 60, head and tail
 * offsets, one slot always free: it holds 15 keys and drops later ones
 * (win_keyclear) */

static uint8_t bios[64];
static int bios_head = 30, bios_tail = 30;

static void bios_add(int b1, int b2) {
    int i3 = bios_tail + 2;
    if (i3 == 62)
        i3 = 30;
    if (bios_head == i3)
        return;
    bios[bios_tail] = (uint8_t)b1;
    bios[bios_tail + 1] = (uint8_t)b2;
    bios_tail = i3;
}

/* scancode_lookup (libqb.cpp), the rows a Linux build reaches and the
 * columns it reads: scancode, then the value alone, with shift, with
 * control and with alt; a value of 0 there means the key cannot be entered.
 * A value above 255 is CHR$(0) + CHR$(value >> 8). */
typedef struct {
    uint8_t scancode;
    uint16_t v[4];
} scan_row;

/* rows 0-127: keydown's x <= 255 path */
static const scan_row scan_ascii[128] = {
    {0, {0, 0, 0, 0}},                         /*   0 */
    {0, {0, 0, 0, 0}},                         /*   1 */
    {0, {0, 0, 0, 0}},                         /*   2 */
    {0, {0, 0, 0, 0}},                         /*   3 */
    {0, {0, 0, 0, 0}},                         /*   4 */
    {0, {0, 0, 0, 0}},                         /*   5 */
    {0, {0, 0, 0, 0}},                         /*   6 */
    {0, {0, 0, 0, 0}},                         /*   7 */
    {0x0E, {0x08, 0x08, 0x7F, 0x0E00}},        /*   8 Bksp */
    {0x0F, {0x09, 0x0F00, 0x9400, 0}},         /*   9 Tab */
    {0, {0, 0, 0, 0}},                         /*  10 */
    {0, {0, 0, 0, 0}},                         /*  11 */
    {0, {0, 0, 0, 0}},                         /*  12 */
    {0x1C, {0x0D, 0x0D, 0x0A, 0}},             /*  13 enter */
    {0, {0, 0, 0, 0}},                         /*  14 */
    {0, {0, 0, 0, 0}},                         /*  15 */
    {0, {0, 0, 0, 0}},                         /*  16 */
    {0, {0, 0, 0, 0}},                         /*  17 */
    {0, {0, 0, 0, 0}},                         /*  18 */
    {0, {0, 0, 0, 0}},                         /*  19 */
    {0, {0, 0, 0, 0}},                         /*  20 */
    {0, {0, 0, 0, 0}},                         /*  21 */
    {0, {0, 0, 0, 0}},                         /*  22 */
    {0, {0, 0, 0, 0}},                         /*  23 */
    {0, {0, 0, 0, 0}},                         /*  24 */
    {0, {0, 0, 0, 0}},                         /*  25 */
    {0, {0, 0, 0, 0}},                         /*  26 */
    {0x01, {0x1B, 0x1B, 0x1B, 0}},             /*  27 Esc */
    {0, {0, 0, 0, 0}},                         /*  28 */
    {0, {0, 0, 0, 0}},                         /*  29 */
    {0, {0, 0, 0, 0}},                         /*  30 */
    {0, {0, 0, 0, 0}},                         /*  31 */
    {0x39, {0x20, 0x20, 0x20, 0}},             /*  32 space */
    {0x02, {0x21, 0x21, 0, 0x7800}},           /*  33 ! */
    {0x28, {0x22, 0x22, 0, 0x2800}},           /*  34 " */
    {0x04, {0x23, 0x23, 0, 0x7A00}},           /*  35 # */
    {0x05, {0x24, 0x24, 0, 0x7B00}},           /*  36 $ */
    {0x06, {0x25, 0x25, 0, 0x7C00}},           /*  37 % */
    {0x08, {0x26, 0x26, 0, 0x7E00}},           /*  38 & */
    {0x28, {0x27, 0x27, 0, 0x2800}},           /*  39 ' */
    {0x0A, {0x28, 0x28, 0, 0x8000}},           /*  40 ( */
    {0x0B, {0x29, 0x29, 0, 0x8100}},           /*  41 ) */
    {0x09, {0x2A, 0x2A, 0, 0x7F00}},           /*  42 * */
    {0x0D, {0x2B, 0x2B, 0, 0x8300}},           /*  43 + */
    {0x33, {0x2C, 0x2C, 0, 0x3300}},           /*  44 , */
    {0x0C, {0x2D, 0x2D, 0x1F, 0x8200}},        /*  45 - */
    {0x34, {0x2E, 0x2E, 0, 0x3400}},           /*  46 . */
    {0x35, {0x2F, 0x2F, 0, 0x3500}},           /*  47 / */
    {0x0B, {0x30, 0x30, 0, 0x8100}},           /*  48 0 */
    {0x02, {0x31, 0x31, 0, 0x7800}},           /*  49 1 */
    {0x03, {0x32, 0x32, 0x0300, 0x7900}},      /*  50 2 */
    {0x04, {0x33, 0x33, 0, 0x7A00}},           /*  51 3 */
    {0x05, {0x34, 0x34, 0, 0x7B00}},           /*  52 4 */
    {0x06, {0x35, 0x35, 0, 0x7C00}},           /*  53 5 */
    {0x07, {0x36, 0x36, 0x1E, 0x7D00}},        /*  54 6 */
    {0x08, {0x37, 0x37, 0, 0x7E00}},           /*  55 7 */
    {0x09, {0x38, 0x38, 0, 0x7F00}},           /*  56 8 */
    {0x0A, {0x39, 0x39, 0, 0x8000}},           /*  57 9 */
    {0x27, {0x3A, 0x3A, 0, 0x2700}},           /*  58 : */
    {0x27, {0x3B, 0x3B, 0, 0x2700}},           /*  59 ; */
    {0x33, {0x3C, 0x3C, 0, 0x3300}},           /*  60 < */
    {0x0D, {0x3D, 0x3D, 0, 0x8300}},           /*  61 = */
    {0x34, {0x3E, 0x3E, 0, 0x3400}},           /*  62 > */
    {0x35, {0x3F, 0x3F, 0, 0x3500}},           /*  63 ? */
    {0x03, {0x40, 0x40, 0x0300, 0x7900}},      /*  64 @ */
    {0x1E, {0x41, 0x41, 0x01, 0x1E00}},        /*  65 A */
    {0x30, {0x42, 0x42, 0x02, 0x3000}},        /*  66 B */
    {0x2E, {0x43, 0x43, 0x03, 0x2E00}},        /*  67 C */
    {0x20, {0x44, 0x44, 0x04, 0x2000}},        /*  68 D */
    {0x12, {0x45, 0x45, 0x05, 0x1200}},        /*  69 E */
    {0x21, {0x46, 0x46, 0x06, 0x2100}},        /*  70 F */
    {0x22, {0x47, 0x47, 0x07, 0x2200}},        /*  71 G */
    {0x23, {0x48, 0x48, 0x08, 0x2300}},        /*  72 H */
    {0x17, {0x49, 0x49, 0x09, 0x1700}},        /*  73 I */
    {0x24, {0x4A, 0x4A, 0x0A, 0x2400}},        /*  74 J */
    {0x25, {0x4B, 0x4B, 0x0B, 0x2500}},        /*  75 K */
    {0x26, {0x4C, 0x4C, 0x0C, 0x2600}},        /*  76 L */
    {0x32, {0x4D, 0x4D, 0x0D, 0x3200}},        /*  77 M */
    {0x31, {0x4E, 0x4E, 0x0E, 0x3100}},        /*  78 N */
    {0x18, {0x4F, 0x4F, 0x0F, 0x1800}},        /*  79 O */
    {0x19, {0x50, 0x50, 0x10, 0x1900}},        /*  80 P */
    {0x10, {0x51, 0x51, 0x11, 0x1000}},        /*  81 Q */
    {0x13, {0x52, 0x52, 0x12, 0x1300}},        /*  82 R */
    {0x1F, {0x53, 0x53, 0x13, 0x1F00}},        /*  83 S */
    {0x14, {0x54, 0x54, 0x14, 0x1400}},        /*  84 T */
    {0x16, {0x55, 0x55, 0x15, 0x1600}},        /*  85 U */
    {0x2F, {0x56, 0x56, 0x16, 0x2F00}},        /*  86 V */
    {0x11, {0x57, 0x57, 0x17, 0x1100}},        /*  87 W */
    {0x2D, {0x58, 0x58, 0x18, 0x2D00}},        /*  88 X */
    {0x15, {0x59, 0x59, 0x19, 0x1500}},        /*  89 Y */
    {0x2C, {0x5A, 0x5A, 0x1A, 0x2C00}},        /*  90 Z */
    {0x1A, {0x5B, 0x5B, 0x1B, 0x1A00}},        /*  91 [ */
    {0x2B, {0x5C, 0x5C, 0x1C, 0x2B00}},        /*  92 \ */
    {0x1B, {0x5D, 0x5D, 0x1D, 0x1B00}},        /*  93 ] */
    {0x07, {0x5E, 0x5E, 0x1E, 0x7D00}},        /*  94 ^ */
    {0x0C, {0x5F, 0x5F, 0x1F, 0x8200}},        /*  95 _ */
    {0x29, {0x60, 0x60, 0, 0x2900}},           /*  96 ` */
    {0x1E, {0x61, 0x61, 0x01, 0x1E00}},        /*  97 a */
    {0x30, {0x62, 0x62, 0x02, 0x3000}},        /*  98 b */
    {0x2E, {0x63, 0x63, 0x03, 0x2E00}},        /*  99 c */
    {0x20, {0x64, 0x64, 0x04, 0x2000}},        /* 100 d */
    {0x12, {0x65, 0x65, 0x05, 0x1200}},        /* 101 e */
    {0x21, {0x66, 0x66, 0x06, 0x2100}},        /* 102 f */
    {0x22, {0x67, 0x67, 0x07, 0x2200}},        /* 103 g */
    {0x23, {0x68, 0x68, 0x08, 0x2300}},        /* 104 h */
    {0x17, {0x69, 0x69, 0x09, 0x1700}},        /* 105 i */
    {0x24, {0x6A, 0x6A, 0x0A, 0x2400}},        /* 106 j */
    {0x25, {0x6B, 0x6B, 0x0B, 0x2500}},        /* 107 k */
    {0x26, {0x6C, 0x6C, 0x0C, 0x2600}},        /* 108 l */
    {0x32, {0x6D, 0x6D, 0x0D, 0x3200}},        /* 109 m */
    {0x31, {0x6E, 0x6E, 0x0E, 0x3100}},        /* 110 n */
    {0x18, {0x6F, 0x6F, 0x0F, 0x1800}},        /* 111 o */
    {0x19, {0x70, 0x70, 0x10, 0x1900}},        /* 112 p */
    {0x10, {0x71, 0x71, 0x11, 0x1000}},        /* 113 q */
    {0x13, {0x72, 0x72, 0x12, 0x1300}},        /* 114 r */
    {0x1F, {0x73, 0x73, 0x13, 0x1F00}},        /* 115 s */
    {0x14, {0x74, 0x74, 0x14, 0x1400}},        /* 116 t */
    {0x16, {0x75, 0x75, 0x15, 0x1600}},        /* 117 u */
    {0x2F, {0x76, 0x76, 0x16, 0x2F00}},        /* 118 v */
    {0x11, {0x77, 0x77, 0x17, 0x1100}},        /* 119 w */
    {0x2D, {0x78, 0x78, 0x18, 0x2D00}},        /* 120 x */
    {0x15, {0x79, 0x79, 0x19, 0x1500}},        /* 121 y */
    {0x2C, {0x7A, 0x7A, 0x1A, 0x2C00}},        /* 122 z */
    {0x1A, {0x7B, 0x7B, 0x1B, 0x1A00}},        /* 123 { */
    {0x2B, {0x7C, 0x7C, 0x1C, 0x2B00}},        /* 124 | */
    {0x1B, {0x7D, 0x7D, 0x1D, 0x1B00}},        /* 125 } */
    {0x29, {0x7E, 0x7E, 0, 0x2900}},           /* 126 ~ */
    {0, {0, 0, 0, 0}},                         /* 127 */
};

/* rows 256 + 0x3B to 256 + 0x86: keydown's two-byte path, by the code's
 * high byte */
#define SCAN_HI_FIRST 0x3B
static const scan_row scan_hi[0x86 - SCAN_HI_FIRST + 1] = {
    {0x3B, {0x3B00, 0x5400, 0x5E00, 0x6800}},  /* 0x3B F1 */
    {0x3C, {0x3C00, 0x5500, 0x5F00, 0x6900}},  /* 0x3C F2 */
    {0x3D, {0x3D00, 0x5600, 0x6000, 0x6A00}},  /* 0x3D F3 */
    {0x3E, {0x3E00, 0x5700, 0x6100, 0x6B00}},  /* 0x3E F4 */
    {0x3F, {0x3F00, 0x5800, 0x6200, 0x6C00}},  /* 0x3F F5 */
    {0x40, {0x4000, 0x5900, 0x6300, 0x6D00}},  /* 0x40 F6 */
    {0x41, {0x4100, 0x5A00, 0x6400, 0x6E00}},  /* 0x41 F7 */
    {0x42, {0x4200, 0x5B00, 0x6500, 0x6F00}},  /* 0x42 F8 */
    {0x43, {0x4300, 0x5C00, 0x6600, 0x7000}},  /* 0x43 F9 */
    {0x44, {0x4400, 0x5D00, 0x6700, 0x7100}},  /* 0x44 F10 */
    {0, {0, 0, 0, 0}},                         /* 0x45 */
    {0, {0, 0, 0, 0}},                         /* 0x46 */
    {0x47, {0x4700, 0x4700, 0x7700, 0x9700}},  /* 0x47 home */
    {0x48, {0x4800, 0x4800, 0x8D00, 0x9800}},  /* 0x48 up */
    {0x49, {0x4900, 0x4900, 0x8400, 0x9900}},  /* 0x49 pgup */
    {0, {0, 0, 0, 0}},                         /* 0x4A */
    {0x4B, {0x4B00, 0x4B00, 0x7300, 0x9B00}},  /* 0x4B left */
    {0, {0, 0, 0, 0}},                         /* 0x4C */
    {0x4D, {0x4D00, 0x4D00, 0x7400, 0x9D00}},  /* 0x4D right */
    {0, {0, 0, 0, 0}},                         /* 0x4E */
    {0x4F, {0x4F00, 0x4F00, 0x7500, 0x9F00}},  /* 0x4F end */
    {0x50, {0x5000, 0x5000, 0x9100, 0xA000}},  /* 0x50 down */
    {0x51, {0x5100, 0x5100, 0x7600, 0xA100}},  /* 0x51 pgdn */
    {0x52, {0x5200, 0x5200, 0x9200, 0xA200}},  /* 0x52 ins */
    {0x53, {0x5300, 0x5300, 0x9300, 0xA300}},  /* 0x53 del */
    {0, {0, 0, 0, 0}},                         /* 0x54 */
    {0, {0, 0, 0, 0}},                         /* 0x55 */
    {0, {0, 0, 0, 0}},                         /* 0x56 */
    {0, {0, 0, 0, 0}},                         /* 0x57 */
    {0, {0, 0, 0, 0}},                         /* 0x58 */
    {0, {0, 0, 0, 0}},                         /* 0x59 */
    {0, {0, 0, 0, 0}},                         /* 0x5A */
    {0, {0, 0, 0, 0}},                         /* 0x5B */
    {0, {0, 0, 0, 0}},                         /* 0x5C */
    {0, {0, 0, 0, 0}},                         /* 0x5D */
    {0, {0, 0, 0, 0}},                         /* 0x5E */
    {0, {0, 0, 0, 0}},                         /* 0x5F */
    {0, {0, 0, 0, 0}},                         /* 0x60 */
    {0, {0, 0, 0, 0}},                         /* 0x61 */
    {0, {0, 0, 0, 0}},                         /* 0x62 */
    {0, {0, 0, 0, 0}},                         /* 0x63 */
    {0, {0, 0, 0, 0}},                         /* 0x64 */
    {0, {0, 0, 0, 0}},                         /* 0x65 */
    {0, {0, 0, 0, 0}},                         /* 0x66 */
    {0, {0, 0, 0, 0}},                         /* 0x67 */
    {0, {0, 0, 0, 0}},                         /* 0x68 */
    {0, {0, 0, 0, 0}},                         /* 0x69 */
    {0, {0, 0, 0, 0}},                         /* 0x6A */
    {0, {0, 0, 0, 0}},                         /* 0x6B */
    {0, {0, 0, 0, 0}},                         /* 0x6C */
    {0, {0, 0, 0, 0}},                         /* 0x6D */
    {0, {0, 0, 0, 0}},                         /* 0x6E */
    {0, {0, 0, 0, 0}},                         /* 0x6F */
    {0, {0, 0, 0, 0}},                         /* 0x70 */
    {0, {0, 0, 0, 0}},                         /* 0x71 */
    {0, {0, 0, 0, 0}},                         /* 0x72 */
    {0, {0, 0, 0, 0}},                         /* 0x73 */
    {0, {0, 0, 0, 0}},                         /* 0x74 */
    {0, {0, 0, 0, 0}},                         /* 0x75 */
    {0, {0, 0, 0, 0}},                         /* 0x76 */
    {0, {0, 0, 0, 0}},                         /* 0x77 */
    {0, {0, 0, 0, 0}},                         /* 0x78 */
    {0, {0, 0, 0, 0}},                         /* 0x79 */
    {0, {0, 0, 0, 0}},                         /* 0x7A */
    {0, {0, 0, 0, 0}},                         /* 0x7B */
    {0, {0, 0, 0, 0}},                         /* 0x7C */
    {0, {0, 0, 0, 0}},                         /* 0x7D */
    {0, {0, 0, 0, 0}},                         /* 0x7E */
    {0, {0, 0, 0, 0}},                         /* 0x7F */
    {0, {0, 0, 0, 0}},                         /* 0x80 */
    {0, {0, 0, 0, 0}},                         /* 0x81 */
    {0, {0, 0, 0, 0}},                         /* 0x82 */
    {0, {0, 0, 0, 0}},                         /* 0x83 */
    {0, {0, 0, 0, 0}},                         /* 0x84 */
    {0x57, {0x8500, 0x8500, 0x8900, 0x8B00}},  /* 0x85 F11 */
    {0x58, {0x8600, 0x8600, 0x8A00, 0x8C00}},  /* 0x86 F12 */
};

/* The scancode_lookup column keydown picks: alt over control over shift. */
static int table_column(void) {
    if (keyheld(VK + QBVK_RALT) || keyheld(VK + QBVK_LALT))
        return 3;
    if (keyheld(VK + QBVK_RCTRL) || keyheld(VK + QBVK_LCTRL))
        return 2;
    if (keyheld(VK + QBVK_RSHIFT) || keyheld(VK + QBVK_LSHIFT))
        return 1;
    return 0;
}

/* keydown's INKEY$ part for a code of 255 or less */
static void bios_ascii(uint32_t x) {
    int b1 = (int)x, b2 = 0;
    const scan_row *r = x < 128 ? &scan_ascii[x] : NULL;
    if (r && r->scancode) {
        int z = r->v[table_column()];
        b2 = r->scancode;
        if (!z)
            return;
        if (z & 0xFF00) {
            b1 = 0;
            b2 = z >> 8;
        } else {
            b1 = z;
        }
    }
    bios_add(b1, b2);
}

/* keydown's INKEY$ part for a two-byte code (and insert mode) */
static void bios_two_byte(uint32_t x, int insert_held) {
    int hi = (int)(x >> 8), b1 = 0, b2 = hi;
    const scan_row *r = hi >= SCAN_HI_FIRST && hi - SCAN_HI_FIRST < (int)(sizeof scan_hi / sizeof scan_hi[0])
                            ? &scan_hi[hi - SCAN_HI_FIRST]
                            : NULL;
    if (r && r->v[0]) {
        int col = table_column(), z;
        if (x == 0x5200 && !insert_held && col == 0) {
            if (keyheld(QBK + QBK_INSERT_MODE))
                keyheld_remove(QBK + QBK_INSERT_MODE);
            else
                keyheld_add(QBK + QBK_INSERT_MODE);
        }
        z = r->v[col];
        if (!z)
            return;
        if (z & 0xFF00) {
            b1 = 0;
            b2 = z >> 8;
        } else {
            b1 = z;
            b2 = r->scancode;
        }
    }
    bios_add(b1, b2);
}

/* libqb's sleep_break: set by every key press (keydown's key_handled), so
 * that SLEEP ends (win_sleep_key). */
static int sleep_break;

static void keydown(uint32_t x) {
    int insert_held = 0;
    if (!x)
        x = QBK + QBK_CHR0;
    if (x == 0x5200)
        insert_held = keyheld(0x5200);
    keyheld_add(x);
    if (x == 13 && (keyheld(VK + QBVK_RALT) || keyheld(VK + QBVK_LALT))) {
        qbrt_fullscreen_alt_enter();
        return;
    }
    keyhit_add((int32_t)x);
    if (x == QBK + QBK_CHR0)
        x = 0;
    if (x <= 255)
        bios_ascii(x);
    else if (x <= 65535)
        bios_two_byte(x, insert_held);
    sleep_break = 1;
}

/* libqb handles a key press when it happens, so one before the SLEEP began
 * has set sleep_break by the time sub_sleep clears it (win_keys_early): the
 * presses the platform still holds count first. */
void qbrt_sleep_break_clear(void) {
    qbrt_input_pump();
    sleep_break = 0;
}

int qbrt_sleep_break(void) {
    qbrt_input_pump();
    return sleep_break;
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
    case GK_INSERT: vk = 0x5200; break;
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

/* The keypad, HID usages 0x59-0x63 (1-9, 0, .): the key without Num Lock
 * (a GLUT_KEY_*, 0 for keys freeglut has no code for: KP_Begin, KP_Delete)
 * and the character with it (xkb symbols/keypad, "x11"). */
static const struct {
    int special;
    char ch;
} keypad_keys[] = {
    {GK_END, '1'}, {GK_DOWN, '2'}, {GK_PAGE_DOWN, '3'}, {GK_LEFT, '4'}, {0, '5'}, {GK_RIGHT, '6'},
    {GK_HOME, '7'}, {GK_UP, '8'}, {GK_PAGE_UP, '9'}, {GK_INSERT, '0'}, {0, '.'},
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

static int x11_char(int c, int mods) {
    return (mods & QBRT_MOD_CTRL) ? x11_control(c) : c;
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
        *ch = x11_char(c, mods);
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
    if (usage == 0x64) {
        *ch = x11_char(shift ? '>' : '<', mods);
        return;
    }
    if (usage >= 0x54 && usage <= 0x58) {
        static const char ops[] = {'/', '*', '-', '+', 13};
        *ch = ops[usage - 0x54];
        return;
    }
    if (usage >= 0x59 && usage <= 0x63) {
        if ((mods & QBRT_MOD_NUM) && !shift)
            *ch = x11_char(keypad_keys[usage - 0x59].ch, mods);
        else
            *special = keypad_keys[usage - 0x59].special;
        return;
    }
    if ((usage == 0xE2 || usage == 0xE6) && shift)
        return;
    switch (usage) {
    case 0x49: *special = GK_INSERT; break;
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

void qbrt_input_pump(void) {
    qbrt_input_event ev;
    qbrt_yield(QBRT_YIELD_POLL);
    while (qbrt_plat_poll_input(&ev)) {
        switch (ev.type) {
        case QBRT_EV_KEY: key_event(ev.code, ev.value != 0, ev.mods); break;
        case QBRT_EV_FOCUS:
            if (ev.value == 0)
                focus_out();
            break;
        case QBRT_EV_MOUSE_MOVE: qbrt_mouse_move(ev.x, ev.y); break;
        case QBRT_EV_MOUSE_BUTTON: qbrt_mouse_button(ev.code, ev.value != 0, ev.x, ev.y); break;
        case QBRT_EV_RESIZE: qbrt_window_resized(ev.x, ev.y, ev.value); break;
        }
    }
}

int32_t qbrt_keydown(int32_t code) {
    if (code <= 0) { /* func__keydown */
        qbrt_error(5);
        return 0;
    }
    qbrt_input_pump();
    return keyheld((uint32_t)code) ? -1 : 0;
}

int32_t qbrt_keyhit(void) {
    int32_t x;
    qbrt_input_pump();
    if (keyhit_next == keyhit_nextfree)
        return 0;
    x = keyhit[keyhit_next];
    keyhit_next = (keyhit_next + 1) & 0x1FFF;
    return x;
}

qbrt_str *qbrt_inkey(void) {
    char c[2];
    int len = 0;
    qbrt_input_pump();
    if (bios_head != bios_tail) {
        c[0] = (char)bios[bios_head];
        c[1] = (char)bios[bios_head + 1];
        len = (c[0] || !c[1]) ? 1 : 2;
        bios_head += 2;
        if (bios_head == 62)
            bios_head = 30;
    }
    return qbrt_str_lit(c, len);
}

/* INPUT$(n) from the keyboard (libqb: func_input): n of INKEY$'s keys, of a key of two characters
 * only the first, CHR$(0) (win_input_dollar_keys). It polls as the other waits do, so a host-driven
 * program yields; nothing is drawn and automatic display stays as it is (win_input_dollar_state).
 * Closing the window ends the program in the backend. */
qbrt_str *qbrt_input_keys(int32_t n) {
    char *buf;
    int32_t got = 0;
    size_t mark;
    qbrt_str *r;
    if (qbrt_new_error)
        return qbrt_str_lit("", 0);
    if (n < 0) {
        qbrt_error(52);
        return qbrt_str_lit("", 0);
    }
    buf = malloc((size_t)n + 1);
    if (!buf)
        abort();
    mark = qbrt_tmp_mark();
    while (got < n) {
        qbrt_str *k = qbrt_inkey();
        int len = k->len;
        if (len)
            buf[got++] = k->chr[0];
        qbrt_tmp_free_to(mark);
        if (len)
            continue;
        if (!qbrt_plat_key_can_arrive())
            qbrt_no_key("qbrt: INPUT$ from the keyboard: no key can arrive\n");
        qbrt_wait_ns(9000000u);
    }
    r = qbrt_str_lit(buf, n);
    free(buf);
    return r;
}

void qbrt_keyclear(int32_t buf, int32_t passed) {
    if (qbrt_new_error)
        return;
    if (passed && (buf > 3 || buf < 1)) {
        qbrt_error(5);
        return;
    }
    qbrt_input_pump();
    if (!passed || buf == 1)
        bios_head = bios_tail = 30;
    if (!passed || buf == 2)
        keyhit_next = keyhit_nextfree = 0;
}
