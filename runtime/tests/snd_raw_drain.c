/* Driver for conformance/pending/snd_raw_drain.bas: the same calls qbooster would generate.
 * The headless device plays in real time only when asked (ADR-0005), and _DELAY
 * is not in the runtime yet, so the driver sets the variable and waits on the clock. */
#define _POSIX_C_SOURCE 200809L
#include "qbrt.h"
#include "../platform.h"

#include <stdlib.h>
#include <string.h>

static void text(const char *x) { qbrt_print(qbrt_str_lit(x, (int32_t)strlen(x))); }
static void dbl(double v) { qbrt_print_num(qbrt_str_double(v)); }
static void num(int64_t v) { qbrt_print_num(qbrt_str_i64(v)); }
static void nl(void) { qbrt_print_newline(); qbrt_tmp_cleanup(); }
static int64_t truth(int c) { return c ? -1 : 0; }

static void delay(double seconds) {
    uint64_t end = qbrt_plat_time_ns() + (uint64_t)(seconds * 1e9);
    while (qbrt_plat_time_ns() < end)
        ;
}

void qbrt_program(void) {
    int32_t i;

    setenv("QBRT_AUDIO_DRAIN", "realtime", 1);
    for (i = 1; i <= 4800; i++)
        qbrt_sndraw_mono(0.1f);
    text("queued"); num(truth(qbrt_sndrawlen() > .09)); nl();
    delay(0.3);
    text("drained"); dbl(qbrt_sndrawlen()); nl();
    for (i = 1; i <= 48000; i++)
        qbrt_sndraw_mono(0);
    text("second queued"); num(truth(qbrt_sndrawlen() > .9)); nl();
    delay(0.3);
    text("partly drained"); num(truth(qbrt_sndrawlen() > .5)); num(truth(qbrt_sndrawlen() < .8)); nl();
    delay(1.2);
    text("empty again"); dbl(qbrt_sndrawlen()); nl();

    qbrt_system(0);
}
