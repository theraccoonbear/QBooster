/*
 * headless backend: console programs and tests without a display.
 *
 * Milestone 1 implements console text, time and storage; frames and audio
 * are accepted and dropped. Writing frames to PNG and audio to a file is
 * milestone 3 work.
 */
#define _POSIX_C_SOURCE 200809L
#include "../../platform.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

void qbrt_plat_init(int argc, char **argv) {
    (void)argc;
    (void)argv;
}

void qbrt_plat_shutdown(void) {
    fflush(stdout);
}

void qbrt_plat_console_write(const char *data, size_t len) {
    fwrite(data, 1, len, stdout);
}

long qbrt_plat_console_read_line(char *buf, size_t cap) {
    fflush(stdout);
    if (cap == 0 || !fgets(buf, (int)cap, stdin))
        return -1;
    return (long)strlen(buf);
}

void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h) {
    (void)bgra;
    (void)w;
    (void)h;
}

size_t qbrt_plat_push_audio(const float *samples, size_t frames, int rate) {
    (void)samples;
    (void)rate;
    return frames;
}

int qbrt_plat_poll_input(qbrt_input_event *ev) {
    (void)ev;
    return 0;
}

void *qbrt_plat_storage_read(const char *name, size_t *len) {
    FILE *f = fopen(name, "rb");
    if (!f)
        return NULL;
    char *buf = NULL;
    size_t n = 0, cap = 0;
    for (;;) {
        if (n == cap) {
            cap = cap ? cap * 2 : 4096;
            char *nb = realloc(buf, cap);
            if (!nb) {
                free(buf);
                fclose(f);
                return NULL;
            }
            buf = nb;
        }
        size_t r = fread(buf + n, 1, cap - n, f);
        n += r;
        if (r == 0)
            break;
    }
    fclose(f);
    *len = n;
    return buf;
}

int qbrt_plat_storage_write(const char *name, const void *data, size_t len) {
    FILE *f = fopen(name, "wb");
    if (!f)
        return -1;
    size_t w = fwrite(data, 1, len, f);
    return (fclose(f) == 0 && w == len) ? 0 : -1;
}

int qbrt_plat_http_start(const char *method, const char *url,
                         const char *headers, const void *body, size_t body_len) {
    (void)method;
    (void)url;
    (void)headers;
    (void)body;
    (void)body_len;
    return -1;
}

int qbrt_plat_http_poll(int handle, int *status, void **body, size_t *body_len) {
    (void)handle;
    (void)status;
    (void)body;
    (void)body_len;
    return -1;
}

uint64_t qbrt_plat_time_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000u + (uint64_t)ts.tv_nsec;
}

void qbrt_plat_local_time(int *year, int *month, int *day,
                          int *hour, int *minute, int *second) {
    time_t t = time(NULL);
    struct tm tmv;
    localtime_r(&t, &tmv);
    *year = tmv.tm_year + 1900;
    *month = tmv.tm_mon + 1;
    *day = tmv.tm_mday;
    *hour = tmv.tm_hour;
    *minute = tmv.tm_min;
    *second = tmv.tm_sec;
}
