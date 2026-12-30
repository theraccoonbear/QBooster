/* The queues of the voices of SOUND and PLAY and of the raw samples, for a
 * backend that adds them up itself (docs/adr/1622-*.md): sdl2 and libretro.
 *
 * Two sides use them. The program's side makes blocks (voices_block), links
 * them (voices_link) and frees those used up (voices_take_used, voices_free);
 * the player's side reads (voices_read), and neither allocates nor frees. Where
 * the two are threads, link, take_used and read run under one lock. */
#ifndef QBRT_BACKENDS_VOICES_H
#define QBRT_BACKENDS_VOICES_H

#include "../platform.h"

#include <stdlib.h>
#include <string.h>

#define VOICES_RAW QBRT_AUDIO_VOICES /* the raw samples' queue, after the voices' */
#define VOICES_QUEUES (QBRT_AUDIO_VOICES + 1)

typedef struct voices_block {
    struct voices_block *next;
    size_t frames, read;
    float lr[]; /* interleaved stereo */
} voices_block;

typedef struct {
    voices_block *head[VOICES_QUEUES], *tail[VOICES_QUEUES];
    size_t frames[VOICES_QUEUES]; /* not yet read */
    voices_block *used;
} voices_queues;

/* NULL when there is no memory: the frames are dropped, as SDL_QueueAudio drops them. */
static voices_block *voices_make(const float *samples, size_t frames) {
    voices_block *b = frames ? malloc(sizeof *b + frames * 2 * sizeof *samples) : NULL;
    if (!b)
        return NULL;
    b->next = NULL;
    b->frames = frames;
    b->read = 0;
    memcpy(b->lr, samples, frames * 2 * sizeof *samples);
    return b;
}

static void voices_link(voices_queues *q, int queue, voices_block *b) {
    if (!b)
        return;
    if (q->tail[queue])
        q->tail[queue]->next = b;
    else
        q->head[queue] = b;
    q->tail[queue] = b;
    q->frames[queue] += b->frames;
}

static voices_block *voices_take_used(voices_queues *q) {
    voices_block *b = q->used;
    q->used = NULL;
    return b;
}

static void voices_free(voices_block *b) {
    while (b) {
        voices_block *next = b->next;
        free(b);
        b = next;
    }
}

/* The next frames of every queue, added up from voice 3 to voice 0 and then the raw samples (the order of
 * qb64pe's engine, docs/adr/1339-*.md), into out; silence where no queue has any. Raw samples alone are
 * copied: added to zeros, a negative zero would change. */
__attribute__((no_instrument_function)) /* the one function sdl2's audio callback calls (runtime/tests/host/host_driver.c) */
static void voices_read(voices_queues *q, float *out, size_t frames) {
    int alone = 1;
    memset(out, 0, frames * 2 * sizeof *out);
    for (int i = 0; i < VOICES_QUEUES; i++) {
        int queue = i == VOICES_RAW ? VOICES_RAW : QBRT_AUDIO_VOICES - 1 - i;
        size_t done = 0;
        while (done < frames && q->head[queue]) {
            voices_block *b = q->head[queue];
            size_t n = b->frames - b->read;
            const float *from = b->lr + b->read * 2;
            float *to = out + done * 2;
            if (n > frames - done)
                n = frames - done;
            if (queue == VOICES_RAW && alone)
                memcpy(to, from, n * 2 * sizeof *out);
            else
                for (size_t k = 0; k < n * 2; k++)
                    to[k] += from[k];
            b->read += n;
            done += n;
            if (b->read == b->frames) {
                q->head[queue] = b->next;
                if (!b->next)
                    q->tail[queue] = NULL;
                b->next = q->used;
                q->used = b;
            }
        }
        q->frames[queue] -= done;
        if (done)
            alone = 0;
    }
}

#endif
