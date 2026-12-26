/* _SNDRATE, _SNDRAW, _SNDRAWLEN, _SNDRAWDONE on the default raw queue.
 *
 * Samples are staged here and handed to the backend in blocks. The length
 * is what the backend still holds plus what is staged, in seconds, as
 * qb64pe's console-only build reports it (conformance/snd_raw).
 * What drains the backend queue is the backend's business
 * (docs/adr/0005-headless-audio-queue.md). */
#include "../core/qbrt.h"
#include "../platform.h"

#include <stdlib.h>
#include <string.h>

#define STAGE_BLOCK 1024 /* frames */

static float *stage;        /* interleaved stereo */
static size_t stage_frames, stage_cap;

static void flush(void) {
    int rate = qbrt_plat_audio_rate();
    if (rate <= 0) {
        stage_frames = 0; /* no device: samples are dropped */
        return;
    }
    if (stage_frames == 0)
        return;
    size_t took = qbrt_plat_push_audio(stage, stage_frames, rate);
    if (took > stage_frames)
        took = stage_frames;
    if (took < stage_frames)
        memmove(stage, stage + took * 2, (stage_frames - took) * 2 * sizeof *stage);
    stage_frames -= took;
}

int32_t qbrt_sndrate(void) {
    int rate = qbrt_plat_audio_rate();
    return rate > 0 ? rate : 0;
}

void qbrt_sndraw(float left, float right) {
    if (stage_frames == stage_cap) {
        size_t cap = stage_cap ? stage_cap * 2 : STAGE_BLOCK;
        float *p = realloc(stage, cap * 2 * sizeof *stage);
        if (!p) {
            qbrt_error(7); /* returns: drop the sample rather than write through NULL */
            return;
        }
        stage = p;
        stage_cap = cap;
    }
    stage[stage_frames * 2] = left;
    stage[stage_frames * 2 + 1] = right;
    stage_frames++;
    if (stage_frames >= STAGE_BLOCK)
        flush();
}

void qbrt_sndraw_mono(float v) {
    qbrt_sndraw(v, v);
}

double qbrt_sndrawlen(void) {
    qbrt_yield(QBRT_YIELD_POLL);
    flush();
    int rate = qbrt_plat_audio_rate();
    if (rate <= 0)
        return 0;
    return (double)(qbrt_plat_audio_queued() + stage_frames) / (double)rate;
}

void qbrt_sndrawdone(void) {
    flush();
}

/* Frames from SOUND and PLAY (qbrt_psg.c): appended to the stage behind the
 * raw samples already there and handed to the backend at once, so that a
 * short sound does not wait in the stage for a poll. */
void qbrt_snd_push_stereo(const float *lr, size_t frames) {
    for (size_t i = 0; i < frames; i++)
        qbrt_sndraw(lr[i * 2], lr[i * 2 + 1]);
    flush();
}

void qbrt_snd_finish(void) {
    flush();
}
