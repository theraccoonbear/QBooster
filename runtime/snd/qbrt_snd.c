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

#define MIX_STREAMS QBRT_AUDIO_VOICES
static float *mix[MIX_STREAMS]; /* interleaved stereo: what SOUND and PLAY queued on each voice, not yet handed on */
static size_t mix_len[MIX_STREAMS], mix_cap[MIX_STREAMS];
static int mix_pending(void);
#define RAW_STREAM MIX_STREAMS /* the default raw queue, the fifth stream */
static int attached[MIX_STREAMS + 1]; /* the order the streams were made in, 0 for not yet */
static int attach_count;

static void flush(void) {
    if (stage_frames == 0)
        return; /* before the rate is asked for, which opens the device: a silent program opens none */
    int rate = qbrt_plat_audio_rate();
    if (rate <= 0) {
        stage_frames = 0; /* no device: samples are dropped */
        return;
    }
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

void qbrt_snd_attach(unsigned stream) {
    if (stream <= MIX_STREAMS && !attached[stream])
        attached[stream] = ++attach_count;
}

void qbrt_sndraw(float left, float right) {
    if (!attached[RAW_STREAM])
        qbrt_snd_attach(RAW_STREAM);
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
    if (stage_frames >= STAGE_BLOCK && !mix_pending()) /* with a mix waiting, the raw samples wait to be summed with it */
        flush();
}

void qbrt_sndraw_mono(float v) {
    qbrt_sndraw(v, v);
}

double qbrt_sndrawlen(void) {
    qbrt_yield(QBRT_YIELD_POLL);
    qbrt_snd_poll();
    int rate = qbrt_plat_audio_rate();
    if (rate <= 0)
        return 0;
    return (double)(qbrt_plat_audio_queued() + stage_frames) / (double)rate;
}

void qbrt_sndrawdone(void) {
    qbrt_snd_poll();
}

/* The streams of SOUND and PLAY (voices 0 to 3) and the default raw queue are
 * mixed as qb64pe's engine mixes its streams: the frames of every stream are
 * summed, a stream's frames follow its own earlier ones, and streams that
 * start together play together. A device that plays does that itself
 * (qbrt_snd_voices). With QBRT_AUDIO_DRAIN=never the mix is held here, from the first frame
 * of every stream not yet handed on, and goes to the backend (summed with the
 * staged raw samples) when the program waits or polls: at _DELAY, _LIMIT and
 * SLEEP, at a read of a console line (INPUT, LINE INPUT, END's prompt), at
 * PLAY(n), _SNDRAWLEN, _SNDRAWDONE, END and SYSTEM. A stream that
 * starts after a hand-on starts behind the frames the backend already holds. */
static int mix_pending(void) {
    for (int v = 0; v < MIX_STREAMS; v++)
        if (mix_len[v])
            return 1;
    return 0;
}

void qbrt_snd_mix(unsigned stream, const float *lr, size_t frames) {
    if (stream >= MIX_STREAMS || !frames)
        return;
    size_t end = mix_len[stream] + frames;
    if (end > mix_cap[stream]) {
        size_t cap = end * 2;
        float *p = realloc(mix[stream], cap * 2 * sizeof *p);
        if (!p) {
            qbrt_error(7);
            return;
        }
        mix[stream] = p;
        mix_cap[stream] = cap;
    }
    memcpy(mix[stream] + mix_len[stream] * 2, lr, frames * 2 * sizeof *lr);
    mix_len[stream] = end;
}

/* On a device that plays as the program runs, every voice goes to a queue of its own at once, and what
 * the program does next does not matter (docs/adr/1622-*.md). */
void qbrt_snd_voices(void) {
    qbrt_plat_voice v[MIX_STREAMS];
    if (!mix_pending() || !qbrt_plat_audio_live())
        return;
    for (int s = 0; s < MIX_STREAMS; s++)
        v[s] = (qbrt_plat_voice){mix[s], mix_len[s]};
    qbrt_plat_push_voices(v, qbrt_plat_audio_rate());
    memset(mix_len, 0, sizeof mix_len);
}

/* Hands the voices and the staged raw samples to the backend, summed. The engine's node graph adds
 * the streams into a buffer of zeros, the stream made last first (conformance/sound/sound_voices_mix,
 * mix_raw_voices pin the order, to the last bit of a float sum). */
void qbrt_snd_poll(void) {
    qbrt_snd_voices();
    size_t frames = stage_frames;
    for (int v = 0; v < MIX_STREAMS; v++)
        if (mix_len[v] > frames)
            frames = mix_len[v];
    if (frames > stage_frames) {
        if (frames > stage_cap) {
            float *p = realloc(stage, frames * 2 * sizeof *stage);
            if (!p) {
                qbrt_error(7);
                return;
            }
            stage = p;
            stage_cap = frames;
        }
        memset(stage + stage_frames * 2, 0, (frames - stage_frames) * 2 * sizeof *stage);
    }
    if (mix_pending()) {
        int order[MIX_STREAMS + 1], n = 0;
        for (int s = 0; s <= MIX_STREAMS; s++)
            if (attached[s])
                order[n++] = s;
        for (int i = 1; i < n; i++) /* latest made first */
            for (int j = i; j > 0 && attached[order[j]] > attached[order[j - 1]]; j--) {
                int t = order[j];
                order[j] = order[j - 1];
                order[j - 1] = t;
            }
        for (size_t i = 0; i < frames * 2; i++) {
            float acc = 0.0f;
            for (int k = 0; k < n; k++) {
                int s = order[k];
                if (s == RAW_STREAM)
                    acc += i < stage_frames * 2 ? stage[i] : 0.0f;
                else if (i < mix_len[s] * 2)
                    acc += mix[s][i];
            }
            stage[i] = acc;
        }
        stage_frames = frames;
        memset(mix_len, 0, sizeof mix_len);
    }
    flush();
}

void qbrt_snd_finish(void) {
    qbrt_snd_poll();
}
