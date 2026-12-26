/* The SCREEN 10 blink: a mode 10 display page is shown with entries 0 to 3
 * rebuilt from entries 4 to 7 on each frame, in the phase of bit 9 of the
 * millisecond clock.
 *
 * NOT oracle-checked: qb64pe's frames depend on the wall clock, so the
 * expectations come from qb64pe 4.5.0's source instead: libqb.cpp's display
 * code (`if (display_page->compatible_mode == 10)`: i2 = GetTicks() & 512,
 * pal[i] = pal_mode10[i2 ? 1 : 0][pal[i + 4]] for i 0 to 3) and the table
 * pal_mode10 set up at startup (two rows of nine colours). The driver points
 * qbrt_gfx_ticks_ms at a clock of its own, draws attributes 0 to 3 with
 * every PALETTE value 0 to 8, and checks the presented pixels
 * (qbrt_gfx_display_pixels) at times in both phases. Run by
 * scripts/headless-output-test.sh. */
#include "qbrt.h"
#include "qbrt_gfx_internal.h"

#include <stdio.h>

static int failed;
static uint64_t now_ms;

static uint64_t fake_ticks(void) { return now_ms; }

/* libqb.cpp: pal_mode10[2][9] as the startup code fills it */
static const uint32_t pal_mode10[2][9] = {
    {0, 0, 0, 0x808080, 0x808080, 0x808080, 0xFFFFFF, 0xFFFFFF, 0xFFFFFF},
    {0, 0x808080, 0xFFFFFF, 0, 0x808080, 0xFFFFFF, 0, 0x808080, 0xFFFFFF},
};

static const uint64_t times[] = {0, 511, 512, 1023, 1024, 1535, 1536, 70000, 70144};

void qbrt_program(void) {
    int32_t h, k, x, v, t, checks = 0;
    const uint32_t *px;
    qbrt_gfx_ticks_ms = fake_ticks;
    h = qbrt_newimage(4, 1, 10, 1);
    k = -h;
    qbrt_dest(h);
    for (x = 0; x < 4; x++)
        qbrt_pset((float)x, 0, (uint32_t)x, 2);
    for (v = 0; v <= 8; v++) {
        for (x = 0; x < 4; x++)
            qbrt_palette((uint32_t)x, (uint32_t)((v + x) % 9), 3);
        for (t = 0; t < (int32_t)(sizeof times / sizeof times[0]); t++) {
            int phase = (times[t] & 512) ? 1 : 0;
            now_ms = times[t];
            px = qbrt_gfx_display_pixels(&qbrt_gfx_imgs[k]);
            for (x = 0; x < 4; x++) {
                uint32_t want = pal_mode10[phase][(v + x) % 9] | 0xFF000000u;
                checks++;
                if (px[x] != want) {
                    printf("FAIL attribute %d colour %d at %llu ms: %08X, want %08X\n", (int)x, (int)((v + x) % 9),
                           (unsigned long long)times[t], (unsigned)px[x], (unsigned)want);
                    failed = 1;
                }
            }
        }
    }
    printf("%s (%d pixels)\n", failed ? "mode10_blink: FAILED" : "mode10_blink: all passed", (int)checks);
    qbrt_system(failed);
}
