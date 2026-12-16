/* Devices, keys and the mouse buttons: _DEVICES, _DEVICE$, _DEVICEINPUT,
 * _LASTBUTTON, _LASTAXIS, _LASTWHEEL, _BUTTON, _BUTTONCHANGE, _AXIS, _WHEEL
 * (runtime/core/qbrt_input.c; conformance/input_devices.bas,
 * input_range.bas, input_select.bas), _KEYDOWN, _KEYHIT, INKEY$, _KEYCLEAR
 * (qbrt_keys.c), _MOUSEBUTTON, _MOUSEWHEEL (qbrt_mouse.c;
 * docs/adr/1055-*.md). Result types are qb64pe's: _AXIS and _WHEEL SINGLE,
 * _DEVICE$ and INKEY$ STRING, the rest LONG. Every device function's
 * argument is optional, as qb64pe's "[?]" format makes it. */
#include "ext.h"

const Builtin input_funcs[] = {
    {"_DEVICES", "devices", "", QT_LONG, 1, NULL, NULL, 0},
    {"_DEVICE$", "device", "l", QT_STRING, 1, NULL, NULL, 0},
    {"_DEVICEINPUT", "deviceinput", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_LASTBUTTON", "lastbutton", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_LASTAXIS", "lastaxis", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_LASTWHEEL", "lastwheel", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_BUTTON", "button", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_BUTTONCHANGE", "buttonchange", "l", QT_LONG, 1, NULL, NULL, 0},
    {"_AXIS", "axis", "l", QT_SINGLE, 1, NULL, NULL, 0},
    {"_WHEEL", "wheel", "l", QT_SINGLE, 1, NULL, NULL, 0},
    {"_KEYDOWN", "keydown", "L", QT_LONG, 0, NULL, NULL, 0},
    {"_KEYHIT", "keyhit", "", QT_LONG, 1, NULL, NULL, 0},
    {"INKEY$", "inkey", "", QT_STRING, 1, NULL, NULL, 0},
    {"_MOUSEBUTTON", "mousebutton", "L", QT_LONG, 0, NULL, NULL, 0},
    {"_MOUSEWHEEL", "mousewheel", "", QT_LONG, 1, NULL, NULL, 0},
    {0},
};

const StmtDef input_stmts[] = {
    {"_KEYCLEAR", NULL, "keyclear", "l", NULL, NULL, NULL},
    {0},
};
