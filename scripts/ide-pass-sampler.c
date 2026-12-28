/* For the measurement of #790 only: a sampling profiler to preload (LD_PRELOAD) into a program that runs natively.
 * SIGUSR1 starts it, SIGUSR2 stops it and writes PASS_PROFILE: "map START END OFFSET PATH" for each mapping of
 * code, then a line of addresses for each sample, innermost first. A sample is due every 2 ms of processor
 * time; the kernel's tick may make it fewer. The totals of scripts/ide-pass.mjs are shares, not times. */
#define _GNU_SOURCE
#include <execinfo.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>

#define DEPTH 40
#define MAX 120000
static void *(*samples)[DEPTH];
static int depths[MAX];
static volatile int count;

static void tick(int sig) {
    int n = __sync_fetch_and_add(&count, 1);
    (void)sig;
    if (n < MAX)
        depths[n] = backtrace(samples[n], DEPTH);
}

static void set_timer(int us) {
    struct itimerval t;
    memset(&t, 0, sizeof t);
    t.it_interval.tv_usec = t.it_value.tv_usec = us;
    setitimer(ITIMER_PROF, &t, NULL);
}

static void start(int sig) {
    (void)sig;
    set_timer(2000);
}

static void stop(int sig) {
    const char *path = getenv("PASS_PROFILE");
    char line[1024], perms[8], file[768];
    unsigned long a, b, off;
    FILE *f, *m;
    int i, k, n;
    (void)sig;
    set_timer(0);
    n = count < MAX ? count : MAX;
    f = path ? fopen(path, "w") : NULL;
    if (!f)
        return;
    m = fopen("/proc/self/maps", "r");
    while (m && fgets(line, sizeof line, m)) {
        file[0] = 0;
        if (sscanf(line, "%lx-%lx %7s %lx %*s %*s %767s", &a, &b, perms, &off, file) >= 4 && strchr(perms, 'x'))
            fprintf(f, "map %lx %lx %lx %s\n", a, b, off, file);
    }
    if (m)
        fclose(m);
    for (i = 0; i < n; i++) {
        for (k = 0; k < depths[i]; k++)
            fprintf(f, "%lx ", (unsigned long)samples[i][k]);
        fputc('\n', f);
    }
    fputs("end\n", f);
    fclose(f);
}

__attribute__((constructor)) static void init(void) {
    struct sigaction s;
    void *warm[4];
    if (!getenv("PASS_PROFILE"))
        return;
    unsetenv("LD_PRELOAD");
    samples = calloc(MAX, sizeof *samples);
    backtrace(warm, 4); /* loads libgcc_s outside a handler */
    memset(&s, 0, sizeof s);
    s.sa_flags = SA_RESTART;
    sigfillset(&s.sa_mask);
    s.sa_handler = tick;
    sigaction(SIGPROF, &s, NULL);
    s.sa_handler = start;
    sigaction(SIGUSR1, &s, NULL);
    s.sa_handler = stop;
    sigaction(SIGUSR2, &s, NULL);
}
