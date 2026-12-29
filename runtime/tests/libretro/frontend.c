/*
 * A minimal libretro frontend for tests (docs/adr/1069-*.md): loads a core
 * built by scripts/libretro-core.sh, runs it with scripted input and checks
 * what it shows and plays. No window, no audio device, no clock: retro_run
 * is called back to back.
 *
 * usage: retro-frontend [options] CORE [CONTENT]
 *   --runs N          call retro_run at most N times (default 3600); the run
 *                     ends earlier when the core asks to shut down
 *   --save-dir DIR    the save directory the core is given (default: the
 *                     current directory)
 *   --no-save-dir     give the core no save directory (it then starts the
 *                     program in the content's directory)
 *   --input FILE      scripted input, one event per line ('#' comments):
 *                       RUN pad BUTTON 0|1     b a y x l r l2 r2 l3 r3
 *                                              select start up down left right
 *                       RUN analog left|right x|y VALUE   -32768 to 32767
 *                       RUN abutton l2|r2 VALUE           0 to 32767
 *                       RUN key down|up KEYCODE [MODS]    a RETROK_* number and
 *                                              RETROKMOD_* bits, to the
 *                                              keyboard callback
 *                       RUN pointer X Y         -32767 to 32767
 *                       RUN mouse left|right|middle|wheelup|wheeldown 0|1
 *                       RUN device PORT DEVICE  retro_set_controller_port_device
 *                     RUN counts retro_run calls from 0; an event takes effect
 *                     before that call and a state holds until changed.
 *   --ref-frames DIR  the frames the core shows, counted from 0, must equal
 *                     DIR/frame-NNNNNN.png wherever that exists (the headless
 *                     backend's QBRT_FRAME_DIR output, all four bytes of every
 *                     pixel), and DIR may hold no frame past the last one shown
 *   --ref-wav FILE    the audio played must be FILE's samples (a QBRT_AUDIO_WAV
 *                     capture) converted as the core converts them
 *   --audio FILE      write the audio played to FILE, 16-bit stereo frames
 *   --shutdown        fail unless the core asked to shut down
 *   --open-stdin      make stdin an empty pipe whose write end stays open, so
 *                     a read of descriptor 0 would never return
 *   --program-status  when nothing failed, exit with the program's status
 *                     (the core logs it at info level when the program
 *                     ends), or 1 if the program did not end
 * Frames of zero words before the program's first frame (the core's
 * placeholder) are not counted; a dupe (NULL frame) is not a frame; nor is a
 * frame _AUTODISPLAY's clock staged (the frontend sets
 * QBRT_LIBRETRO_MARK_AUTODISPLAY, and the core then logs "autodisplay frame"
 * at debug level before each), since how many there are depends on the
 * host's speed and the headless backend writes none. Every
 * frame must have the size of the geometry last announced, within the
 * maximum. A summary goes to stderr; the core's console output is its own
 * stdout.
 */
#define _XOPEN_SOURCE 700
#include "../../backends/libretro/libretro.h"

#include <dirent.h>
#include <errno.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#ifdef _WIN32
#include <fcntl.h>
#include <io.h>
#include <windows.h>
#define dlopen(path, flags) ((void *)LoadLibraryA(path))
#define dlsym(lib, name) ((void *)GetProcAddress((HMODULE)(lib), (name)))
#define dlerror() "LoadLibrary failed"
#define pipe(fd) _pipe((fd), 4096, _O_BINARY)
#define setenv(name, value, overwrite) _putenv_s((name), (value))
#else
#include <dlfcn.h>
#endif

#if defined(__GNUC__)
#pragma GCC diagnostic ignored "-Wunused-function"
#endif
#define STB_IMAGE_STATIC
#define STBI_ONLY_PNG
#define STBI_NO_LINEAR
#define STBI_NO_HDR
#define STBI_NO_SIMD
#define STB_IMAGE_IMPLEMENTATION
#include "../../gfx/stb/stb_image.h"

static struct {
    unsigned (*api_version)(void);
    void (*set_environment)(retro_environment_t);
    void (*set_video_refresh)(retro_video_refresh_t);
    void (*set_audio_sample)(retro_audio_sample_t);
    void (*set_audio_sample_batch)(retro_audio_sample_batch_t);
    void (*set_input_poll)(retro_input_poll_t);
    void (*set_input_state)(retro_input_state_t);
    void (*set_controller_port_device)(unsigned, unsigned);
    void (*init)(void);
    void (*deinit)(void);
    void (*get_system_info)(struct retro_system_info *);
    void (*get_system_av_info)(struct retro_system_av_info *);
    bool (*load_game)(const struct retro_game_info *);
    void (*unload_game)(void);
    void (*run)(void);
} core;

static const char *save_dir = ".";
static const char *ref_frames;
static int failed, shutdown_asked, program_status = -1;
static long run_no, frames_shown, dupes, placeholders, geometry_changes, compared, autodisplayed;
static int next_auto;
static unsigned geom_w, geom_h, max_w, max_h;
static retro_keyboard_event_t keyboard;

static int16_t *played;
static size_t played_n, played_cap; /* frames */

/* input state */
static int16_t joypad[16], analog[2][2], abutton[16], pointer[2], mouse[16];

static void fail(const char *fmt, ...) {
    va_list ap;
    fprintf(stderr, "retro-frontend: ");
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
    failed = 1;
}

static void die(const char *fmt, ...) {
    va_list ap;
    fprintf(stderr, "retro-frontend: ");
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
    exit(2);
}

static void log_printf(enum retro_log_level level, const char *fmt, ...) {
    va_list ap;
    if (level == RETRO_LOG_DEBUG && !strcmp(fmt, "autodisplay frame\n")) {
        next_auto = 1;
        return;
    }
    if (level == RETRO_LOG_INFO && !strcmp(fmt, "%s")) {
        const char *s, *end;
        va_start(ap, fmt);
        s = va_arg(ap, const char *);
        va_end(ap);
        end = strstr(s, ": the program ended with status ");
        if (end)
            program_status = atoi(end + strlen(": the program ended with status "));
    }
    fprintf(stderr, "core: ");
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
}

static bool environment(unsigned cmd, void *data) {
    switch (cmd) {
    case RETRO_ENVIRONMENT_GET_CAN_DUPE:
        *(bool *)data = true;
        return true;
    case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT:
        return *(const enum retro_pixel_format *)data == RETRO_PIXEL_FORMAT_XRGB8888;
    case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY:
    case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY:
        *(const char **)data = save_dir;
        return save_dir != NULL;
    case RETRO_ENVIRONMENT_GET_LOG_INTERFACE:
        ((struct retro_log_callback *)data)->log = log_printf;
        return true;
    case RETRO_ENVIRONMENT_SET_KEYBOARD_CALLBACK:
        keyboard = ((const struct retro_keyboard_callback *)data)->callback;
        return true;
    case RETRO_ENVIRONMENT_SET_GEOMETRY: {
        const struct retro_game_geometry *g = data;
        if (g->base_width > max_w || g->base_height > max_h)
            fail("run %ld: geometry %ux%u beyond the maximum %ux%u", run_no, g->base_width, g->base_height, max_w, max_h);
        geom_w = g->base_width;
        geom_h = g->base_height;
        geometry_changes++;
        return true;
    }
    case RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO: {
        const struct retro_system_av_info *av = data;
        geom_w = av->geometry.base_width;
        geom_h = av->geometry.base_height;
        max_w = av->geometry.max_width;
        max_h = av->geometry.max_height;
        geometry_changes++;
        return true;
    }
    case RETRO_ENVIRONMENT_SHUTDOWN:
        shutdown_asked = 1;
        return true;
    case RETRO_ENVIRONMENT_SET_SUPPORT_NO_GAME:
    case RETRO_ENVIRONMENT_SET_INPUT_DESCRIPTORS:
        return true;
    default:
        return false;
    }
}

static int all_zero(const uint32_t *px, unsigned w, unsigned h) {
    size_t i, n = (size_t)w * h;
    for (i = 0; i < n; i++)
        if (px[i])
            return 0;
    return 1;
}

static void compare_frame(const uint32_t *px, unsigned w, unsigned h, long k) {
    char path[4096];
    unsigned char *ref;
    int rw, rh, comp;
    size_t i;
    FILE *f;
    snprintf(path, sizeof path, "%s/frame-%06ld.png", ref_frames, k);
    if (!(f = fopen(path, "rb")))
        return;
    fclose(f);
    compared++;
    ref = stbi_load(path, &rw, &rh, &comp, 4);
    if (!ref) {
        fail("cannot read %s", path);
        return;
    }
    if ((unsigned)rw != w || (unsigned)rh != h) {
        fail("frame %ld is %ux%u, %s is %dx%d", k, w, h, path, rw, rh);
    } else {
        for (i = 0; i < (size_t)w * h; i++) {
            uint32_t p = px[i];
            const unsigned char *r = ref + i * 4;
            if (r[0] != ((p >> 16) & 255) || r[1] != ((p >> 8) & 255) || r[2] != (p & 255) || r[3] != (p >> 24)) {
                fail("frame %ld differs from %s at pixel %zu, %zu: %08x", k, path, i % w, i / w, (unsigned)p);
                break;
            }
        }
    }
    stbi_image_free(ref);
}

static void video(const void *data, unsigned w, unsigned h, size_t pitch) {
    if (!data) {
        dupes++;
        return;
    }
    if (w != geom_w || h != geom_h)
        fail("run %ld: a %ux%u frame, the geometry is %ux%u", run_no, w, h, geom_w, geom_h);
    if (pitch != (size_t)w * 4)
        fail("run %ld: pitch %zu for width %u", run_no, pitch, w);
    if (next_auto) {
        next_auto = 0;
        autodisplayed++;
        return;
    }
    if (frames_shown == 0 && all_zero(data, w, h)) {
        placeholders++;
        return;
    }
    if (ref_frames)
        compare_frame(data, w, h, frames_shown);
    frames_shown++;
}

static void audio_sample(int16_t l, int16_t r) {
    (void)l;
    (void)r;
    fail("run %ld: the core used the single-sample audio callback", run_no);
}

static size_t audio_batch(const int16_t *data, size_t frames) {
    if (played_n + frames > played_cap) {
        played_cap = (played_n + frames) * 2;
        played = realloc(played, played_cap * 2 * sizeof *played);
        if (!played)
            abort();
    }
    memcpy(played + played_n * 2, data, frames * 2 * sizeof *data);
    played_n += frames;
    return frames;
}

static void input_poll(void) {
}

static int16_t input_state(unsigned port, unsigned device, unsigned index, unsigned id) {
    if (port != 0)
        return 0;
    switch (device) {
    case RETRO_DEVICE_JOYPAD:
        return id < 16 ? joypad[id] : 0;
    case RETRO_DEVICE_ANALOG:
        if (index == RETRO_DEVICE_INDEX_ANALOG_BUTTON)
            return id < 16 ? abutton[id] : 0;
        return index < 2 && id < 2 ? analog[index][id] : 0;
    case RETRO_DEVICE_POINTER:
        return id < 2 ? pointer[id] : 0;
    case RETRO_DEVICE_MOUSE:
        return id < 16 ? mouse[id] : 0;
    }
    return 0;
}

/* ---- the input script ---------------------------------------------------- */

typedef struct {
    long run;
    char what[16], a[16], b[16];
    long v, w;
} event;

static event *events;
static size_t n_events, next_event;

static int lookup(const char *name, const char *const *names, const int *ids, int n) {
    int i;
    for (i = 0; i < n; i++)
        if (!strcmp(name, names[i]))
            return ids[i];
    return -1;
}

static void load_input(const char *path) {
    char line[256];
    long lineno = 0;
    FILE *f = fopen(path, "r");
    if (!f)
        die("cannot read %s: %s", path, strerror(errno));
    while (fgets(line, sizeof line, f)) {
        event e;
        char *hash = strchr(line, '#');
        int n;
        lineno++;
        if (hash)
            *hash = 0;
        memset(&e, 0, sizeof e);
        n = sscanf(line, "%ld %15s %15s %15s %ld", &e.run, e.what, e.a, e.b, &e.v);
        if (n <= 0)
            continue;
        if (n < 3)
            die("%s line %ld: cannot read it", path, lineno);
        if (!strcmp(e.what, "key")) {
            if (sscanf(line, "%ld %15s %15s %ld %ld", &e.run, e.what, e.a, &e.v, &e.w) < 4)
                die("%s line %ld: key down|up KEYCODE [MODS]", path, lineno);
        } else if (!strcmp(e.what, "pointer") || !strcmp(e.what, "device")) {
            if (sscanf(line, "%ld %15s %ld %ld", &e.run, e.what, &e.v, &e.w) != 4)
                die("%s line %ld: %s takes two numbers", path, lineno, e.what);
        } else if (!strcmp(e.what, "pad") || !strcmp(e.what, "abutton") || !strcmp(e.what, "mouse")) {
            if (sscanf(line, "%ld %15s %15s %ld", &e.run, e.what, e.a, &e.v) != 4)
                die("%s line %ld: %s NAME VALUE", path, lineno, e.what);
        } else if (!strcmp(e.what, "analog")) {
            if (n != 5)
                die("%s line %ld: analog left|right x|y VALUE", path, lineno);
        } else {
            die("%s line %ld: unknown event %s", path, lineno, e.what);
        }
        if (n_events && e.run < events[n_events - 1].run)
            die("%s line %ld: runs must not go back", path, lineno);
        events = realloc(events, (n_events + 1) * sizeof *events);
        if (!events)
            abort();
        events[n_events++] = e;
    }
    fclose(f);
}

static void apply(const event *e, const char *path) {
    static const char *const pads[] = {"b", "y", "select", "start", "up", "down", "left", "right",
                                       "a", "x", "l", "r", "l2", "r2", "l3", "r3"};
    static const int pad_ids[] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15};
    static const char *const mice[] = {"left", "right", "wheelup", "wheeldown", "middle"};
    static const int mouse_ids[] = {RETRO_DEVICE_ID_MOUSE_LEFT, RETRO_DEVICE_ID_MOUSE_RIGHT,
                                    RETRO_DEVICE_ID_MOUSE_WHEELUP, RETRO_DEVICE_ID_MOUSE_WHEELDOWN,
                                    RETRO_DEVICE_ID_MOUSE_MIDDLE};
    int id;
    if (!strcmp(e->what, "pad")) {
        if ((id = lookup(e->a, pads, pad_ids, 16)) < 0)
            die("%s: no RetroPad button %s", path, e->a);
        joypad[id] = (int16_t)(e->v != 0);
    } else if (!strcmp(e->what, "abutton")) {
        if ((id = lookup(e->a, pads, pad_ids, 16)) < 0)
            die("%s: no RetroPad button %s", path, e->a);
        abutton[id] = (int16_t)e->v;
    } else if (!strcmp(e->what, "analog")) {
        int side = !strcmp(e->a, "right"), axis = !strcmp(e->b, "y");
        analog[side][axis] = (int16_t)e->v;
    } else if (!strcmp(e->what, "pointer")) {
        pointer[0] = (int16_t)e->v;
        pointer[1] = (int16_t)e->w;
    } else if (!strcmp(e->what, "mouse")) {
        if ((id = lookup(e->a, mice, mouse_ids, 5)) < 0)
            die("%s: no mouse button %s", path, e->a);
        mouse[id] = (int16_t)(e->v != 0);
    } else if (!strcmp(e->what, "device")) {
        core.set_controller_port_device((unsigned)e->v, (unsigned)e->w);
    } else if (!strcmp(e->what, "key")) {
        if (!keyboard)
            die("%s: the core set no keyboard callback", path);
        keyboard(!strcmp(e->a, "down"), (unsigned)e->v, 0, (uint16_t)e->w);
    }
}

/* ---- the reference audio ------------------------------------------------- */

/* The core's conversion (runtime/backends/libretro/libretro.c, sample16). */
static int16_t to16(float f) {
    float v;
    if (!(f == f))
        return 0;
    if (f > 1.0f)
        f = 1.0f;
    if (f < -1.0f)
        f = -1.0f;
    v = f * 32767.0f;
    return (int16_t)(v < 0 ? v - 0.5f : v + 0.5f);
}

static uint32_t le32(const unsigned char *b) {
    return (uint32_t)b[0] | (uint32_t)b[1] << 8 | (uint32_t)b[2] << 16 | (uint32_t)b[3] << 24;
}

static void check_wav(const char *path) {
    unsigned char h[44], b[4];
    size_t n, i;
    FILE *f = fopen(path, "rb");
    if (!f)
        die("cannot read %s: %s", path, strerror(errno));
    if (fread(h, 1, sizeof h, f) != sizeof h || memcmp(h, "RIFF", 4) || memcmp(h + 36, "data", 4) || h[20] != 3 || h[22] != 2)
        die("%s is not a stereo float WAV from the headless backend", path);
    n = le32(h + 40) / 8;
    if (n != played_n)
        fail("%zu audio frames played, %s has %zu", played_n, path, n);
    for (i = 0; i < n * 2 && i < played_n * 2; i++) {
        uint32_t u;
        float s;
        if (fread(b, 1, 4, f) != 4)
            die("%s ends early", path);
        u = le32(b);
        memcpy(&s, &u, 4);
        if (to16(s) != played[i]) {
            fail("audio frame %zu channel %zu: played %d, %s gives %d", i / 2, i % 2, played[i], path, to16(s));
            break;
        }
    }
    fclose(f);
}

/* No reference frame past the last frame shown. */
static void check_no_more_frames(void) {
    DIR *d = opendir(ref_frames);
    struct dirent *e;
    long k;
    if (!d)
        die("cannot read %s: %s", ref_frames, strerror(errno));
    while ((e = readdir(d)) != NULL)
        if (sscanf(e->d_name, "frame-%ld.png", &k) == 1 && k >= frames_shown)
            fail("%s/%s: the core showed only %ld frames", ref_frames, e->d_name, frames_shown);
    closedir(d);
}

static void write_audio(const char *path) {
    FILE *f = fopen(path, "wb");
    if (!f || (played_n && fwrite(played, 2 * sizeof *played, played_n, f) != played_n) || fclose(f))
        die("cannot write %s: %s", path, strerror(errno));
}

static void *sym(void *lib, const char *name) {
    void *p = dlsym(lib, name);
    if (!p)
        die("the core has no %s", name);
    return p;
}

#define LOAD(field, name) *(void **)(&core.field) = sym(lib, name)

int main(int argc, char **argv) {
    long runs = 3600;
    const char *input = NULL, *ref_wav = NULL, *audio = NULL, *content = NULL, *core_path;
    int need_shutdown = 0, pass_status = 0, i;
    void *lib;
    struct retro_system_info si;
    struct retro_system_av_info av;
    struct retro_game_info game;
    for (i = 1; i < argc && argv[i][0] == '-' && argv[i][1] == '-'; i++) {
        const char *o = argv[i];
        if (!strcmp(o, "--shutdown")) {
            need_shutdown = 1;
            continue;
        }
        if (!strcmp(o, "--open-stdin")) {
            int fd[2];
            if (pipe(fd) != 0 || dup2(fd[0], 0) < 0)
                die("stdin pipe: %s", strerror(errno));
            close(fd[0]);
            continue;
        }
        if (!strcmp(o, "--no-save-dir")) {
            save_dir = NULL;
            continue;
        }
        if (!strcmp(o, "--program-status")) {
            pass_status = 1;
            continue;
        }
        if (i + 1 >= argc)
            die("%s needs a value", o);
        if (!strcmp(o, "--runs"))
            runs = atol(argv[++i]);
        else if (!strcmp(o, "--save-dir"))
            save_dir = argv[++i];
        else if (!strcmp(o, "--input"))
            input = argv[++i];
        else if (!strcmp(o, "--ref-frames"))
            ref_frames = argv[++i];
        else if (!strcmp(o, "--ref-wav"))
            ref_wav = argv[++i];
        else if (!strcmp(o, "--audio"))
            audio = argv[++i];
        else
            die("unknown option %s", o);
    }
    if (i >= argc || argc - i > 2)
        die("usage: retro-frontend [options] CORE [CONTENT]");
    core_path = argv[i];
    if (i + 1 < argc)
        content = argv[i + 1];
    if (input)
        load_input(input);
    if (setenv("QBRT_LIBRETRO_MARK_AUTODISPLAY", "1", 1) != 0)
        die("setenv failed");

    lib = dlopen(core_path, RTLD_NOW | RTLD_LOCAL);
    if (!lib)
        die("cannot load %s: %s", core_path, dlerror());
    LOAD(api_version, "retro_api_version");
    LOAD(set_environment, "retro_set_environment");
    LOAD(set_video_refresh, "retro_set_video_refresh");
    LOAD(set_audio_sample, "retro_set_audio_sample");
    LOAD(set_audio_sample_batch, "retro_set_audio_sample_batch");
    LOAD(set_input_poll, "retro_set_input_poll");
    LOAD(set_input_state, "retro_set_input_state");
    LOAD(set_controller_port_device, "retro_set_controller_port_device");
    LOAD(init, "retro_init");
    LOAD(deinit, "retro_deinit");
    LOAD(get_system_info, "retro_get_system_info");
    LOAD(get_system_av_info, "retro_get_system_av_info");
    LOAD(load_game, "retro_load_game");
    LOAD(unload_game, "retro_unload_game");
    LOAD(run, "retro_run");
    if (core.api_version() != RETRO_API_VERSION)
        die("API version %u", core.api_version());

    core.set_environment(environment);
    core.set_video_refresh(video);
    core.set_audio_sample(audio_sample);
    core.set_audio_sample_batch(audio_batch);
    core.set_input_poll(input_poll);
    core.set_input_state(input_state);
    core.init();
    core.get_system_info(&si);
    memset(&game, 0, sizeof game);
    game.path = content;
    if (!core.load_game(content ? &game : NULL))
        die("%s refused %s", si.library_name, content ? content : "to start without content");
    core.get_system_av_info(&av);
    geom_w = av.geometry.base_width;
    geom_h = av.geometry.base_height;
    max_w = av.geometry.max_width;
    max_h = av.geometry.max_height;
    if (av.timing.sample_rate != 48000 || av.timing.fps != 60)
        fail("timing %g fps, %g Hz", av.timing.fps, av.timing.sample_rate);
    for (run_no = 0; run_no < runs && !shutdown_asked; run_no++) {
        while (next_event < n_events && events[next_event].run <= run_no)
            apply(&events[next_event++], input);
        core.run();
    }
    core.unload_game();
    core.deinit();

    if (need_shutdown && !shutdown_asked)
        fail("the core did not ask to shut down in %ld runs", runs);
    if (ref_frames)
        check_no_more_frames();
    if (ref_wav)
        check_wav(ref_wav);
    if (audio)
        write_audio(audio);
    fprintf(stderr, "retro-frontend: %s: %ld runs, %ld frames shown (%ld compared, %ld placeholders, %ld autodisplay, %ld dupes), last %ux%u, %ld geometry changes, %zu audio frames%s\n",
            si.library_name, run_no, frames_shown, compared, placeholders, autodisplayed, dupes, geom_w, geom_h, geometry_changes,
            played_n, shutdown_asked ? ", shut down" : "");
    if (pass_status && !failed)
        return program_status < 0 ? 1 : program_status;
    return failed;
}
