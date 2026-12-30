/* The last picture INPUT shows in a program that uses _DISPLAY, when the
 * system's sleep comes back late (runtime/backends/sdl2/program.c, #866):
 * the wait at INPUT's end must show the page once more also when its only
 * sleep outlasts it. The sleep below stands in for the headless layer's (ld's
 * --wrap), and so does the look at what the window is given to show. Built and
 * run by scripts/window-text-test.sh under SDL's dummy driver. */
#include "qbrt.h"
#include "qbrt_gfx.h"
#include "../../platform.h"
#include "../../backends/sdl2/layer.h"

#include <stdio.h>

#define ROUNDS 8
#define LATE_NS 40000000u /* longer than the wait at INPUT's end */

static int late, sleeps;
static uint32_t shown;

void __real_qbrt_headless_sleep_ns(uint64_t ns);
void __wrap_qbrt_headless_sleep_ns(uint64_t ns);
void __real_qbrt_sdl2_op_show(void *frame);
void __wrap_qbrt_sdl2_op_show(void *frame);

void __wrap_qbrt_headless_sleep_ns(uint64_t ns) {
    sleeps++;
    __real_qbrt_headless_sleep_ns(late ? LATE_NS : ns);
}

void __wrap_qbrt_sdl2_op_show(void *frame) {
    shown = ((qbrt_sdl2_frame *)frame)->px[0] & 0xFFFFFFu;
    __real_qbrt_sdl2_op_show(frame);
}

void qbrt_program(void) {
    int i, failed = 0;
    qbrt_gfx_startup(1, 0, 1);
    qbrt_screen(qbrt_newimage(64, 48, 32, 1), 0, 0, 0, 0, 1);
    qbrt_display();
    for (i = 1; i <= ROUNDS; i++) {
        uint32_t want = (uint32_t)i * 0x102030u;
        qbrt_gfx_input_begin();
        qbrt_delay(0.04); /* the last frame is younger than the shortest interval between two */
        qbrt_pset(0, 0, 0xFF000000u | want, 2);
        late = 1;
        sleeps = 0;
        qbrt_gfx_input_end(0);
        late = 0;
        printf("%s round %d: shown %06x, %d sleep\n", shown == want ? "ok  " : "FAIL", i, (unsigned)shown, sleeps);
        if (shown != want)
            failed = 1;
    }
    printf("%s\n", failed ? "late_sleep: FAILED" : "late_sleep: all passed");
    qbrt_system(failed);
}
