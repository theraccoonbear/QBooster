/* SOUND, PLAY (the music macro language), PLAY(n) and BEEP: a port of
 * qb64pe 4.5.0's AudioEngine::PSG, AudioEngine::PlayMML, PlayWaveform and
 * GetPlayTimeRemaining (internal/c/parts/audio/audio.cpp), with the
 * miniaudio generators it uses (ma_waveform, ma_pulsewave, ma_noise in
 * internal/c/parts/audio/miniaudio/miniaudio.h) written out, so that the
 * float frames are those of the qb64pe build (docs/adr/1339-*.md).
 *
 * The four voices each have a PSG; their frames are summed with each other
 * and with the raw queue's samples by qbrt_snd_mix (qbrt_snd.c).
 *
 * Time. qb64pe's PLAY(n) and the wait of MF read the length of the voice's
 * RawStream, which a device drains in real time. The headless queue does not
 * drain (ADR-0005), so each voice keeps the instant its queued sound ends on
 * the platform clock (the clock _DELAY and TIMER use); PLAY(n) is that
 * instant minus now. */
#include "../core/qbrt.h"
#include "../gfx/qbrt_gfx.h"
#include "../platform.h"

#include <ctype.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define PI_D 3.14159265358979323846
#define TAU_D 6.28318530717958647693

#define PSG_VOICES 4
/* the entries that wait behind the one that sounds in a full queue of a DOS build, measured (ADR-1914) */
#define QUEUE_ENTRIES 38
#define CUSTOM_WAVEFORM_FRAMES_MIN 2

/* PSG::WaveformType */
enum {
    WF_NONE,
    WF_SQUARE,
    WF_SAWTOOTH,
    WF_TRIANGLE,
    WF_SINE,
    WF_NOISE_WHITE,
    WF_NOISE_PINK,
    WF_NOISE_BROWNIAN,
    WF_NOISE_LFSR,
    WF_PULSE,
    WF_CUSTOM,
    WF_COUNT
};

#define PAN_LEFT (-1.0f)
#define PAN_RIGHT 1.0f
#define PAN_CENTER (PAN_LEFT + PAN_RIGHT)
#define VOLUME_MIN 0.0f
#define VOLUME_MAX 1.0f
#define FREQUENCY_MIN 20.0f
#define FREQUENCY_MAX 32767.0f
#define FREQUENCY_LIMIT 20000.0f
#define FREQUENCY_DEFAULT 440
#define VOLUME_DEFAULT 0.5f
#define PULSE_DUTY_MIN 0.0f
#define PULSE_DUTY_MAX 1.0f
#define PULSE_DUTY_DEFAULT 0.5f

#define MML_VOLUME_MAX 100
#define MML_PAN_CENTER 50
#define MML_TEMPO_MIN 32
#define MML_TEMPO_MAX 255
#define MML_TEMPO_DEFAULT 120
#define MML_OCTAVE_DEFAULT 4
#define MML_LENGTH_DEFAULT 4.0
#define MML_PAUSE_DEFAULT (1.0 / 8.0)

/* miniaudio: ma_lcg (MA_LCG_M, MA_LCG_A, MA_LCG_C) */
typedef struct {
    int32_t state;
} Lcg;

/* The product is an int in miniaudio and wraps in 32 bits. */
static int32_t lcg_s32(Lcg *l) {
    int32_t product = (int32_t)(48271u * (uint32_t)l->state);
    l->state = product % 2147483647;
    return l->state;
}

static double lcg_f64(Lcg *l) {
    return lcg_s32(l) / (double)0x7FFFFFFF;
}

/* ma_waveform with ma_waveform_type_{square,sine,triangle,sawtooth} */
typedef struct {
    int type; /* WF_SQUARE .. WF_SINE */
    double amplitude, frequency, advance, time;
    uint32_t rate;
} MaWave;

static double wave_advance(uint32_t rate, double frequency) {
    return 1.0 / (rate / frequency);
}

static void wave_set_frequency(MaWave *w, double f) {
    w->frequency = f;
    w->advance = wave_advance(w->rate, f);
}

static float wave_sample(const MaWave *w, int type, double duty) {
    double t = w->time, f = t - (int64_t)t, r;
    switch (type) {
    case WF_SINE:
        return (float)(sin(TAU_D * t) * w->amplitude);
    case WF_SQUARE:
        r = f < duty ? w->amplitude : -w->amplitude;
        return (float)r;
    case WF_TRIANGLE:
        r = 2 * fabs(2 * (f - 0.5)) - 1;
        return (float)(r * w->amplitude);
    default: /* WF_SAWTOOTH */
        r = 2 * (f - 0.5);
        return (float)(r * w->amplitude);
    }
}

/* ma_waveform_read_pcm_frames, ma_pulsewave_read_pcm_frames (type WF_SQUARE, duty) */
static void wave_read(MaWave *w, int type, double duty, float *out, uint64_t n) {
    for (uint64_t i = 0; i < n; i++) {
        out[i] = wave_sample(w, type, duty);
        w->time += w->advance;
    }
}

/* ma_noise, one channel */
#define PINK_BINS 16
typedef struct {
    Lcg lcg;
    double amplitude;
    double pink_bin[PINK_BINS], pink_acc;
    uint32_t pink_counter;
    double brown_acc;
} MaNoise;

static void noise_init(MaNoise *n) {
    memset(n, 0, sizeof *n);
    n->amplitude = VOLUME_DEFAULT;
    n->pink_counter = 1;
}

static uint32_t tzcnt32(uint32_t x) { /* ma_tzcnt32 */
    uint32_t n;
    if (x & 0x1)
        return 0;
    if (x == 0)
        return sizeof(x) << 3;
    n = 1;
    if ((x & 0x0000FFFF) == 0) { x >>= 16; n += 16; }
    if ((x & 0x000000FF) == 0) { x >>= 8; n += 8; }
    if ((x & 0x0000000F) == 0) { x >>= 4; n += 4; }
    if ((x & 0x00000003) == 0) { x >>= 2; n += 2; }
    n -= x & 0x00000001;
    return n;
}

static float noise_white(MaNoise *n) {
    return (float)(lcg_f64(&n->lcg) * n->amplitude);
}

static float noise_pink(MaNoise *n) {
    unsigned ibin = tzcnt32(n->pink_counter) & (PINK_BINS - 1);
    double prev = n->pink_bin[ibin];
    double next = lcg_f64(&n->lcg);
    n->pink_bin[ibin] = next;
    n->pink_acc += next - prev;
    n->pink_counter += 1;
    double r = lcg_f64(&n->lcg) + n->pink_acc;
    r /= 10;
    return (float)(r * n->amplitude);
}

static float noise_brownian(MaNoise *n) {
    double r = lcg_f64(&n->lcg) + n->brown_acc;
    r /= 1.005;
    n->brown_acc = r;
    r /= 20;
    return (float)(r * n->amplitude);
}

/* PSG::Envelope */
typedef struct {
    uint64_t sample_frames, attack_frames, decay_frames, sustain_frames, release_frames;
    double attack, decay, sustain, release;
} Envelope;

static double clampd(double v, double lo, double hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

static void env_update(Envelope *e) {
    double total = e->attack + e->decay + e->release;
    if (total > 1.0) {
        e->attack /= total;
        e->decay /= total;
        e->release /= total;
    }
    e->attack_frames = (uint64_t)(e->attack * e->sample_frames);
    e->decay_frames = (uint64_t)(e->decay * e->sample_frames);
    e->release_frames = (uint64_t)(e->release * e->sample_frames);
    e->sustain_frames = e->sample_frames - (e->attack_frames + e->decay_frames + e->release_frames);
}

static void env_set_attack(Envelope *e, double v) { e->attack = clampd(v, 0.0, 1.0); env_update(e); }
static void env_set_decay(Envelope *e, double v) { e->decay = clampd(v, 0.0, 1.0); env_update(e); }
static void env_set_sustain(Envelope *e, double v) { e->sustain = clampd(v, 0.0, 1.0); }
static void env_set_release(Envelope *e, double v) { e->release = clampd(v, 0.0, 1.0); env_update(e); }

static void env_set_simple_ramp(Envelope *e, double ramp) {
    e->attack = ramp / 2.0;
    e->decay = 0.0;
    e->sustain = 1.0;
    e->release = ramp / 2.0;
    env_update(e);
}

static void env_set_sample_frames(Envelope *e, uint64_t n) {
    e->sample_frames = n;
    env_update(e);
}

static double env_volume(const Envelope *e, uint64_t f) {
    if (f < e->attack_frames)
        return (double)f / (double)e->attack_frames;
    f -= e->attack_frames;
    if (f < e->decay_frames)
        return 1.0 - (1.0 - e->sustain) * ((double)f / (double)e->decay_frames);
    f -= e->decay_frames;
    if (f < e->sustain_frames)
        return e->sustain;
    f -= e->sustain_frames;
    if (f < e->release_frames)
        return e->sustain * (1.0 - ((double)f / (double)e->release_frames));
    return 0.0;
}

/* PSG::NoiseGenerator (LFSR noise) */
typedef struct {
    uint32_t seed, clock_rate, update_interval, counter, frequency;
    float current_sample, amplitude, resample_ratio;
} Lfsr;

static void lfsr_update_interval(Lfsr *g) {
    g->update_interval = (uint32_t)((float)g->clock_rate / (float)g->frequency * g->resample_ratio);
}

static void lfsr_init(Lfsr *g, uint32_t rate) {
    g->seed = (uint32_t)qbrt_timer(0.001, 1) | 1u;
    g->clock_rate = 48000 >> 2;
    g->counter = 0;
    g->frequency = FREQUENCY_DEFAULT;
    g->current_sample = 0.0f;
    g->amplitude = VOLUME_DEFAULT;
    g->resample_ratio = (float)rate / (float)48000;
    lfsr_update_interval(g);
}

static void lfsr_set_frequency(Lfsr *g, uint32_t f) {
    g->frequency = f > 1u ? f : 1u;
    lfsr_update_interval(g);
    g->counter = 0;
}

static float lfsr_sample(Lfsr *g) {
    if (g->counter >= g->update_interval) {
        uint32_t fb = ((g->seed >> 0) ^ (g->seed >> 1) ^ (g->seed >> 21) ^ (g->seed >> 31)) & 1;
        g->seed = (g->seed >> 1) | (fb << 31);
        g->current_sample = (int32_t)g->seed / 2147483648.0f;
        g->counter = 0;
    } else {
        g->counter++;
    }
    return g->amplitude * g->current_sample;
}

/* PSG::CustomWaveform */
typedef struct {
    float *wave;
    size_t n;
    float frequency, amplitude, phase_increment, phase;
    uint32_t rate;
} Custom;

static void custom_update(Custom *c) {
    c->phase_increment = (c->frequency * (float)c->n) / (float)c->rate;
}

static void custom_default(Custom *c) {
    c->n = 256;
    c->wave = realloc(c->wave, c->n * sizeof *c->wave);
    if (!c->wave) {
        c->n = 0;
        return;
    }
    for (int i = 0; i < 256; i++)
        c->wave[i] = sinf(2.0f * (float)PI_D * (float)i / (float)256);
    custom_update(c);
}

/* CustomWaveform::SetWaveform */
static int custom_set(Custom *c, const int8_t *data, size_t n) {
    float *w = malloc(n * sizeof *w);
    if (!w)
        return 0;
    for (size_t i = 0; i < n; i++)
        w[i] = (float)data[i] / 128.0f;
    free(c->wave);
    c->wave = w;
    c->n = n;
    c->phase = 0.0f;
    custom_update(c);
    return 1;
}

static float custom_sample(Custom *c) {
    size_t index = (size_t)c->phase;
    float fraction = c->phase - (float)index;
    float out = c->amplitude * ((1.0f - fraction) * c->wave[index] + fraction * c->wave[(index + 1) % c->n]);
    c->phase += c->phase_increment;
    if (c->phase >= c->n)
        c->phase -= c->n;
    return out;
}

/* the frames at which n entries of the queue start; only the last QUEUE_ENTRIES + 1 are kept */
typedef struct {
    uint64_t at[QUEUE_ENTRIES + 1], n;
} Marks;

/* PSG */
typedef struct {
    int init;
    uint32_t rate;
    MaWave wave;
    MaWave pulse;
    double pulse_duty;
    MaNoise white, pink, brown;
    Lfsr lfsr;
    Custom custom;
    float *note, *buf; /* noteBuffer, waveBuffer */
    size_t note_cap, buf_len, buf_cap;
    float (*paused)[2];
    size_t paused_len, paused_cap;
    int is_paused;
    uint64_t mix_cursor;
    int waveform_type;
    Envelope env;
    int background;
    float pan, gain_left, gain_right;
    int tempo, octave;
    double length, pause, duration;
    int dots;
    int play_it;
    double end_s; /* the platform clock instant the queued frames end at */
    /* with qbrt_qbasic_sound, the entries in buf and in paused, and the instants at which the last
     * QUEUE_ENTRIES + 1 of those in the queue start */
    Marks buf_marks, paused_marks;
    double start_s[QUEUE_ENTRIES + 1];
    uint64_t starts;
} Psg;

static Psg psgs[PSG_VOICES];

static double now_s(void) {
    return (double)qbrt_plat_time_ns() / 1e9;
}

static int oom(void) {
    qbrt_error(7);
    return 0;
}

static int buf_resize(Psg *p, size_t n, int fill_silence) {
    if (n > p->buf_cap) {
        float *b = realloc(p->buf, n * sizeof *b);
        if (!b)
            return oom();
        p->buf = b;
        p->buf_cap = n;
    }
    if (fill_silence && n > p->buf_len)
        memset(p->buf + p->buf_len, 0, (n - p->buf_len) * sizeof *p->buf);
    p->buf_len = n;
    return 1;
}

static void psg_set_frequency(Psg *p, double f) {
    wave_set_frequency(&p->wave, f);
    wave_set_frequency(&p->pulse, f);
    lfsr_set_frequency(&p->lfsr, (uint32_t)f);
    p->custom.frequency = f > 0.0f ? (float)f : 0.0f;
    custom_update(&p->custom);
}

static void psg_set_amplitude(Psg *p, double a) {
    a = clampd(a, VOLUME_MIN, VOLUME_MAX);
    p->wave.amplitude = a;
    p->white.amplitude = a;
    p->pink.amplitude = a;
    p->brown.amplitude = a;
    p->pulse.amplitude = a;
    p->lfsr.amplitude = clampd((float)a, VOLUME_MIN, VOLUME_MAX);
    p->custom.amplitude = (float)clampd((float)a, VOLUME_MIN, VOLUME_MAX);
}

static void psg_set_pan(Psg *p, float v) {
    float quarter_pi = (float)PI_D / 4.0f;
    p->pan = v < PAN_LEFT ? PAN_LEFT : (v > PAN_RIGHT ? PAN_RIGHT : v);
    float mapped = (p->pan + 1.0f) * quarter_pi;
    p->gain_left = cosf(mapped);
    p->gain_right = sinf(mapped);
}

static void psg_set_mml_pan(Psg *p, long v) {
    psg_set_pan(p, ((float)v / (float)MML_PAN_CENTER) - PAN_RIGHT);
}

static long psg_mml_pan(Psg *p) {
    return (long)((p->pan + PAN_RIGHT) * (float)MML_PAN_CENTER);
}

static void psg_set_mml_amplitude(Psg *p, long a) {
    psg_set_amplitude(p, (double)a / MML_VOLUME_MAX);
}

static long psg_mml_amplitude(Psg *p) {
    return lround(p->wave.amplitude * MML_VOLUME_MAX);
}

static void psg_set_waveform_type(Psg *p, int t) {
    switch (t) {
    case WF_SQUARE:
    case WF_SAWTOOTH:
    case WF_TRIANGLE:
    case WF_SINE:
        p->wave.type = t;
        break;
    default:
        break;
    }
    p->waveform_type = t;
}

static void psg_set_waveform_parameter(Psg *p, float v) {
    switch (p->waveform_type) {
    case WF_SQUARE: env_set_attack(&p->env, v); break;
    case WF_SAWTOOTH: env_set_decay(&p->env, v); break;
    case WF_TRIANGLE: env_set_sustain(&p->env, v); break;
    case WF_SINE: env_set_release(&p->env, v); break;
    case WF_NOISE_WHITE: p->white.lcg.state = (int32_t)v; break;
    case WF_NOISE_PINK: p->pink.lcg.state = (int32_t)v; break;
    case WF_NOISE_BROWNIAN: p->brown.lcg.state = (int32_t)v; break;
    case WF_NOISE_LFSR: p->lfsr.clock_rate = (uint32_t)v; lfsr_update_interval(&p->lfsr); break;
    case WF_PULSE: p->pulse_duty = v; break;
    default: break;
    }
}

static int psg_get(unsigned voice) {
    Psg *p = &psgs[voice];
    if (p->init)
        return 1;
    int rate = qbrt_plat_audio_rate();
    p->rate = rate > 0 ? (uint32_t)rate : 48000u;
    p->wave = (MaWave){WF_SQUARE, VOLUME_DEFAULT, FREQUENCY_DEFAULT, 0, 0, p->rate};
    p->wave.advance = wave_advance(p->rate, FREQUENCY_DEFAULT);
    p->pulse = p->wave;
    p->pulse_duty = PULSE_DUTY_DEFAULT;
    noise_init(&p->white);
    noise_init(&p->pink);
    noise_init(&p->brown);
    lfsr_init(&p->lfsr, p->rate);
    p->custom.frequency = FREQUENCY_DEFAULT;
    p->custom.amplitude = VOLUME_DEFAULT;
    p->custom.rate = p->rate;
    p->custom.phase = 0.0f;
    custom_default(&p->custom);
    p->custom.amplitude = VOLUME_DEFAULT;
    p->custom.frequency = FREQUENCY_DEFAULT;
    custom_update(&p->custom);
    p->env.sample_frames = 0;
    env_set_simple_ramp(&p->env, 0.0);
    p->tempo = MML_TEMPO_DEFAULT;
    p->octave = MML_OCTAVE_DEFAULT;
    p->length = MML_LENGTH_DEFAULT;
    p->pause = MML_PAUSE_DEFAULT;
    p->waveform_type = WF_SQUARE;
    psg_set_pan(p, PAN_CENTER);
    p->init = 1;
    qbrt_snd_attach(voice);
    return 1;
}

/* PSG::GenerateWaveform */
/* std::fmaf of audio.cpp (PSG::GenerateWaveform, mixing), written without a
   fused instruction (ADR-0002): the float product is exact in a double, TwoSum
   gives the rounding error of the double sum, and a sum that lies exactly on a
   float midpoint is nudged by that error so the single rounding to float is
   the correctly rounded result. */
static float fma_float(float a, float b, float c) {
    double p = (double)a * (double)b;
    double dc = (double)c;
    double s = p + dc;
    double t = s - p;
    double err = (p - (s - t)) + (dc - t);
    if (err != 0.0 && s == s && s - s == 0.0) {
        uint64_t bits;
        memcpy(&bits, &s, sizeof bits);
        if ((bits & 0x1FFFFFFFull) == 0x10000000ull) {
            int up = ((err > 0.0) == (s > 0.0));
            bits = up ? bits + 1 : bits - 1;
            double adj;
            memcpy(&adj, &bits, sizeof adj);
            return (float)adj;
        }
    }
    return (float)s;
}

static void psg_generate(Psg *p, double wave_duration, int mix) {
    uint64_t needed = (uint64_t)(wave_duration * p->rate);
    if (!needed || p->wave.frequency >= FREQUENCY_LIMIT || p->mix_cursor + needed > p->buf_len)
        return;
    if (needed > p->note_cap) {
        float *n = realloc(p->note, needed * sizeof *n);
        if (!n) {
            oom();
            return;
        }
        p->note = n;
        p->note_cap = needed;
    }
    memset(p->note, 0, needed * sizeof *p->note);
    switch (p->waveform_type) {
    case WF_SQUARE:
    case WF_SAWTOOTH:
    case WF_TRIANGLE:
    case WF_SINE:
        wave_read(&p->wave, p->wave.type, 0.5, p->note, needed);
        break;
    case WF_NOISE_WHITE:
        for (uint64_t i = 0; i < needed; i++)
            p->note[i] = noise_white(&p->white);
        break;
    case WF_NOISE_PINK:
        for (uint64_t i = 0; i < needed; i++)
            p->note[i] = noise_pink(&p->pink);
        break;
    case WF_NOISE_BROWNIAN:
        for (uint64_t i = 0; i < needed; i++)
            p->note[i] = noise_brownian(&p->brown);
        break;
    case WF_NOISE_LFSR:
        for (uint64_t i = 0; i < needed; i++)
            p->note[i] = lfsr_sample(&p->lfsr);
        break;
    case WF_PULSE:
        wave_read(&p->pulse, WF_SQUARE, p->pulse_duty, p->note, needed);
        break;
    case WF_CUSTOM:
        for (uint64_t i = 0; i < needed; i++)
            p->note[i] = custom_sample(&p->custom);
        break;
    default:
        break;
    }
    env_set_sample_frames(&p->env, needed);
    float *dest = p->buf + p->mix_cursor;
    if (mix) {
        for (uint64_t i = 0; i < needed; i++)
            dest[i] = fma_float(p->note[i], (float)env_volume(&p->env, i), dest[i]);
    } else {
        for (uint64_t i = 0; i < needed; i++)
            dest[i] = (float)(p->note[i] * env_volume(&p->env, i));
    }
}

int32_t qbrt_qbasic_sound;

/* An entry of the queue starts here, frame frames into the string that is made: a SOUND, or a
 * note's sound, or its rest (ADR-1914). */
static void queue_entry(Psg *p, uint64_t frame) {
    if (qbrt_qbasic_sound)
        p->buf_marks.at[p->buf_marks.n++ % (QUEUE_ENTRIES + 1)] = frame;
}

/* the sound that is not queued yet is dropped, and its entries */
static void drop_buffer(Psg *p) {
    p->buf_marks.n = 0;
    p->buf_len = 0;
}

/* the first mark that is kept */
static uint64_t marks_from(const Marks *m) {
    return m->n > QUEUE_ENTRIES + 1 ? m->n - (QUEUE_ENTRIES + 1) : 0;
}

static void push_frames(Psg *p, const float (*lr)[2], size_t n, Marks *m) {
    double now = now_s();
    if (p->end_s < now)
        p->end_s = now;
    for (uint64_t i = marks_from(m); i < m->n; i++)
        p->start_s[p->starts++ % (QUEUE_ENTRIES + 1)] = p->end_s + (double)m->at[i % (QUEUE_ENTRIES + 1)] / (double)p->rate;
    m->n = 0;
    p->end_s += (double)n / (double)p->rate;
    qbrt_snd_mix((unsigned)(p - psgs), &lr[0][0], n);
}

/* PSG::PushBufferForPlayback */
static void psg_push_buffer(Psg *p) {
    if (!p->buf_len) {
        p->buf_marks.n = 0;
        return;
    }
    size_t n = p->buf_len;
    float (*lr)[2] = malloc(n * sizeof *lr);
    if (!lr) {
        oom();
        return;
    }
    for (size_t i = 0; i < n; i++) {
        lr[i][0] = p->buf[i] * p->gain_left;
        lr[i][1] = p->buf[i] * p->gain_right;
    }
    if (p->is_paused) {
        if (p->paused_len + n > p->paused_cap) {
            size_t cap = p->paused_len + n;
            void *q = realloc(p->paused, cap * sizeof *p->paused);
            if (!q) {
                free(lr);
                oom();
                return;
            }
            p->paused = q;
            p->paused_cap = cap;
        }
        memcpy(p->paused + p->paused_len, lr, n * sizeof *lr);
        Marks *m = &p->paused_marks;
        for (uint64_t i = marks_from(&p->buf_marks); i < p->buf_marks.n; i++)
            m->at[m->n++ % (QUEUE_ENTRIES + 1)] = p->paused_len + p->buf_marks.at[i % (QUEUE_ENTRIES + 1)];
        p->buf_marks.n = 0;
        p->paused_len += n;
    } else {
        push_frames(p, (const float (*)[2])lr, n, &p->buf_marks);
    }
    free(lr);
    p->buf_len = 0;
    p->mix_cursor = 0;
}

static double remaining(const Psg *p) {
    double r = p->end_s - now_s();
    return r > 0 ? r : 0;
}

/* PSG::AwaitPlaybackCompletion */
static void psg_await(Psg *p) {
    if (p->is_paused)
        return;
    if (p->background) {
        /* a full queue: until the entry QUEUE_ENTRIES before the last one starts */
        if (qbrt_qbasic_sound && p->starts > QUEUE_ENTRIES) {
            double wait = p->start_s[p->starts % (QUEUE_ENTRIES + 1)] - now_s();
            if (wait > 0)
                qbrt_delay(wait);
        }
        return;
    }
    double t = remaining(p) * 0.95 - 0.25;
    if (t > 0)
        qbrt_delay(t);
}

static void psg_pause(Psg *p, int state) {
    p->is_paused = state;
    if (!state) {
        if (p->paused_len)
            push_frames(p, (const float (*)[2])p->paused, p->paused_len, &p->paused_marks);
        p->paused_len = 0;
    }
}

/* AudioEngine::PausePSGs and ResumePSGs: every voice, in order */
static void pause_voices(void) {
    for (unsigned v = 0; v < PSG_VOICES; v++)
        if (psg_get(v))
            psg_pause(&psgs[v], 1);
}

static void resume_voices(void) {
    for (unsigned v = 0; v < PSG_VOICES; v++)
        if (psg_get(v))
            psg_pause(&psgs[v], 0);
}

/* PSG::Sound */
static void psg_sound(Psg *p, double frequency, double ticks) {
    psg_set_frequency(p, frequency);
    double d = ticks / 18.2;
    drop_buffer(p);
    if (!buf_resize(p, (size_t)(d * p->rate), 1))
        return;
    memset(p->buf, 0, p->buf_len * sizeof *p->buf);
    psg_generate(p, d, 0);
    queue_entry(p, 0);
    psg_push_buffer(p);
    psg_await(p);
}

/* The strings X has left to go on with (PSG::stateStack): where each starts and where it goes on */
#define PLAY_STACK 8192
static struct {
    const uint8_t *start, *byte;
    int32_t len;
} play_stack[PLAY_STACK];
static int play_depth;

/* A string that runs already never ends when it is run again (nothing can change it meanwhile):
 * its notes would fill the memory first. */
static int play_runs(const uint8_t *start, int base) {
    for (int i = play_depth; i > base; i--)
        if (play_stack[i - 1].start == start)
            return 1;
    return 0;
}

/* PSG::Play. base: play_depth on entry, the caller puts it back */
static void psg_play_strings(Psg *p, const qbrt_str *mml, int base) {
    int currentChar = 0, processedChar = 0, numberEntered = 0, followUp = 0;
    int64_t number = 0;
    int noteShifted = 0, noteOffset = 0;
    double noDotDuration = 1.0 / (p->tempo / 60.0) * (4.0 / p->length);
    const uint8_t *start = (const uint8_t *)mml->chr, *byte = start;
    int32_t len = mml->len;
    double dotDuration;

    p->play_it = 0;
next_string:
    while ((len--) || followUp) {
        if (len < 0) {
            currentChar = ' ';
            goto follow_up;
        }
        currentChar = *byte++;
        if (isspace(currentChar) || ';' == currentChar)
            continue;
        processedChar = toupper(currentChar);

        if (processedChar == 'X') {
            if (len < 3) {
                qbrt_error(5);
                return;
            }
            const uint8_t *xbyte;
            int32_t xlen;
            if (!qbrt_varptr_bytes(byte, &xbyte, &xlen)) {
                qbrt_error(5);
                return;
            }
            if (play_depth == PLAY_STACK || (xlen && (xbyte == start || play_runs(xbyte, base)))) {
                /* the notes that are not queued yet are dropped */
                drop_buffer(p);
                p->mix_cursor = 0;
                p->play_it = 0;
                p->dots = 0;
                qbrt_error(6);
                return;
            }
            play_stack[play_depth].start = start;
            play_stack[play_depth].byte = byte + 3;
            play_stack[play_depth].len = len - 3;
            play_depth++;
            start = byte = xbyte;
            len = xlen;
            continue;
        } else if (currentChar == '=') {
            if (p->dots || numberEntered) {
                qbrt_error(5);
                return;
            }
            long double v;
            if (len < 3 || !qbrt_varptr_num(byte, 1, &v) || !(v > -2147483649.0L && v < 2147483648.0L)) {
                qbrt_error(5);
                return;
            }
            number = (int64_t)v;
            numberEntered = 2;
            byte += 3;
            len -= 3;
            continue;
        } else if (currentChar >= '0' && currentChar <= '9') {
            if (p->dots || numberEntered == 2) {
                qbrt_error(5);
                return;
            }
            if (!numberEntered) {
                number = 0;
                numberEntered = 1;
            }
            number = number * 10 + currentChar - 48;
            continue;
        } else if (currentChar == '.') {
            if (followUp != 7 && followUp != 1 && followUp != 4) {
                qbrt_error(5);
                return;
            }
            p->dots++;
            continue;
        }

    follow_up:
        if (followUp == 16) { /* S */
            if (currentChar == '-') {
                psg_set_mml_pan(p, psg_mml_pan(p) - 1);
                followUp = 0;
                continue;
            } else if (currentChar == '+') {
                psg_set_mml_pan(p, psg_mml_pan(p) + 1);
                followUp = 0;
                continue;
            }
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if (number < 0 || number > 100) {
                qbrt_error(5);
                return;
            }
            psg_set_mml_pan(p, (long)number);
            followUp = 0;
            if (len < 0)
                break;
        } else if (followUp == 15) { /* Y */
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if (number < 0 || number > 100) {
                qbrt_error(5);
                return;
            }
            psg_set_waveform_parameter(p, (float)number / (float)100);
            followUp = 0;
            if (len < 0)
                break;
        } else if (followUp >= 11 && followUp <= 14) { /* / \ ^ _ */
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if (number < 0 || number > 100) {
                qbrt_error(5);
                return;
            }
            double v = (double)number / 100.0;
            if (followUp == 14)
                env_set_release(&p->env, v);
            else if (followUp == 13)
                env_set_sustain(&p->env, v);
            else if (followUp == 12)
                env_set_decay(&p->env, v);
            else
                env_set_attack(&p->env, v);
            followUp = 0;
            if (len < 0)
                break;
        } else if (followUp == 10) { /* Q */
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if (number < 0 || number > 100) {
                qbrt_error(5);
                return;
            }
            env_set_simple_ramp(&p->env, (double)number / 100.0);
            followUp = 0;
            if (len < 0)
                break;
        } else if (followUp == 9) { /* @ W */
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if ((int32_t)number <= WF_NONE || (int32_t)number >= WF_COUNT) {
                qbrt_error(5);
                return;
            }
            psg_set_waveform_type(p, (int32_t)number);
            followUp = 0;
            if (len < 0)
                break;
        } else if (followUp == 8) { /* V */
            if (currentChar == '-') {
                psg_set_mml_amplitude(p, psg_mml_amplitude(p) - 1);
                followUp = 0;
                continue;
            } else if (currentChar == '+') {
                psg_set_mml_amplitude(p, psg_mml_amplitude(p) + 1);
                followUp = 0;
                continue;
            }
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if (number < 0 || number > MML_VOLUME_MAX) {
                qbrt_error(5);
                return;
            }
            psg_set_amplitude(p, (double)number / MML_VOLUME_MAX);
            followUp = 0;
            if (len < 0)
                break;
        } else if (followUp == 7) { /* P R */
            if (numberEntered) {
                numberEntered = 0;
                if (number < 1 || number > 64) {
                    qbrt_error(5);
                    return;
                }
                p->duration = 1.0 / (p->tempo / 60.0) * (4.0 / ((double)number));
            } else {
                p->duration = noDotDuration;
            }
            dotDuration = p->duration;
            for (int i = 0; i < p->dots; i++) {
                dotDuration /= 2.0;
                p->duration += dotDuration;
            }
            p->dots = 0;
            uint64_t noteFrames = (uint64_t)(p->duration * p->rate);
            if (p->mix_cursor + noteFrames > p->buf_len && !buf_resize(p, p->mix_cursor + noteFrames, 1))
                return;
            if (currentChar != ',') {
                queue_entry(p, p->mix_cursor);
                p->mix_cursor += noteFrames;
            }
            p->play_it = 1;
            followUp = 0;
            if (currentChar == ',')
                continue;
            if (len < 0)
                break;
        } else if (followUp == 6) { /* T */
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if (number < MML_TEMPO_MIN || number > MML_TEMPO_MAX)
                number = MML_TEMPO_DEFAULT;
            p->tempo = (int)number;
            noDotDuration = 1.0 / (p->tempo / 60.0) * (4.0 / p->length);
            followUp = 0;
            if (len < 0)
                break;
        } else if (followUp == 5) { /* M */
            if (numberEntered) {
                qbrt_error(5);
                return;
            }
            switch (processedChar) {
            case 'L': p->pause = 0.0; break;
            case 'N': p->pause = 1.0 / 8.0; break;
            case 'S': p->pause = 1.0 / 4.0; break;
            case 'B':
                if (!p->background) {
                    if (p->play_it) {
                        p->play_it = 0;
                        psg_push_buffer(p);
                        psg_await(p);
                    }
                    p->background = 1;
                }
                break;
            case 'F': p->background = 0; break;
            default:
                qbrt_error(5);
                return;
            }
            followUp = 0;
            continue;
        } else if (followUp == 4) { /* N */
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if (number > 84) {
                qbrt_error(5);
                return;
            }
            noteOffset = -45 + (int)number;
            goto follow_up_1;
        } else if (followUp == 3) { /* O */
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if (number < 0 || number > 7) {
                qbrt_error(5);
                return;
            }
            p->octave = (int)number;
            followUp = 0;
            if (len < 0)
                break;
        } else if (followUp == 2) { /* L */
            if (!numberEntered) {
                qbrt_error(5);
                return;
            }
            numberEntered = 0;
            if (number < 1 || number > 64) {
                qbrt_error(5);
                return;
            }
            p->length = (double)number;
            noDotDuration = 1.0 / (p->tempo / 60.0) * (4.0 / p->length);
            followUp = 0;
            if (len < 0)
                break;
        } else if (followUp == 1) { /* A-G */
            if (currentChar == '-') {
                if (noteShifted || numberEntered) {
                    qbrt_error(5);
                    return;
                }
                noteShifted = 1;
                noteOffset--;
                continue;
            }
            if (currentChar == '+' || currentChar == '#') {
                if (noteShifted || numberEntered) {
                    qbrt_error(5);
                    return;
                }
                noteShifted = 1;
                noteOffset++;
                continue;
            }

        follow_up_1:
            if (numberEntered) {
                numberEntered = 0;
                if (number < 0 || number > 64) {
                    qbrt_error(5);
                    return;
                }
                if (!number)
                    p->duration = noDotDuration;
                else
                    p->duration = 1.0 / (p->tempo / 60.0) * (4.0 / ((double)number));
            } else {
                p->duration = noDotDuration;
            }
            dotDuration = p->duration;
            for (int i = 0; i < p->dots; i++) {
                dotDuration /= 2.0;
                p->duration += dotDuration;
            }
            p->dots = 0;
            psg_set_frequency(p, pow(2.0, ((double)noteOffset) / 12.0) * 440.0);
            uint64_t noteFrames = (uint64_t)(p->duration * p->rate);
            if (p->mix_cursor + noteFrames > p->buf_len && !buf_resize(p, p->mix_cursor + noteFrames, 1))
                return;
            if (noteOffset > -45)
                psg_generate(p, p->duration * (1.0 - p->pause), p->mix_cursor != p->buf_len);
            if (currentChar != ',') {
                queue_entry(p, p->mix_cursor);
                if (noteOffset > -45 && p->pause > 0)
                    queue_entry(p, p->mix_cursor + (uint64_t)(p->duration * (1.0 - p->pause) * p->rate));
                p->mix_cursor += noteFrames;
            }
            p->play_it = 1;
            noteShifted = 0;
            followUp = 0;
            if (currentChar == ',')
                continue;
            if (len < 0)
                break;
        }

        if (processedChar >= 'A' && processedChar <= 'G') {
            switch (processedChar) {
            case 'A': noteOffset = 9; break;
            case 'B': noteOffset = 11; break;
            case 'C': noteOffset = 0; break;
            case 'D': noteOffset = 2; break;
            case 'E': noteOffset = 4; break;
            case 'F': noteOffset = 5; break;
            case 'G': noteOffset = 7; break;
            }
            noteOffset = noteOffset + (p->octave - 2) * 12 - 9;
            followUp = 1;
            continue;
        } else if (processedChar == 'L') {
            followUp = 2;
            continue;
        } else if (processedChar == 'M') {
            followUp = 5;
            continue;
        } else if (processedChar == 'N') {
            followUp = 4;
            continue;
        } else if (processedChar == 'O') {
            followUp = 3;
            continue;
        } else if (processedChar == 'T') {
            followUp = 6;
            continue;
        } else if (processedChar == '<') {
            if (--p->octave < 0)
                p->octave = 0;
            continue;
        } else if (processedChar == '>') {
            if (++p->octave > 6)
                p->octave = 6;
            continue;
        } else if (processedChar == 'P' || processedChar == 'R') {
            followUp = 7;
            continue;
        } else if (processedChar == 'V') {
            followUp = 8;
            continue;
        } else if (processedChar == '@' || processedChar == 'W') {
            followUp = 9;
            continue;
        } else if (processedChar == 'Q') {
            followUp = 10;
            continue;
        } else if (processedChar == '/') {
            followUp = 11;
            continue;
        } else if (processedChar == '\\') {
            followUp = 12;
            continue;
        } else if (processedChar == '^') {
            followUp = 13;
            continue;
        } else if (processedChar == '_') {
            followUp = 14;
            continue;
        } else if (processedChar == 'Y') {
            followUp = 15;
            continue;
        } else if (processedChar == 'S') {
            followUp = 16;
            continue;
        }
        qbrt_error(5);
        return;
    }

    if (numberEntered || followUp) {
        qbrt_error(5);
        return;
    }
    if (p->play_it) {
        psg_push_buffer(p);
        psg_await(p);
    }
    if (play_depth > base) {
        play_depth--;
        start = play_stack[play_depth].start;
        byte = play_stack[play_depth].byte;
        len = play_stack[play_depth].len;
        goto next_string;
    }
}

static void psg_play(Psg *p, const qbrt_str *mml) {
    int base = play_depth;
    if (!mml || !mml->len)
        return;
    psg_play_strings(p, mml, base);
    play_depth = base;
}

/* ---- the statements --------------------------------------------------- */

void qbrt_beep(void) {
    if (qbrt_new_error)
        return;
    qbrt_plat_beep();
}

/* AudioEngine::PlayMML: with a string for a further voice, every voice is paused, the strings are
 * played from voice 3 down to voice 0, and every voice is resumed together */
void qbrt_play(qbrt_str *s1, qbrt_str *s2, qbrt_str *s3, qbrt_str *s4, int32_t passed) {
    if (qbrt_new_error)
        return;
    if (!passed) {
        if (psg_get(0))
            psg_play(&psgs[0], s1);
        qbrt_snd_voices();
        return;
    }
    pause_voices();
    if ((passed & 4) && psg_get(3))
        psg_play(&psgs[3], s4);
    if ((passed & 2) && psg_get(2))
        psg_play(&psgs[2], s3);
    if ((passed & 1) && psg_get(1))
        psg_play(&psgs[1], s2);
    if (psg_get(0))
        psg_play(&psgs[0], s1);
    resume_voices();
    qbrt_snd_voices();
}

/* AudioEngine::DefineWaveform: the bytes of a _BYTE array, or the first frames of them, are voice's waveform */
void qbrt_wave(uint32_t voice, const void *data, int64_t bytes, uint32_t frames, int32_t passed) {
    if (qbrt_new_error)
        return;
    if (voice >= PSG_VOICES) {
        qbrt_error(5);
        return;
    }
    uint32_t length = bytes > 0 ? (uint32_t)bytes : 0;
    if (passed && frames <= length)
        length = frames;
    if (length < CUSTOM_WAVEFORM_FRAMES_MIN) {
        qbrt_error(5);
        return;
    }
    if (psg_get(voice) && !custom_set(&psgs[voice].custom, (const int8_t *)data, length))
        oom();
}

/* func_play: the seconds still to play of a voice (0 when the voice is out of range) */
double qbrt_play_func(uint32_t voice, int32_t passed) {
    if (qbrt_new_error)
        return 0.0;
    voice = (passed && voice < PSG_VOICES) ? voice : 0;
    qbrt_snd_poll();
    if (!psg_get(voice))
        return 0.0;
    return remaining(&psgs[voice]);
}

/* sub_sound / AudioEngine::PlayWaveform. passed: 1 frequency and duration given,
 * 2 volume, 4 pan, 8 waveform, 16 waveform parameter, 32 voice; option 1 WAIT, 2 RESUME. */
void qbrt_sound(float frequency, float ticks, float volume, float pan, int32_t waveform, float param, uint32_t voice,
                int32_t option, int32_t passed) {
    if (qbrt_new_error)
        return;
    if (!option && !passed) {
        qbrt_error(5);
        return;
    }
    if (option == 1)
        pause_voices();
    if (passed & 1) {
        if (frequency == 0.0f)
            frequency = FREQUENCY_LIMIT;
        if (frequency < FREQUENCY_MIN || frequency > FREQUENCY_MAX || ticks < 0.0f || ticks > 65535.0f) {
            qbrt_error(5);
            return;
        }
        if (passed & 32) {
            if (voice >= PSG_VOICES) {
                qbrt_error(5);
                return;
            }
        } else {
            voice = 0;
        }
        if (!psg_get(voice))
            return;
        Psg *p = &psgs[voice];
        if (passed & 2) {
            if (volume < VOLUME_MIN || volume > VOLUME_MAX) {
                qbrt_error(5);
                return;
            }
            psg_set_amplitude(p, volume);
        }
        if (passed & 4) {
            if (pan < PAN_LEFT || pan > PAN_RIGHT) {
                qbrt_error(5);
                return;
            }
            psg_set_pan(p, pan);
        }
        if (passed & 8) {
            if (waveform <= WF_NONE || waveform >= WF_COUNT) {
                qbrt_error(5);
                return;
            }
            psg_set_waveform_type(p, waveform);
        }
        if (passed & 16) {
            if (waveform == WF_PULSE && (param < PULSE_DUTY_MIN || param > PULSE_DUTY_MAX)) {
                qbrt_error(5);
                return;
            }
            psg_set_waveform_parameter(p, param);
        }
        if (ticks > 0.0f)
            psg_sound(p, frequency, ticks);
    }
    if (option == 2)
        resume_voices();
    qbrt_snd_voices();
}
