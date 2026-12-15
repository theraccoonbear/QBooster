/* Devices and keys: _DEVICES, _DEVICE$, _DEVICEINPUT, _LASTBUTTON, _LASTAXIS,
 * _LASTWHEEL, _BUTTON, _AXIS, _WHEEL, _KEYDOWN, _KEYHIT.
 *
 * With no window qb64pe 4.5.0 reports two devices, the keyboard and the
 * mouse, no pending input, and raises error 5 for every argument outside the
 * ranges below (conformance/input_devices.bas, input_range.bas). _BUTTON,
 * _AXIS and _WHEEL read the device chosen by the last _DEVICEINPUT that
 * returned a device number; with no input events none ever is, so they
 * raise error 5. Game controllers (devices 3 and up) are not implemented
 * and fail fast; the headless backend never reports one. */
#include "qbrt.h"
#include "../platform.h"

enum { DEV_KEYBOARD = 1, DEV_MOUSE = 2 };

static int32_t device_count(void) {
    return 2 + qbrt_plat_joystick_count();
}

/* Raises error 5 and returns 0 unless 1 <= d <= _DEVICES. */
static int device_ok(int32_t d) {
    if (d < 1 || d > device_count()) {
        qbrt_error(5);
        return 0;
    }
    if (d > DEV_MOUSE)
        qbrt_unimplemented("game controller devices");
    return 1;
}

int32_t qbrt_devices(void) {
    return device_count();
}

qbrt_str *qbrt_device(int32_t d) {
    if (!device_ok(d))
        return qbrt_str_lit("", 0);
    return d == DEV_KEYBOARD ? qbrt_str_lit("[KEYBOARD][BUTTON]", 18) : qbrt_str_lit("[MOUSE][BUTTON][AXIS][WHEEL]", 28);
}

int32_t qbrt_deviceinput(int32_t d, int32_t passed) {
    if ((passed & 1) && !device_ok(d))
        return 0;
    return 0;
}

int32_t qbrt_lastbutton(int32_t d) {
    return device_ok(d) ? (d == DEV_KEYBOARD ? 512 : 3) : 0;
}

int32_t qbrt_lastaxis(int32_t d) {
    return device_ok(d) ? (d == DEV_KEYBOARD ? 0 : 2) : 0;
}

int32_t qbrt_lastwheel(int32_t d) {
    return device_ok(d) ? (d == DEV_KEYBOARD ? 0 : 3) : 0;
}

int32_t qbrt_button(int32_t n) {
    (void)n;
    qbrt_error(5);
    return 0;
}

float qbrt_axis(int32_t n) {
    (void)n;
    qbrt_error(5);
    return 0;
}

float qbrt_wheel(int32_t n) {
    (void)n;
    qbrt_error(5);
    return 0;
}

int32_t qbrt_keydown(int32_t code) {
    if (code <= 0) { /* func__keydown */
        qbrt_error(5);
        return 0;
    }
    return qbrt_plat_key_down(code) ? -1 : 0;
}

int32_t qbrt_keyhit(void) {
    return qbrt_plat_key_hit();
}
