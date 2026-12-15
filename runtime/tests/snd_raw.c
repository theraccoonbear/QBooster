/* Driver for conformance/pending/snd_raw.bas: the same calls qbooster would generate. */
#include "qbrt.h"

#include <math.h>
#include <string.h>

static void text(const char *x) { qbrt_print(qbrt_str_lit(x, (int32_t)strlen(x))); }
static void num(int64_t v) { qbrt_print_num(qbrt_str_i64(v)); }
static void dbl(double v) { qbrt_print_num(qbrt_str_double(v)); }
static void nl(void) { qbrt_print_newline(); qbrt_tmp_cleanup(); }
static int64_t truth(int c) { return c ? -1 : 0; }

/* Function Frames& */
static int32_t frames(void) { return (int32_t)floor(qbrt_sndrawlen() * 48000 + .5); }

void qbrt_program(void) {
    int32_t i, r;

    r = qbrt_sndrate();
    text("rate"); num(r); nl();
    num(truth(qbrt_sndrate() == 48000)); nl();
    text("empty"); dbl(qbrt_sndrawlen()); num(frames()); nl();
    for (i = 1; i <= 4800; i++)
        qbrt_sndraw_mono(0.1f);
    text("mono 4800"); num(frames()); num(truth(qbrt_sndrawlen() > .09)); num(truth(qbrt_sndrawlen() < .11)); nl();
    num(truth(fabs(qbrt_sndrawlen() - 0.1) < .000001)); nl();
    qbrt_sndrawdone();
    text("after done"); num(frames()); nl();
    for (i = 1; i <= 100; i++)
        qbrt_sndraw(0.1f, 0.2f);
    text("stereo 100"); num(frames()); nl();
    qbrt_sndraw(5, -5);
    text("out of range sample"); num(frames()); nl();
    qbrt_sndraw_mono(0);
    text("zero"); num(frames()); nl();
    qbrt_sndraw(-0.25f, 0.25f);
    text("one more"); num(frames()); nl();
    r = qbrt_sndrate();
    text("rate again"); num(r); nl();

    qbrt_system(0);
}
