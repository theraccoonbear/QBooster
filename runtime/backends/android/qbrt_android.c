/* The program's entry on Android (docs/adr/1072-*.md): SDL's SDLActivity
 * loads libSDL2.so and the program's libmain.so and calls SDL_main on its
 * own thread, which becomes the host thread of host-driven execution
 * (docs/adr/1062-*.md): the program runs on a program thread of its own and
 * SDL is called on this one.
 *
 * Before the program starts:
 *   - the files packed as the APK's assets (listed in qbrt-assets.txt, whose
 *     first line is a stamp of their contents) are copied into the app's
 *     internal storage when the stamp differs from the one copied last;
 *   - HOME is the internal storage, so a program's per-user files live in
 *     the app's own storage, and the internal storage is the current
 *     directory and the program's directory (argv[0] names a file there);
 *   - stdout and stderr go to stdout.txt and stderr.txt there.
 * argv[1...] are what QbrtActivity.getArguments() gives. */
#include "SDL.h"

#include "../../core/qbrt.h"

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#ifndef QBRT_ANDROID_NAME
#error QBRT_ANDROID_NAME (the program's name) must be defined
#endif

#define ASSET_LIST "qbrt-assets.txt"
#define STAMP_FILE ".qbrt-assets-stamp"

static void note(const char *what, const char *path) {
    SDL_Log("qbrt: %s %s: %s", what, path, strerror(errno));
}

/* Makes the directories above relative path p. */
static void make_parents(const char *p) {
    char buf[4096];
    char *s;
    if (strlen(p) >= sizeof buf)
        return;
    strcpy(buf, p);
    for (s = strchr(buf, '/'); s; s = strchr(s + 1, '/')) {
        *s = 0;
        if (mkdir(buf, 0700) != 0 && errno != EEXIST)
            note("cannot make", buf);
        *s = '/';
    }
}

static int copy_asset(const char *name) {
    char buf[65536];
    size_t n;
    int ok = 1;
    FILE *out;
    SDL_RWops *in = SDL_RWFromFile(name, "rb");
    if (!in) {
        SDL_Log("qbrt: no asset %s: %s", name, SDL_GetError());
        return 0;
    }
    make_parents(name);
    out = fopen(name, "wb");
    if (!out) {
        note("cannot write", name);
        SDL_RWclose(in);
        return 0;
    }
    while ((n = SDL_RWread(in, buf, 1, sizeof buf)) > 0)
        if (fwrite(buf, 1, n, out) != n)
            ok = 0;
    if (fclose(out) != 0 || !ok) {
        note("cannot write", name);
        ok = 0;
    }
    SDL_RWclose(in);
    return ok;
}

/* Reads the whole of a small text asset; NULL when there is none. */
static char *read_asset(const char *name) {
    SDL_RWops *in = SDL_RWFromFile(name, "rb");
    Sint64 size;
    char *s;
    if (!in)
        return NULL;
    size = SDL_RWsize(in);
    s = size >= 0 && size < (1 << 24) ? malloc((size_t)size + 1) : NULL;
    if (s && SDL_RWread(in, s, 1, (size_t)size) != (size_t)size) {
        free(s);
        s = NULL;
    }
    if (s)
        s[size] = 0;
    SDL_RWclose(in);
    return s;
}

static void unpack_assets(void) {
    char *list = read_asset(ASSET_LIST), *line, *next, *stamp;
    char old[256] = "";
    FILE *f;
    int ok = 1;
    if (!list)
        return;
    next = strchr(list, '\n');
    if (!next) {
        free(list);
        return;
    }
    *next++ = 0;
    stamp = list;
    f = fopen(STAMP_FILE, "r");
    if (f) {
        if (!fgets(old, sizeof old, f))
            old[0] = 0;
        fclose(f);
        old[strcspn(old, "\n")] = 0;
    }
    if (!strcmp(old, stamp)) {
        free(list);
        return;
    }
    for (line = next; *line; line = next) {
        next = line + strcspn(line, "\n");
        if (*next)
            *next++ = 0;
        if (*line && !copy_asset(line))
            ok = 0;
    }
    if (ok) {
        f = fopen(STAMP_FILE, "w");
        if (f) {
            fprintf(f, "%s\n", stamp);
            fclose(f);
        }
    }
    free(list);
}

/* Android may destroy and recreate the activity inside one process, and
 * SDLActivity then calls SDL_main again (seen when a short program ended
 * while the window was still being resized: the activity was relaunched, and
 * the second call reopened stdout.txt and stderr.txt, emptying them, and
 * failed in qbrt_host_start, which runs once per process). The runtime's
 * state is not reset, so the program does not run twice: the repeat call
 * reports the first run's status and leaves its files alone. */
static int ran, ran_status;

int SDL_main(int argc, char *argv[]) {
    const char *dir = SDL_AndroidGetInternalStoragePath();
    char **args;
    char *exe;
    int i, status;
    if (ran) {
        SDL_Log("qbrt: %s already ran in this process; not run again", QBRT_ANDROID_NAME);
        return ran_status;
    }
    if (!dir) {
        SDL_Log("qbrt: no internal storage: %s", SDL_GetError());
        return 1;
    }
    if (chdir(dir) != 0) {
        note("cannot enter", dir);
        return 1;
    }
    /* line-buffered: Android may end the process at any time once it is in
     * the background, and what was printed must be in the file by then */
    if (!freopen("stdout.txt", "w", stdout))
        note("cannot write", "stdout.txt");
    else
        setvbuf(stdout, NULL, _IOLBF, 0);
    if (!freopen("stderr.txt", "w", stderr))
        note("cannot write", "stderr.txt");
    setenv("HOME", dir, 1);
    unpack_assets();
    exe = malloc(strlen(dir) + sizeof "/" QBRT_ANDROID_NAME);
    args = malloc(((size_t)(argc > 1 ? argc : 1) + 1) * sizeof *args);
    if (!exe || !args)
        return 1;
    sprintf(exe, "%s/%s", dir, QBRT_ANDROID_NAME);
    args[0] = exe;
    for (i = 1; i < argc; i++)
        args[i] = argv[i];
    args[argc > 1 ? argc : 1] = NULL;
    status = qbrt_host_main(argc > 1 ? argc : 1, args);
    ran = 1;
    ran_status = status;
    fflush(stdout);
    fflush(stderr);
    SDL_Log("qbrt: %s ended with status %d", QBRT_ANDROID_NAME, status);
    return status;
}
